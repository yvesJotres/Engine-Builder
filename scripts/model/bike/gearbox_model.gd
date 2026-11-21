class_name GearboxModel
extends Node3D

# Drawn gearbox: the primary drive from the crank, then mainshaft and countershaft with every gear pair, tooth counts from Gearbox.
# The primary drive has the spec reduction (EngineSpec.primary_ratio) and sets how far the clutch sits behind the crank; the
# gearbox shafts follow behind it, and the countershaft carries the front sprocket, so the chain leaves toward the rear wheel.
# Module (tooth size) is an estimate; the tooth counts are from the catalogue.

const MODULE := 0.015 # scene units, 1.5 mm tooth module, estimate
const GEAR_WIDTH := 0.035 # scene units, estimate
const PAIR_SPACING := 0.12 # scene units between gear pairs along the shafts, estimate
const SHAFT_RADIUS := 0.03 # scene units, estimate
const SHAFT_GAP := 0.375 # scene units, centre distance = module × (main + counter) / 2
const PRIMARY_DRIVE_TEETH := 23 # crank gear, estimate; the driven gear on the clutch has teeth × primary ratio
const FIRST_PAIR_X := -0.3 # scene units, where the first gear pair's face ends along the shafts
const HUB_RADIUS := SHAFT_RADIUS * 1.6 # hub the gear is keyed to, estimate
const HUB_LENGTH := GEAR_WIDTH + 0.01 # the hub stands 5 mm proud of each gear face
const BEARING_RADIUS := 0.06 # scene units, ball bearing either side of the gear stack, estimate
const BEARING_LENGTH := 0.035
const DRUM_RADIUS := 0.11
const DRUM_RISE := 0.44 # drum axis below the shaft axes
const GUIDE_RISE := 0.32 # fork guide rod axis below the shaft axes
const GUIDE_RADIUS := 0.025
const FORK_PLATE := 0.012 # thickness of a fork plate along the shafts
const FORK_OFFSET := 0.02 # fork plates stand this far either side of the fork's centre, which is midway between two gear pairs
# Presets whose drawn case would pass through another part of the bike, so the case is left off them. Measured by
# tests/unit/drivetrain/gearbox_case_fit_test.gd, which checks both ways: a preset listed here must still clash, and every
# other preset must be clear. Fixing one means moving that engine's cylinder bank or its exhaust routing, not the gearbox.
const CASE_CONFLICTS := {
	"honda_v3r900": "the rear cylinder bank sits over the case top",
	"yamaha_rd350": "the cylinder barrels sit over the case top",
}
const CASE_GAP := 0.03 # scene units, clearance from the gear tips and the drum to the case walls, estimate
const CASE_WALL := 0.012 # scene units, wall thickness, estimate
const FORK_STROKE := 0.01 # how far a fork slides to engage one of its two gears; the plates have 0.0115 to spare before a hub
const DOG_LENGTH := 0.026 # the dog ring fits between the fork plates
const FORK_SPEED := 0.25 # scene units per second, fork slide speed
const DRUM_SPEED_DEG := 1500.0 # degrees per second, drum turn speed
const FORK_REACH := 0.075 # depth of the fork prong tips below the shaft axis
var _primary_crank: CSGPolygon3D
var _primary_clutch: CSGPolygon3D
var _primary_crank_angle := 0.0
var _primary_clutch_angle := 0.0
var _gear_pairs: Array[Dictionary] = []
var _forks: Array[Dictionary] = [] # node, the gear it engages one way (minus) and the other (plus), current slide
var _case_parts: Array[Node3D] = []
var _case_material: StandardMaterial3D
var _drum_pivot: Node3D
var _drum_angle := 0.0
var _gear_count := 0
var _mainshaft_angle := 0.0
var _countershaft_angle := 0.0


# Teeth on the crank gear and on the clutch gear, giving the spec primary reduction.
static func primary_teeth(spec: EngineSpec) -> Vector2i:
	var crank_teeth := maxi(1, spec.primary_crank_teeth)
	return Vector2i(crank_teeth, roundi(crank_teeth * spec.primary_ratio))


