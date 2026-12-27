extends SceneTree

# The three CBR250RR MC51 presets share the CBR250RR truss, tail brace, gull-arm swingarm, 112-link chain and 595 mm
# swingarm. The 1987 MC14 stays on its beam frame and generic twin arms.
# Run: godot --headless --path . -s tests/unit/drivetrain/cbr250rr_chassis_test.gd

const Seat := preload("res://scripts/model/bike/seat.gd")
const Frames := preload("res://scripts/model/bike/frames.gd")
const IDS := ["honda_cbr250rr", "honda_cbr250rr_2020", "honda_cbr250rr_sp_qs"]

var _fails := 0
var _checks := 0


func check(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	for id in IDS:
		_build(id)
	var mc14 := EngineSpec.new()
	for key in Presets.PRESETS["honda_cbr250rr_mc14"]:
		mc14.set(key, Presets.PRESETS["honda_cbr250rr_mc14"][key])
	check(mc14.frame_style == "beam" and mc14.swingarm_style == "double_sided", "MC14 keeps the beam frame and twin arms")
	print("RESULT: " + ("PASS (%d checks)" % _checks if _fails == 0 else "%d of %d failed" % [_fails, _checks]))
	quit(1 if _fails > 0 else 0)


func _build(id: String) -> void:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[id]:
		spec.set(key, Presets.PRESETS[id][key])
	check(spec.frame_style == "truss_cbr250rr", "%s uses the CBR250RR truss" % id)
	check(spec.swingarm_style == "gull", "%s uses the gull arm" % id)
	check(spec.final_drive_chain_links == 112, "%s has the stock 112-link chain" % id)
	check(absf(spec.pivot_back_mm - 7.2) < 0.01, "%s has the 7.2 mm pivot shift" % id)
	var engine := EngineModel.new()
	root.add_child(engine)
	engine.build(spec, id)
	var tank := FuelTankModel.new()
	root.add_child(tank)
	tank.set_capacity(spec.fuel_capacity_l)
	tank.place(engine.highest_y() + 0.4, (engine.crank_position().z + engine.throttle_position().z) * 0.5, spec.tank_back_mm)
	var bounds: AABB = engine.chassis_envelope()
	var dt := Drivetrain.new()
	root.add_child(dt)
	dt.airbox = engine.intake_envelope()
	dt.tank_box = Seat.tank_box(tank)
	dt.tank_paint = Seat.tank_paint(tank)
	dt.engine_boxes = Frames.engine_boxes(engine)
	tank.fit_zx25r(engine.intake_envelope())
	dt.build(Ground.Y, GearboxModel.countershaft_position(engine.crank_position(), spec), tank.outlet_position(),
		maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25), spec.abs_hardware(), bounds, spec, id)
	var pivot := (dt.get_node("Chassis/SwingarmPivot") as Node3D).global_position
	var arm := dt.rear_axle.distance_to(pivot) * 100.0
	check(absf(arm - 595.0) < 1.0, "%s swingarm is 595 mm pivot to axle (%.1f mm)" % [id, arm])
	check(absf((dt.front_axle.z - dt.rear_axle.z) * 100.0 - spec.wheelbase_mm) < 0.5, "%s wheelbase follows the preset" % id)
	check(dt._chain_links == 112, "%s built with 112 chain links" % id)
	var right := dt.get_node_or_null("Chassis/Swingarm-1") as MeshInstance3D
	var left := dt.get_node_or_null("Chassis/Swingarm1") as MeshInstance3D
	check(right != null and left != null, "%s has both swingarm blades" % id)
	if right != null and left != null:
		check(right.material_override != null and right.material_override.resource_name == "alu", "%s gull arm is aluminium" % id)
		var rp: Array = right.get_meta("path")
		var lp: Array = left.get_meta("path")
		var rise := 0.0
		for i in mini(rp.size(), lp.size()):
			rise = maxf(rise, (rp[i] as Vector3).y - (lp[i] as Vector3).y)
		check(rise > 0.15, "%s has the right-hand gull rise (%.0f mm)" % [id, rise * 100.0])
	check(dt.has_node("Chassis/SubframeBrace-1") and dt.has_node("Chassis/SubframeBrace1"), "%s has the braced tail" % id)
	engine.free()
	tank.free()
	dt.free()
