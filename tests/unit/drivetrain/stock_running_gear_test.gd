extends SceneTree

const SCENE_UNITS_PER_MM := 0.01

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_bike("kawasaki_zx25r", 310.0, 24.2, true, 4, 1, 4, false)
	_check_bike("kawasaki_zx25r_se", 310.0, 24.2, true, 4, 1, 4, true)
	_check_bike("kawasaki_ninja_300", 290.0, 27.0, false, 2, 2, 3, false)
	print("stock_running_gear_test: %s" % ("PASS" if _failures == 0 else "FAIL"))
	quit(int(_failures > 0))


func _check_bike(id: String, front_diameter: float, rake: float, inverted: bool,
		front_pistons: int, rear_pistons: int, rear_bolts: int, factory_abs: bool) -> void:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[id]:
		spec.set(key, Presets.PRESETS[id][key])
	var bike := Drivetrain.new()
	root.add_child(bike)
	bike.build(Ground.Y, Vector3.ZERO, Vector3(0.0, 4.0, 0.0), 1.5, spec.abs_hardware(), AABB(), spec, id)
	var front := bike._front_wheel
	var rear := bike._wheel_pivot
	_check(not front.has_node("BrakeRotorLeft") and not bike.has_node("BrakeHardware/FrontCaliperLeft"), id,
		"one front disc and caliper")
	_check(not bike.has_node("BrakeHardware/RearTorqueArm"), id, "rear caliper uses the axle holder")
	_check_brake(bike, front, "Front", front_diameter, 5, front_pistons, factory_abs, inverted, id)
	_check_brake(bike, rear, "Rear", 220.0, rear_bolts, rear_pistons, factory_abs, inverted, id)

	var upper := bike.get_node("Chassis/ForkUpper-1") as MeshInstance3D
	var lower := bike.get_node("Chassis/ForkLower-1") as MeshInstance3D
	var stanchion := lower if inverted else upper
	var slider := upper if inverted else lower
	var stanchion_radius := (stanchion.mesh as CylinderMesh).top_radius
	_check(is_equal_approx(stanchion_radius * 2.0, 37.0 * SCENE_UNITS_PER_MM), id, "37 mm stanchions")
	_check((slider.mesh as CylinderMesh).top_radius > stanchion_radius, id, "outer slider surrounds the stanchion")
	_check(is_equal_approx(rad_to_deg(upper.basis.y.angle_to(Vector3.UP)), rake), id, "factory fork rake")
	var mount_bolt := bike.get_node("BrakeHardware/FrontCaliper/MountBolt0") as Node3D
	var axis := upper.global_basis.y if inverted else Vector3.RIGHT
	_check(absf(mount_bolt.global_basis.y.dot(axis)) > 0.995, id, "front caliper bolt orientation")
	bike.free()


func _check_brake(bike: Drivetrain, wheel: Node3D, label: String, diameter: float,
		bolts: int, pistons: int, has_abs: bool, inverted: bool, id: String) -> void:
	var rotor := wheel.get_node("BrakeRotor") as MeshInstance3D
	var caliper := bike.get_node("BrakeHardware/%sCaliper" % label) as Node3D
	var measure := rotor.get_aabb().size
	_check(is_equal_approx(measure.y, diameter * SCENE_UNITS_PER_MM), id, label + " disc diameter")
	var expected_thickness := 0.045 if not inverted and label == "Front" else 0.05
	_check(is_equal_approx(measure.x, expected_thickness), id, label + " disc thickness")
	_check(rotor.position.x < 0.0 and is_equal_approx(caliper.position.x, rotor.position.x), id,
		label + " caliper straddles the rider's right disc")
	_check(wheel.find_children("RotorBolt*", "MeshInstance3D", false, false).size() == bolts, id,
		label + " rotor fastener count")
	var outer_pistons := caliper.find_children("PistonOutboard*", "MeshInstance3D", false, false).size()
	var inner_pistons := caliper.find_children("PistonInboard*", "MeshInstance3D", false, false).size()
	_check(outer_pistons + inner_pistons == pistons, id, label + " caliper piston count")
	_check(inner_pistons == (2 if inverted and label == "Front" else 0), id, label + " opposed or sliding layout")
	for child in ["PadOutboard", "PadInboard"]:
		var pad := caliper.get_node(child) as MeshInstance3D
		var gap := absf(pad.position.x) - pad.get_aabb().size.x * 0.5 - measure.x * 0.5
		_check(gap > 0.0 and gap < 0.014, id, label + " pad clearance")
	var edge := rotor.get_node("RotorEdgeOuter") as MeshInstance3D
	var points: PackedVector3Array = edge.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var minimum := INF
	var maximum := 0.0
	for point in points:
		var r := Vector2(point.y, point.z).length()
		minimum = minf(minimum, r)
		maximum = maxf(maximum, r)
	_check((maximum - minimum > 0.02) == (not inverted), id, label + " petal edge")
	var ring := wheel.get_node_or_null("RotorCarrier/ABSToneRing") as MeshInstance3D
	var sensor := bike.get_node_or_null("BrakeHardware/" + label + "ABSSensor") as MeshInstance3D
	_check((ring != null) == has_abs and (sensor != null) == has_abs, id, label + " factory ABS hardware")
	if ring != null and sensor != null:
		var half_length := (sensor.mesh as CylinderMesh).height * 0.5
		var tip := sensor.to_global(Vector3(0.0, half_length, 0.0))
		var ring_face_x := ring.global_position.x - ring.get_aabb().size.x * 0.5
		_check(absf(ring_face_x - tip.x) < 0.012, id, label + " ABS pickup air gap")
	var fixed_position := caliper.global_position
	wheel.rotate_x(0.7)
	_check(caliper.global_position.is_equal_approx(fixed_position), id, label + " caliper stays on its mount")


func _check(ok: bool, id: String, message: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL %s %s" % [id, message])