# Teeth on the input (mainshaft) and output (countershaft) gear of gear pair i. Other vehicles do not necessarily use the K45R
# tooth counts: the known ratio gives a same-centre-distance pair for display only, unless the spec states the counts.
static func pair_teeth(spec: EngineSpec, i: int) -> Vector2i:
	var main_teeth := clampi(roundi(50.0 / (1.0 + float(spec.gear_ratios[i]))), 8, 42)
	var counter_teeth := 50 - main_teeth
	if i < Gearbox.MAIN_TEETH.size() and is_equal_approx(float(spec.gear_ratios[i]), float(Gearbox.COUNTER_TEETH[i]) / Gearbox.MAIN_TEETH[i]):
		main_teeth = Gearbox.MAIN_TEETH[i]
		counter_teeth = Gearbox.COUNTER_TEETH[i]
	if i < spec.gearbox_main_tooth_counts.size() and i < spec.gearbox_counter_tooth_counts.size():
		var input: int = spec.gearbox_main_tooth_counts[i]
		var output: int = spec.gearbox_counter_tooth_counts[i]
		if input > 0 and output > 0 and absf(float(output) / input - float(spec.gear_ratios[i])) < 0.002:
			main_teeth = input
			counter_teeth = output
	return Vector2i(main_teeth, counter_teeth)


# Tip radius of the biggest gear on the countershaft, scene units (the same pairs, the output side).
static func counter_tip_radius(spec: EngineSpec) -> float:
	var tip := 0.12
	for i in spec.gear_ratios.size():
		var teeth := pair_teeth(spec, i)
		var pair_module := SHAFT_GAP * 2.0 / (teeth.x + teeth.y)
		tip = maxf(tip, pair_module * (teeth.y * 0.5 + 1.0))
	return tip


# Tip radius of the biggest gear on the mainshaft, scene units. Each pair shares a module and reaches both shaft centres.
static func main_tip_radius(spec: EngineSpec) -> float:
	var tip := 0.12
	for i in spec.gear_ratios.size():
		var teeth := pair_teeth(spec, i)
		var pair_module := SHAFT_GAP * 2.0 / (teeth.x + teeth.y)
		tip = maxf(tip, pair_module * (teeth.x * 0.5 + 1.0))
	return tip


# Centre distance of the primary gears, scene units: how far the mainshaft sits behind the crank. At least what the 1.5 mm
# estimated module gives, and far enough that the gear stack and the case round it (CASE_GAP and CASE_WALL either side of the
# biggest main gear) stand behind the crankcase, counterweights and cast bosses included.
static func primary_distance(spec: EngineSpec) -> float:
	var t := primary_teeth(spec)
	var by_module := MODULE * (t.x + t.y) * 0.5
	var clear_of_crankcase := EngineModel.crankcase_reach(spec) + main_tip_radius(spec) + CASE_GAP + CASE_WALL
	return maxf(by_module, clear_of_crankcase)


# Module of the primary gears: they mesh at the primary centre distance, so a longer distance means bigger teeth.
static func primary_module(spec: EngineSpec) -> float:
	var t := primary_teeth(spec)
	return primary_distance(spec) * 2.0 / (t.x + t.y)


# Mainshaft position behind the crank, where the clutch sits. centre: crank centre in world space.
static func mainshaft_position(centre: Vector3, spec: EngineSpec) -> Vector3:
	return Vector3(0.0, centre.y, centre.z - primary_distance(spec))


# Countershaft position, further back again, where the front sprocket sits. centre: crank centre in world space.
static func countershaft_position(centre: Vector3, spec: EngineSpec) -> Vector3:
	return mainshaft_position(centre, spec) + Vector3(0.0, 0.0, -SHAFT_GAP)


