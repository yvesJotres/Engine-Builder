class_name ExhaustPlacement
extends Node

# Exhaust placement editor (t_3342ec92): Yves puts the collector and the muffler where he wants them; the
# pipework (head -> collector, collector -> muffler) stays procedural.
#
# This node owns the EDITOR only. The anchor schema, the routing and the routing verdict belong to physics
# (t_05f22338, docs/engine_physics/23_exhaust_anchors.md): placements are written into
# EngineSpec.exhaust_anchors exactly as that schema defines them, and every edit re-routes through the
# scene's own render path (main._reroute_exhaust -> ExhaustLayout.build + Exhaust.build), so the preview
# needs no restart. Failed legs are REPORTED from layout.anchor_report — nothing here silently fixes a
# placement. The one guard rail is the editor's own volume bound (a part cannot leave the bike's volume or
# go below ground clearance; the constants are ESTIMATE, documented below) and the clamp says so out loud.
#
# Controls (F7 anywhere toggles the mode; in placement mode the riding keys are dead, so they re-aim the
# part instead of the bike):
#   F7            enter / leave placement mode      ESC  leave placement mode (first), pause after that
#   Left / Right  select collector / muffler        Shift held = coarse steps
#   A / D         move x -/+      W / S   move y +/-      Q / E   move z -/+ (E is toward the front wheel)
#   Z / X         yaw the flow axis                 C / V   pitch the flow axis
#   J             save the placements into the current preset JSON
#   K             restore default (clears anchors -> the byte-identical automatic layout)
#
# Anchors are engine-local METRES, origin at the crank centre (+y up, +z toward the front wheel) — the
# physics frame. Scene points are crank + pos_m * Units.M_TO_SCENE, the same conversion the layout uses.

const PARTS := ["collector", "muffler"]
const AXIS_KEY := {"collector": "outlet_axis", "muffler": "axis"}
# not a const: the muffler default is the layout's own rise normalized, and normalized() is not a constant
# expression — one source for the default direction, the physics template's, never a copy of its numbers
static var DEFAULT_AXIS := {"collector": Vector3(0.0, 0.0, -1.0),
	"muffler": Vector3(0.0, ExhaustLayout.MUFFLER_RISE, -1.0).normalized()}
const MOVE_M := 0.005 # one key press = 5 mm; Shift makes it 25 mm
const MOVE_COARSE_M := 0.025
const YAW_DEG := 15.0 # one press = 15 degrees about the vertical; Shift 45
const YAW_COARSE_DEG := 45.0
const PITCH_DEG := 10.0 # one press = 10 degrees about the bike's lateral axis; Shift 30
const PITCH_COARSE_DEG := 30.0
# Volume bounds in engine-local metres (ESTIMATE, tolerance a decimetre — they only reject the absurd;
# the routing verdict still owns what is actually routable, and everything inside the box is placeable):
#   x: +-0.7 m — wider than any production bike's exhaust lane, narrower than the full scene
#   y: from (ground + 100 mm of ground clearance) up 1.0 m — the bike's own volume above the floor
#   z: from 0.35 m behind the rear axle (the can may hang past it) to 0.2 m ahead of the crank
const BOUND_X_M := 0.7
const BOUND_Z_FRONT_M := 0.2
const BOUND_TAIL_M := 0.35
const GROUND_CLEAR_M := 0.10
const BOUND_HEIGHT_M := 1.0
const HELP_TEXT := "PLACEMENT ON: <-/> SELECT · AD X · WS Y · QE Z · ZX YAW · CV PITCH · SHIFT COARSE · J SAVE · K RESTORE · ESC EXIT"

var active := false # placement mode is on: main reads this to kill the riding keys
var _main: Node
var _selected := 1 # PARTS index; the muffler first because the collector only exists on multi-cylinders
var _marker: MeshInstance3D


func setup(main: Node) -> void:
	_main = main
	_marker = MeshInstance3D.new()
	_marker.name = "PlacementMarker"
	var sphere := SphereMesh.new()
	sphere.radius = 0.3
	sphere.height = 0.3 # a ball, not an ellipsoid
	sphere.radial_segments = 12
	sphere.rings = 6
	_marker.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.85, 0.1)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker.material_override = mat
	_marker.visible = false
	add_child(_marker)


