extends SceneTree

# The R1M's authored bodywork.glb: what it holds, what it replaces, the Fairing switch, and its clearance to the tyres.
# Run: godot --headless --path . -s res://tests/unit/drivetrain/authored_bodywork_test.gd

const ID := "yamaha_yzf_r1m"
var _fails := 0


func _init() -> void:
	var bike := _build(ID, true)
	var chassis := bike.get_node("Chassis")
	_check(bike.bodywork != null and bike.bodywork.get_parent() == chassis, "the R1M builds its bodywork")
	if bike.bodywork != null:
		for part: String in ["Fairing/Panels", "Fairing/Windscreen", "TankShell", "Seat", "Tail", "FrontFender"]:
			_check(bike.bodywork.has_node(part), "bodywork has " + part)
		_check(bike.bodywork.position.is_equal_approx(bike.front_axle), "it sits on the front axle")
		_check(bike.bodywork.get_node("Fairing").visible, "the fairing shows by default")
		_check(_gap(bike, "FrontFender", bike.front_axle) > bike._front_tire_radius, "the mudguard clears the front tyre")
		_check(_gap(bike, "Tail", bike.rear_axle) > bike._rear_tire_radius, "the tail clears the rear tyre")
		_check(_gap(bike, "Seat", bike.rear_axle) > bike._rear_tire_radius, "the seat clears the rear tyre")
	_check(not chassis.has_node("Seat") and not chassis.has_node("FrontFender"), "no generated seat or mudguard under it")
	_check(chassis.find_children("FenderStay*", "", true, false).is_empty(), "no stays for the missing generated mudguard")
	bike.free()

	bike = _build(ID, false)
	_check(not bike.bodywork.get_node("Fairing").visible, "the switch hides the fairing")
	_check(bike.bodywork.get_node("TankShell").visible, "and leaves the tank")
	bike.free()

	bike = _build("no_such_preset", true)
	_check(bike.bodywork == null, "other presets have none")
	_check(bike.get_node("Chassis").has_node("Seat") and bike.get_node("Chassis").has_node("FrontFender"), "and keep the generated parts")
	bike.free()
	print("authored_bodywork_test: %s" % ("PASSED" if _fails == 0 else "FAILED (%d problems)" % _fails))
	quit(0 if _fails == 0 else 1)


func _build(preset: String, fairing: bool) -> Drivetrain:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[ID]:
		spec.set(key, Presets.PRESETS[ID][key])
	spec.fairing = fairing
	var bike := Drivetrain.new()
	root.add_child(bike)
	bike.build(-2.0, Vector3(0.0, 1.0, -1.5), Vector3(0.0, 5.0, 0.0), 1.5, false, AABB(), spec, preset)
	return bike


# The nearest any point of a part comes to the wheel's axis, over the middle of the tyre.
func _gap(bike: Drivetrain, part: String, axle: Vector3) -> float:
	var mesh := bike.bodywork.get_node(part) as MeshInstance3D
	var nearest := INF
	for point in mesh.mesh.get_faces():
		var at := bike.bodywork.transform * (mesh.transform * point) - axle
		if absf(at.x) < 0.3:
			nearest = minf(nearest, Vector2(at.y, at.z).length())
	return nearest


func _check(ok: bool, message: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + message)