# Builds the primary drive and the gearbox behind the crank. centre: crank centre in world space.
# primary_x: where the primary gear sits along the crank (the clutch is just outboard of it).
# with_case: draw the case round the gears (callers pass false for a preset in CASE_CONFLICTS).
func build(centre: Vector3, spec: EngineSpec, primary_x: float, drive_x := NAN, with_case := true) -> void:
	for c in get_children():
		c.queue_free()
	var steel := Materials.steel()
	var gear_mat := Materials.named("gear")
	var main_z := mainshaft_position(centre, spec).z
	var counter_z := countershaft_position(centre, spec).z

	# primary drive: the crank gear drives the gear on the clutch, in one plane
	var teeth := primary_teeth(spec)
	var primary_mod := primary_module(spec)
	_primary_crank = _gear(teeth.x, Vector3(primary_x, centre.y, centre.z), gear_mat, primary_mod)
	_primary_clutch = _gear(teeth.y, Vector3(primary_x, centre.y, main_z), gear_mat, primary_mod)
	_primary_crank_angle = 0.0
	_primary_clutch_angle = 0.0
	_mainshaft_angle = 0.0
	_countershaft_angle = 0.0
	_gear_pairs.clear()

	# Both shafts extend to their attached clutch or front sprocket, and past the bearings either side of the gear stack.
	var gear_count := spec.gear_ratios.size()
	var bearing_first := _gear_x(0) - GEAR_WIDTH - BEARING_LENGTH * 0.5 - 0.01
	var bearing_last := _gear_x(maxi(gear_count - 1, 0)) + BEARING_LENGTH * 0.5 + 0.01
	var clutch_end := primary_x + (0.25 if primary_x >= 0.0 else -0.25)
	var main_min := minf(minf(-0.45, clutch_end), bearing_first - BEARING_LENGTH)
	var main_max := maxf(maxf(0.45, clutch_end), bearing_last + BEARING_LENGTH)
	_shaft(Vector3((main_min + main_max) * 0.5, centre.y, main_z), main_max - main_min, steel)
	var drive_end := drive_x if is_finite(drive_x) else maxf(Drivetrain.CHAIN_X, spec.rear_tire_width_mm * Units.MM_TO_SCENE * 0.5 + 0.25)
	var shaft_min := minf(minf(-0.4, drive_end - 0.05), bearing_first - BEARING_LENGTH)
	var shaft_max := maxf(maxf(0.4, drive_end + 0.05), bearing_last + BEARING_LENGTH)
	_shaft_named("Countershaft", Vector3((shaft_min + shaft_max) * 0.5, centre.y, counter_z), shaft_max - shaft_min, SHAFT_RADIUS, steel)
	# Other vehicles do not necessarily use the K45R tooth counts. Use the
	# known ratio to estimate a same-centre-distance pair for display only.
	for i in spec.gear_ratios.size():
		var x := _gear_x(i)
		var teeth_of_pair := pair_teeth(spec, i)
		var main_teeth := teeth_of_pair.x
		var counter_teeth := teeth_of_pair.y
		# Each pair shares a module and reaches the same two shaft centres.
		var pair_module := SHAFT_GAP * 2.0 / (main_teeth + counter_teeth)
		var input_gear := _gear(main_teeth, Vector3(x, centre.y, main_z), gear_mat, pair_module)
		var output_gear := _gear(counter_teeth, Vector3(x, centre.y, counter_z), gear_mat, pair_module)
		_gear_pairs.append({"input": input_gear, "output": output_gear, "ratio": float(counter_teeth) / main_teeth, "output_angle": 0.0})
		# each gear sits on a hub that is keyed to its shaft
		_hub(x, centre.y, main_z, steel)
		_hub(x, centre.y, counter_z, steel)
	var bearing_mat := _mat(Color(0.2, 0.2, 0.22), 0.35)
	for z in [main_z, counter_z]:
		_x_cylinder("Bearing", Vector3(bearing_first, centre.y, z), BEARING_RADIUS, BEARING_LENGTH, bearing_mat)
		_x_cylinder("Bearing", Vector3(bearing_last, centre.y, z), BEARING_RADIUS, BEARING_LENGTH, bearing_mat)
	# the end walls hold the bearings: the case's inner faces are the bearings' inner faces
	var inner_min := bearing_first + BEARING_LENGTH * 0.5
	var inner_max := bearing_last - BEARING_LENGTH * 0.5
	_build_selector(centre, main_z, counter_z, spec.gear_ratios.size(), steel, gear_mat, inner_min, inner_max)
	_case_parts.clear()
	if with_case:
		_build_case(centre, main_z, counter_z, bearing_first, bearing_last)
	_apply_primary_angles()
	advance_transmission(0.0, 0.0, 0, spec.final_drive)