# One key event from main._unhandled_input. True = consumed here. F7 works from anywhere; every other
# placement key only counts while the mode is active (so the ride keys keep riding outside it).
func handle_key(keycode: int, shift_held := false) -> bool:
	if keycode == KEY_F7:
		if _main.spec.vehicle_type == "car":
			_main._hud.flash("EXHAUST PLACEMENT IS FOR BIKES: A CAR RUNS ITS OWN ROUTE UNDER THE FLOOR")
			return true
		_set_active(not active)
		return true
	if not active:
		return false
	match keycode:
		KEY_ESCAPE:
			_set_active(false)
			return true
		KEY_LEFT:
			_select(posmod(_selected - 1, PARTS.size()))
			return true
		KEY_RIGHT:
			_select(posmod(_selected + 1, PARTS.size()))
			return true
		KEY_A:
			_nudge_m(Vector3(-(MOVE_COARSE_M if shift_held else MOVE_M), 0.0, 0.0))
			return true
		KEY_D:
			_nudge_m(Vector3(MOVE_COARSE_M if shift_held else MOVE_M, 0.0, 0.0))
			return true
		KEY_W:
			_nudge_m(Vector3(0.0, MOVE_COARSE_M if shift_held else MOVE_M, 0.0))
			return true
		KEY_S:
			_nudge_m(Vector3(0.0, -(MOVE_COARSE_M if shift_held else MOVE_M), 0.0))
			return true
		KEY_Q:
			_nudge_m(Vector3(0.0, 0.0, -(MOVE_COARSE_M if shift_held else MOVE_M)))
			return true
		KEY_E:
			_nudge_m(Vector3(0.0, 0.0, MOVE_COARSE_M if shift_held else MOVE_M))
			return true
		KEY_Z:
			_turn(YAW_COARSE_DEG if shift_held else YAW_DEG, 0.0)
			return true
		KEY_X:
			_turn(-(YAW_COARSE_DEG if shift_held else YAW_DEG), 0.0)
			return true
		KEY_C:
			_turn(0.0, -(PITCH_COARSE_DEG if shift_held else PITCH_DEG))
			return true
		KEY_V:
			_turn(0.0, PITCH_COARSE_DEG if shift_held else PITCH_DEG)
			return true
		KEY_J:
			_save()
			return true
		KEY_K:
			restore_default()
			return true
	return false


# --- scene-side editing (each edit re-routes, redraws and reports; no restart) -------------------------

func _set_active(on: bool) -> void:
	active = on
	_marker.visible = on
	if on:
		_show() # mark the selected part where it currently is, before any edit
		_main._hud.flash(HELP_TEXT)
	else:
		_main._hud.flash("PLACEMENT OFF")


func _select(index: int) -> void:
	_selected = index
	_show()


# Move the selected part by a delta in engine-local metres. The first move of an unplaced part seeds it
# where the automatic layout has it, so "move the collector" means exactly that, not "jump to a default".
func _nudge_m(delta_m: Vector3) -> void:
	var part: String = PARTS[_selected]
	var pos := _position_m(part) + delta_m
	var clamped := clamp_position(pos, _crank(), _ground_y(), _axle())
	set_anchor(_anchors(), part, clamped[0], _axis_m(part))
	_reroute_and_show(part, bool(clamped[1]))


# Turn the selected part's flow axis: yaw about the vertical, pitch about the lateral. The axis is only
# stored once it differs from the schema default, so a part turned back to square one saves as position-
# only and stays byte-identical to what the physics layer would produce.
func _turn(yaw_deg: float, pitch_deg: float) -> void:
	var part: String = PARTS[_selected]
	var axis := _axis_m(part)
	if yaw_deg != 0.0:
		axis = axis.rotated(Vector3.UP, deg_to_rad(yaw_deg))
	if pitch_deg != 0.0:
		axis = axis.rotated(Vector3.RIGHT, deg_to_rad(pitch_deg))
	set_anchor(_anchors(), part, _position_m(part), axis)
	_reroute_and_show(part, false)


func _reroute_and_show(part: String, was_clamped: bool) -> void:
	var layout: ExhaustLayout = _main._reroute_exhaust()
	_show(layout)
	# the position line first, then the routing verdict — the verdict names failed legs; it never fixes them
	var line := edit_text(layout.anchor_report, part, _position_m(part), _axis_m(part))
	_main._hud.flash(("CLAMPED TO BIKE VOLUME · " + line) if was_clamped else line)


# The marker marks the anchor point the physics uses: collector centre = the collector pipe's start,
# muffler = its INLET (schema §2: "the part's placement point").
func _show(layout: ExhaustLayout = null) -> void:
	if not active:
		return
	if layout == null:
		layout = _main._build_exhaust_layout()
	var part: String = PARTS[_selected]
	_marker.visible = true
	_marker.global_position = _crank() + _position_m(part) * Units.M_TO_SCENE


