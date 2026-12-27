extends SceneTree

# The R1M's authored bodywork.glb: what it holds, what it replaces, and its clearance to the tyres and the seat rails.
# Run: godot --headless --path . -s res://tests/unit/drivetrain/authored_bodywork_test.gd

const ID := "yamaha_yzf_r1m"
var _fails := 0


func _init() -> void:
	await process_frame
	var bike := _build(ID)
	var chassis := bike.get_node("Chassis")
	_check(bike.bodywork != null and bike.bodywork.get_parent() == chassis, "the R1M builds its bodywork")
	if bike.bodywork != null:
		_check(bike.bodywork.position.is_equal_approx(bike.front_axle), "it sits on the front axle")
		var body := {}
		for part: String in ["Panels", "Windscreen", "Seat", "Tail", "Mudguard"]:
			var mesh := bike.bodywork.find_child(part, true, false) as MeshInstance3D
			_check(mesh != null, "bodywork has " + part)
			if mesh != null:
				body[part] = _points(mesh)
		if body.size() == 5:
			_check(_gap(body.Mudguard, bike.front_axle) > bike._front_tire_radius, "the mudguard clears the front tyre")
			_check(_gap(body.Panels, bike.front_axle) > bike._front_tire_radius, "the fairing clears the front tyre")
			_check(_gap(body.Tail, bike.rear_axle) > bike._rear_tire_radius, "the tail clears the rear tyre")
			_check(_gap(body.Seat, bike.rear_axle) > bike._rear_tire_radius, "the seat clears the rear tyre")
			for side: int in [-1, 1]:
				_check(_covers(body.Tail, _points(chassis.get_node("SeatRail%d" % side)), side), "the side cover goes round seat rail %d" % side)
	_check(not chassis.has_node("Seat") and not chassis.has_node("FrontFender"), "no generated seat or mudguard under it")
	_check(chassis.find_children("FenderStay*", "", true, false).is_empty(), "no stays for the missing generated mudguard")
	bike.free()

	bike = _build("no_such_preset")
	_check(bike.bodywork == null, "other presets have none")
	_check(bike.get_node("Chassis").has_node("Seat") and bike.get_node("Chassis").has_node("FrontFender"), "and keep the generated parts")
	bike.free()
	print("authored_bodywork_test: %s" % ("PASSED" if _fails == 0 else "FAILED (%d problems)" % _fails))
	quit(0 if _fails == 0 else 1)


func _build(preset: String) -> Drivetrain:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[ID]:
		spec.set(key, Presets.PRESETS[ID][key])
	var model := EngineModel.new()
	root.add_child(model)
	model.build(spec, ID)
	var bounds: AABB = model.chassis_envelope()
	var bike := Drivetrain.new()
	root.add_child(bike)
	bike.airbox = model.intake_envelope()
	bike.engine_boxes = BikeChassis.Frames.engine_boxes(model)
	bike.build(Ground.Y, GearboxModel.countershaft_position(model.crank_position(), spec),
		Vector3(0, model.highest_y() + 0.33, (model.crank_position().z + model.throttle_position().z) * 0.5 - 0.35),
		maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25), spec.abs_hardware(), bounds, spec, preset)
	model.free()
	return bike


func _points(mesh: MeshInstance3D) -> Array:
	return Array(mesh.global_transform * mesh.mesh.get_faces())


# The nearest any point comes to the wheel's axis, over the middle of the tyre.
func _gap(points: Array, axle: Vector3) -> float:
	var nearest := INF
	for at: Vector3 in points:
		if absf(at.x) < 0.3:
			nearest = minf(nearest, Vector2(at.y - axle.y, at.z - axle.z).length())
	return nearest


# Beside the seat's nose the cover reaches further out than the rail's widest point.
func _covers(cover: Array, rail: Array, side: int) -> bool:
	var widest := Vector3.ZERO
	for p: Vector3 in rail:
		if p.x * side > widest.x * side:
			widest = p
	var out := 0.0
	for p: Vector3 in cover:
		if absf(p.z - widest.z) < 0.3 and absf(p.y - widest.y) < 0.5:
			out = maxf(out, p.x * side)
	return out > widest.x * side


func _check(ok: bool, message: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + message)