# Representative constant-mesh selector, based on the Honda parts catalogue: a drum, a fork guide rod and a fork for every
# two gears. Each fork rides on the guide rod and slides a dog ring on its shaft, in the free gap between two gear pairs,
# one way for the first of its two gears and the other way for the second. The drum turns one detent per gear. Dimensions
# and engagement are illustrative; the simulator's gearbox remains the source of the ratio.
func _build_selector(centre: Vector3, main_z: float, counter_z: float, gear_count: int, steel: Material, fork_mat: Material, inner_min: float, inner_max: float) -> void:
	_gear_count = gear_count
	_forks.clear()
	_drum_angle = 0.0
	# the drum and guide rod fit between the case's end walls, centred in the case
	var span := inner_max - inner_min - 0.02
	var x := (inner_min + inner_max) * 0.5
	var drum_z := (main_z + counter_z) * 0.5
	var guide_z := drum_z + 0.22
	# the selector hangs below the gear stack, as in a real box: above it, it would reach into a rear cylinder bank
	var guide_y := centre.y - GUIDE_RISE
	var drum_y := centre.y - DRUM_RISE
	# the drum turns about its own axis: everything that turns with it hangs from the pivot
	_drum_pivot = Node3D.new()
	_drum_pivot.name = "ShiftDrumPivot"
	_drum_pivot.position = Vector3(x, drum_y, drum_z)
	add_child(_drum_pivot)
	_x_cylinder_in(_drum_pivot, "ShiftDrum", Vector3.ZERO, DRUM_RADIUS, span, steel)
	_box(_drum_pivot, Vector3(-span * 0.5 + 0.04, DRUM_RADIUS + 0.008, 0.0), Vector3(0.04, 0.02, 0.05), fork_mat) # the index lobe: shows the drum turning
	_shaft_named("ForkGuide", Vector3(x, guide_y, guide_z), span, GUIDE_RADIUS, fork_mat)
	var groove_mat := _mat(Color(0.12, 0.12, 0.14), 0.5)
	var tip_y := centre.y - FORK_REACH
	var prong_bottom := centre.y - SHAFT_RADIUS - 0.006
	for k in ceili(gear_count * 0.5):
		# between this fork's two gear pairs; the odd last gear has a fork of its own
		var first_pair := mini(2 * k, maxi(gear_count - 1, 0))
		var fx := _gear_x(first_pair) - GEAR_WIDTH * 0.5 + PAIR_SPACING * 0.5
		var tz: float = counter_z if k % 2 == 0 else main_z
		var fork := Node3D.new()
		fork.name = "ShiftFork%d" % (k + 1)
		add_child(fork)
		# the sleeve rides on the guide rod and joins the two plates
		_x_cylinder_in(fork, "Sleeve", Vector3(fx, guide_y, guide_z), GUIDE_RADIUS * 1.7, 2.0 * FORK_OFFSET + FORK_PLATE, fork_mat)
		for side in [-1.0, 1.0]:
			var px: float = fx + side * FORK_OFFSET
			# down from the sleeve, across to the shaft it shifts, then the prong that holds the dog ring
			_box(fork, Vector3(px, (guide_y + tip_y) * 0.5, guide_z), Vector3(FORK_PLATE, absf(guide_y - tip_y) + FORK_PLATE, FORK_PLATE * 2.5), fork_mat)
			_box(fork, Vector3(px, tip_y, (guide_z + tz) * 0.5), Vector3(FORK_PLATE, FORK_PLATE * 2.5, absf(guide_z - tz) + FORK_PLATE * 2.5), fork_mat)
			_box(fork, Vector3(px, (prong_bottom + tip_y - FORK_PLATE) * 0.5, tz), Vector3(FORK_PLATE, absf(tip_y - FORK_PLATE - prong_bottom), 0.07), fork_mat)
		# the dog ring on the shaft, between the prongs: it slides with the fork
		_x_cylinder_in(fork, "DogRing", Vector3(fx, centre.y, tz), SHAFT_RADIUS + 0.008, DOG_LENGTH, steel)
		# the cam pin from the sleeve up to its band on the drum; the band is wide enough for the pin to slide along it
		_x_cylinder_in(_drum_pivot, "DrumGroove", Vector3(fx - x, 0.0, 0.0), DRUM_RADIUS + 0.004, 2.0 * FORK_STROKE + 0.02, groove_mat)
		_box(fork, Vector3(fx, guide_y - 0.015, (guide_z + drum_z) * 0.5), Vector3(0.014, 0.02, absf(guide_z - drum_z)), fork_mat)
		_forks.append({"node": fork, "minus": 2 * k + 1, "plus": 2 * k + 2, "slide": 0.0})