# --- anchor store: the physics schema, nothing invented here ------------------------------------------

func _anchors() -> Dictionary:
	var a: Variant = _main.spec.exhaust_anchors
	if not (a is Dictionary):
		_main.spec.exhaust_anchors = {}
		a = _main.spec.exhaust_anchors
	return a as Dictionary


func _crank() -> Vector3:
	return _main._model.crank_position()


func _axle() -> Vector3:
	return _main._drivetrain.rear_axle


func _ground_y() -> float:
	return Ground.Y


# Where the selected part currently is in metres: the stored anchor if placed, else the automatic layout's
# own point for that part (it is only ever read — selecting does not place; the first move does).
func _position_m(part: String) -> Vector3:
	var a := _anchors()
	if a.has(part) and a[part] is Dictionary and (a[part] as Dictionary).has("position_m"):
		var p: Array = a[part]["position_m"]
		return Vector3(float(p[0]), float(p[1]), float(p[2]))
	return auto_position_m(_main._build_exhaust_layout(), part, _crank())


func _axis_m(part: String) -> Vector3:
	var a := _anchors()
	if a.has(part) and a[part] is Dictionary and (a[part] as Dictionary).has(AXIS_KEY[part]):
		var v: Array = a[part][AXIS_KEY[part]]
		return Vector3(float(v[0]), float(v[1]), float(v[2])).normalized()
	return DEFAULT_AXIS[part]


func restore_default() -> void:
	_main.spec.exhaust_anchors = {}
	var layout: ExhaustLayout = _main._reroute_exhaust()
	_show(layout)
	_main._hud.flash("RESTORED: AUTOMATIC LAYOUT (byte-identical) — J SAVES IT TO THE PRESET TOO")


# --- preset persistence: placements live in the preset JSON's geometry.exhaust_anchors ------------------

# The preset id currently on screen is what main._rebuild_scene resolved for the model/asset build; saving
# writes back into that same file, in place. An exported build ships presets read-only inside the .pck and
# the write reports the error rather than pretending: this is the dev-side editor Yves asked for.
func _save() -> void:
	var id := str(_main._selected_preset_id)
	if id.is_empty():
		_main._hud.flash("NO PRESET SELECTED: PLACEMENTS ARE NOT SAVED")
		return
	var err := write_preset_json(preset_path(id), _anchors())
	if err == OK:
		_main._hud.flash("SAVED PLACEMENTS TO %s.json" % id)
	else:
		_main._hud.flash("SAVE FAILED (%s): PRESET FILE NOT WRITABLE?" % error_string(err))


# Called by main when the panel's preset selection changes, so a preset's stored placements come back with
# it and unsaved edits of the previous bike do not follow across. Copied deep: the editor mutates what it
# holds and must not scribble on the shared library dict.
func on_preset_changed(preset_flat: Dictionary) -> void:
	_main.spec.exhaust_anchors = preset_flat.get("exhaust_anchors", {}).duplicate(true)


static func preset_path(id: String) -> String:
	return "res://assets/engines/%s.json" % id


# Read -> mutate geometry.exhaust_anchors -> write, so everything else in the factory file survives.
# An empty placement dict removes the key: absent == automatic (schema §2, the byte-identity contract).
static func write_preset_json(path: String, anchors: Dictionary) -> Error:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return ERR_CANT_OPEN
	var data: Variant = JSON.parse_string(text)
	if not (data is Dictionary):
		return ERR_CANT_OPEN
	var geometry: Dictionary = data.get("geometry", {})
	if anchors.is_empty():
		geometry.erase("exhaust_anchors")
	else:
		geometry["exhaust_anchors"] = anchors.duplicate(true)
	data["geometry"] = geometry
	var out := JSON.stringify(data, "    ").replace("\r\n", "\n").replace("\n", "\r\n")
	var f := FileAccess.open(ProjectSettings.globalize_path(path), FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(out)
	f.close()
	return OK


static func read_preset_json(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return {}
	var data: Variant = JSON.parse_string(text)
	if not (data is Dictionary):
		return {}
	return (data as Dictionary).get("geometry", {}).get("exhaust_anchors", {})


# --- pure placement model: bounds, seeding, editing text. Static so the headless test exercises them ---

# Clamp an engine-local metre position into the bike volume. Returns [Vector3 clamped, bool was_clamped].
static func clamp_position(pos_m: Vector3, crank: Vector3, ground_y: float, axle: Vector3) -> Array:
	var m := Units.M_TO_SCENE
	var y_min := (ground_y - crank.y) / m + GROUND_CLEAR_M
	var y_max := y_min + BOUND_HEIGHT_M
	var z_min := (axle.z - crank.z) / m - BOUND_TAIL_M
	var out := Vector3(clampf(pos_m.x, -BOUND_X_M, BOUND_X_M), clampf(pos_m.y, y_min, y_max),
		clampf(pos_m.z, z_min, BOUND_Z_FRONT_M))
	return [out, out != pos_m]


# The part's automatic point, in engine-local metres (the seed for a first move): the physics scene point
# un-mapped with the same crank + pos * M the layout maps with.
static func auto_position_m(layout: ExhaustLayout, part: String, crank: Vector3) -> Vector3:
	var scene_pt := crank
	if part == "collector":
		var col := pipe_of(layout, "collector")
		if col != null:
			scene_pt = col.pts[0]
		else:
			var prim := pipe_of(layout, "primary")
			if prim != null: # a single: no collector stub, the primary itself lands on the collector point
				scene_pt = prim.pts[prim.pts.size() - 1]
	else:
		var can := pipe_of(layout, "muffler")
		if can != null:
			scene_pt = can.pts[0]
	return (scene_pt - crank) / Units.M_TO_SCENE


static func pipe_of(layout: ExhaustLayout, kind: String) -> ExhaustLayout.Pipe:
	for p in layout.pipes:
		if p.kind == kind:
			return p
	return null


# Write a part's anchor the schema way: position_m always, the axis only when it differs from the default
# (position-only anchors keep the schema's default direction and stay byte-identical to it). Components are
# snapped to the millimetre AT THE STORE, in double, before they fall back into the float32 Vector3 and back
# out as 0.0150000005960464-style noise: the preset file should read like a placement, and the round-trip
# must survive the JSON text, where a dirty double does not print as a clean one.
static func set_anchor(anchors: Dictionary, part: String, pos_m: Vector3, axis_m: Vector3) -> void:
	var a := {"position_m": [snappedf(pos_m.x, 0.001), snappedf(pos_m.y, 0.001), snappedf(pos_m.z, 0.001)]}
	var def: Vector3 = DEFAULT_AXIS[part]
	if axis_m.distance_to(def) > 0.002: # a 0.1-degree difference is not a placement, keep the file clean
		a[AXIS_KEY[part]] = [snappedf(axis_m.x, 0.0001), snappedf(axis_m.y, 0.0001), snappedf(axis_m.z, 0.0001)]
	anchors[part] = a


# What one edit says to the rider: the part, the position, the flow axis, then the routing verdict —
# errors and failed legs named exactly as the physics reported them. Silent fixes are the thing this
# must never do, so the verdict line is always shown while an anchor exists.
static func edit_text(report: Dictionary, part: String, pos_m: Vector3, axis_m: Vector3) -> String:
	var line := "%s (%.3f, %.3f, %.3f) AXIS (%.2f, %.2f, %.2f)" % [part.to_upper(), pos_m.x, pos_m.y, pos_m.z,
		axis_m.x, axis_m.y, axis_m.z]
	return line + " · " + verdict_text(report)


static func verdict_text(report: Dictionary) -> String:
	if report.is_empty():
		return "AUTO"
	var parts_out: Array[String] = []
	for e in report.get("errors", []):
		parts_out.append(str(e))
	for leg_name in report.get("legs", {}):
		var checks: Dictionary = report["legs"][leg_name]
		for check_name in ["bend", "ground", "rear_tyre"]:
			if checks.has(check_name) and not bool(checks[check_name]["ok"]):
				parts_out.append("%s %s" % [leg_name, leg_detail(check_name, checks[check_name])])
	if parts_out.is_empty():
		return "ROUTE OK"
	return "UNROUTABLE: " + " | ".join(parts_out)


# The numbers behind a failed check, as the physics reported them (doc 23 §4): nothing here judges them.
static func leg_detail(check_name: String, d: Dictionary) -> String:
	match check_name:
		"ground":
			return "below floor by %.3f m" % -float(d["clearance_m"])
		"rear_tyre":
			return "penetrates tyre %.3f m" % float(d["penetration_m"])
		"bend":
			if float(d["min_radius_m"]) < 0.0:
				return "bend tighter than auto (no radius)"
			if d.has("auto_min_radius_m"):
				return "bend %.3f m < auto %.3f m" % [float(d["min_radius_m"]), float(d["auto_min_radius_m"])]
			return "bend %.3f m < required %.3f m" % [float(d["min_radius_m"]), float(d["required_m"])]
	return check_name