# The gearbox case: two end walls that hold the bearings (a hole each for the mainshaft and the countershaft, the bearing seated
# in it), and a top, bottom, front and back wall around the gears, drum and guide rod with CASE_GAP to spare. Sized from the
# gears actually built, so a wider-ratio box gets a bigger case. Translucent so the gears can be inspected; set_case_visible()
# hides it. Estimate: wall thicknesses and clearances are not measured casting values.
func _build_case(centre: Vector3, main_z: float, counter_z: float, bearing_first: float, bearing_last: float) -> void:
	_case_parts.clear()
	var main_tip := 0.12
	var counter_tip := 0.12
	for pair in _gear_pairs:
		main_tip = maxf(main_tip, float(pair.input.get_meta("tip_radius")))
		counter_tip = maxf(counter_tip, float(pair.output.get_meta("tip_radius")))
	var drum_z := (main_z + counter_z) * 0.5
	var guide_z := drum_z + 0.22
	var y_max := centre.y + maxf(main_tip, counter_tip) + CASE_GAP
	var y_min := minf(centre.y - maxf(main_tip, counter_tip) - CASE_GAP, centre.y - DRUM_RISE - DRUM_RADIUS - 0.03 - CASE_GAP * 0.5)
	var z_min := counter_z - counter_tip - CASE_GAP
	var z_max := maxf(main_z + main_tip, guide_z + GUIDE_RADIUS * 1.7 + 0.03) + CASE_GAP
	var x_min := bearing_first + BEARING_LENGTH * 0.5
	var x_max := bearing_last - BEARING_LENGTH * 0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.52, 0.56, 0.3)
	mat.roughness = 0.5
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_case_material = mat
	var w := CASE_WALL
	var inner_x := x_max - x_min
	var height := y_max - y_min + 2.0 * w
	var depth := z_max - z_min + 2.0 * w
	for wall in [
			["CaseTop", Vector3((x_min + x_max) * 0.5, y_max + w * 0.5, (z_min + z_max) * 0.5), Vector3(inner_x, w, z_max - z_min)],
			["CaseBottom", Vector3((x_min + x_max) * 0.5, y_min - w * 0.5, (z_min + z_max) * 0.5), Vector3(inner_x, w, z_max - z_min)],
			["CaseFront", Vector3((x_min + x_max) * 0.5, (y_min + y_max) * 0.5, z_max + w * 0.5), Vector3(inner_x, y_max - y_min + 2.0 * w, w)],
			["CaseBack", Vector3((x_min + x_max) * 0.5, (y_min + y_max) * 0.5, z_min - w * 0.5), Vector3(inner_x, y_max - y_min + 2.0 * w, w)]]:
		var box := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = wall[2]
		box.mesh = mesh
		box.material_override = mat
		box.position = wall[1]
		box.set_meta("part", wall[0])
		add_child(box)
		_case_parts.append(box)
	for end_x in [bearing_first, bearing_last]:
		var end := CSGCombiner3D.new()
		end.name = "CaseEnd"
		end.set_meta("part", "CaseEnd")
		end.position = Vector3(end_x, (y_min + y_max) * 0.5, (z_min + z_max) * 0.5)
		var plate := CSGBox3D.new()
		plate.size = Vector3(BEARING_LENGTH, height, depth)
		plate.material = mat
		end.add_child(plate)
		for z in [main_z, counter_z]:
			var hole := CSGCylinder3D.new()
			hole.operation = CSGShape3D.OPERATION_SUBTRACTION
			hole.radius = BEARING_RADIUS + 0.0005
			hole.height = BEARING_LENGTH + 0.02
			hole.sides = 24
			hole.rotation.z = PI / 2.0 # along X
			hole.position = Vector3(0.0, centre.y - end.position.y, z - end.position.z)
			end.add_child(hole)
		add_child(end)
		_case_parts.append(end)


func set_case_visible(shown: bool) -> void:
	for part in _case_parts:
		if is_instance_valid(part):
			part.visible = shown


# A gear with its axis along X. Teeth are cut from the pitch circle, module × teeth / 2.
func _gear(teeth: int, at: Vector3, mat: Material, tooth_module := MODULE) -> CSGPolygon3D:
	var pitch := tooth_module * teeth * 0.5
	var pts := gear_outline(teeth, tooth_module)
	var csg := CSGPolygon3D.new()
	csg.polygon = pts
	csg.mode = CSGPolygon3D.MODE_DEPTH
	csg.depth = GEAR_WIDTH
	csg.material = mat
	csg.rotation.y = PI / 2.0 # extrude along X
	csg.position = at
	csg.set_meta("teeth", teeth)
	csg.set_meta("pitch_radius", pitch)
	csg.set_meta("tip_radius", pitch + tooth_module)
	add_child(csg)
	return csg


# shortcut: 20-degree spur profiles with straight root transitions; use measured helix and root fillets when available.
static func gear_outline(teeth: int, tooth_module: float) -> PackedVector2Array:
	var pitch := tooth_module * teeth * 0.5
	var root := pitch - 1.25 * tooth_module
	var tip := pitch + tooth_module
	var pressure := deg_to_rad(20.0)
	var base := pitch * cos(pressure)
	var start := maxf(root, base)
	var pitch_involute := tan(pressure) - pressure
	var half_tooth := PI / (2.0 * teeth)
	var points := PackedVector2Array()
	for tooth in teeth:
		var angle := TAU * tooth / teeth
		points.append(Vector2.from_angle(angle - PI / teeth) * root)
		var widths := PackedFloat32Array()
		for sample in 9:
			var radius := lerpf(start, tip, sample / 8.0)
			var alpha := acos(clampf(base / radius, -1.0, 1.0))
			var width := half_tooth + pitch_involute - (tan(alpha) - alpha)
			widths.append(width)
			if sample == 0:
				points.append(Vector2.from_angle(angle - width) * root)
			points.append(Vector2.from_angle(angle - width) * radius)
		for sample in range(8, -1, -1):
			var radius := lerpf(start, tip, sample / 8.0)
			points.append(Vector2.from_angle(angle + widths[sample]) * radius)
		points.append(Vector2.from_angle(angle + widths[0]) * root)
	return points


static func _driven_tooth_phase(teeth: int) -> float:
	return 180.0 / teeth if teeth % 2 == 0 else 0.0


func advance_primary(rpm: float, delta: float, ratio: float, crank_direction := -1.0) -> float:
	if not is_instance_valid(_primary_crank) or not is_instance_valid(_primary_clutch) or ratio <= 0.0:
		return 0.0
	var crank_step := rpm * 6.0 * maxf(delta, 0.0)
	_primary_crank_angle = fposmod(_primary_crank_angle + crank_direction * crank_step, 360.0)
	_primary_clutch_angle = fposmod(_primary_clutch_angle - crank_direction * crank_step / ratio, 360.0)
	_apply_primary_angles()
	return _primary_clutch_angle


func synchronize_primary(crank_deg: float, ratio: float, crank_direction: float) -> void:
	if ratio <= 0.0 or not is_instance_valid(_primary_crank) or not is_instance_valid(_primary_clutch):
		return
	_primary_crank_angle = fposmod(crank_direction * crank_deg, 360.0)
	_primary_clutch_angle = fposmod(-crank_direction * crank_deg / ratio, 360.0)
	_apply_primary_angles()


func _apply_primary_angles() -> void:
	_primary_crank.basis = Basis(Vector3.RIGHT, deg_to_rad(_primary_crank_angle)) * Basis(Vector3.UP, PI / 2.0)
	_primary_clutch.basis = Basis(Vector3.RIGHT, deg_to_rad(_primary_clutch_angle + _driven_tooth_phase(int(_primary_clutch.get_meta("teeth"))))) * Basis(Vector3.UP, PI / 2.0)


# Turns the drum to the selected gear's detent and slides the forks. delta <= 0 puts everything straight at the target.
func _apply_selector(selected_gear: int, delta: float) -> void:
	if not is_instance_valid(_drum_pivot):
		return
	var snap := delta <= 0.0
	var gear := clampi(selected_gear, 0, _gear_count)
	var target_angle := float(gear) * 360.0 / float(_gear_count + 1)
	_drum_angle = target_angle if snap else move_toward(_drum_angle, target_angle, DRUM_SPEED_DEG * delta)
	_drum_pivot.rotation.x = deg_to_rad(_drum_angle)
	for f in _forks:
		var target := 0.0
		if gear == int(f.minus):
			target = -FORK_STROKE
		elif gear == int(f.plus):
			target = FORK_STROKE
		f.slide = target if snap else move_toward(float(f.slide), target, FORK_SPEED * delta)
		(f.node as Node3D).position.x = float(f.slide)


# Puts the drum and forks at a gear at once (tests and still views).
func snap_selector(selected_gear: int) -> void:
	_apply_selector(selected_gear, 0.0)


func advance_transmission(wheel_rpm: float, delta: float, selected_gear: int, final_ratio: float, neutral_input_rpm := 0.0, input_direction := -1.0) -> void:
	_apply_selector(selected_gear, delta)
	var counter_step := wheel_rpm * 6.0 * maxf(delta, 0.0) * final_ratio
	_countershaft_angle = fposmod(_countershaft_angle + counter_step, 360.0)
	var main_step := neutral_input_rpm * 6.0 * maxf(delta, 0.0) * input_direction
	if selected_gear > 0 and selected_gear <= _gear_pairs.size():
		main_step = -counter_step * float(_gear_pairs[selected_gear - 1].ratio)
	_mainshaft_angle = fposmod(_mainshaft_angle + main_step, 360.0)
	for pair in _gear_pairs:
		pair.output_angle = fposmod(float(pair.output_angle) - main_step / float(pair.ratio), 360.0)
		pair.input.basis = Basis(Vector3.RIGHT, deg_to_rad(_mainshaft_angle)) * Basis(Vector3.UP, PI / 2.0)
		pair.output.basis = Basis(Vector3.RIGHT, deg_to_rad(pair.output_angle + _driven_tooth_phase(int(pair.output.get_meta("teeth"))))) * Basis(Vector3.UP, PI / 2.0)


# Where a gear pair's face ends along the shafts (the gear spans back from here by GEAR_WIDTH).
static func _gear_x(pair: int) -> float:
	return FIRST_PAIR_X + float(pair) * PAIR_SPACING


# Hub of the gear whose face ends at x, centred on the gear's width.
func _hub(x: float, y: float, z: float, mat: Material) -> void:
	_x_cylinder("GearHub", Vector3(x - GEAR_WIDTH * 0.5, y, z), HUB_RADIUS, HUB_LENGTH, mat)


func _x_cylinder(label: String, at: Vector3, radius: float, length: float, mat: Material) -> void:
	_x_cylinder_in(self, label, at, radius, length, mat)


func _x_cylinder_in(parent: Node3D, label: String, at: Vector3, radius: float, length: float, mat: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	var mi := MeshInstance3D.new()
	mi.name = label
	mi.set_meta("part", label) # Godot renames a duplicate name, so tests and tools find the part by this
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation.z = PI / 2.0 # along X
	parent.add_child(mi)


func _box(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)


func _shaft(at: Vector3, length: float, mat: Material) -> void:
	_shaft_named("Shaft", at, length, SHAFT_RADIUS, mat)


func _shaft_named(label: String, at: Vector3, length: float, radius: float, mat: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	var mi := MeshInstance3D.new()
	mi.name = label
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation.z = PI / 2.0 # along X
	add_child(mi)


static func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m
