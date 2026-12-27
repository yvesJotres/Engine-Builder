extends SceneTree

# The R1M's own front end: the drilled plates are closed solids with their holes cut, and the turning parts stay clear of the
# fixed ones. Run: godot --headless --path . -s tests/unit/drivetrain/front_r1m_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _volume(mesh: Mesh) -> float:
	var faces := mesh.get_faces()
	var sum := 0.0
	for i in range(0, faces.size(), 3):
		sum -= faces[i].dot(faces[i + 1].cross(faces[i + 2])) / 6.0 # corners run clockwise seen from outside
	return sum


func _init() -> void:
	await process_frame
	var square := PackedVector2Array([Vector2(0, 0), Vector2(4, 0), Vector2(4, 4), Vector2(0, 4)])
	var hole := PackedVector2Array([Vector2(1, 1), Vector2(2, 1), Vector2(2, 2), Vector2(1, 2)])
	check(is_equal_approx(_volume(FrontR1M.plate(square, [hole], -0.5, 0.5)), 15.0), "a drilled plate holds its area times its thickness")
	check(is_equal_approx(_volume(FrontR1M.plate(square, [hole], 0.5, -0.5)), 15.0), "and is not inside out when built the other way")

	var spec := EngineSpec.new()
	var preset: Dictionary = Presets.PRESETS["yamaha_yzf_r1m"]
	for key in preset:
		spec.set(key, preset[key])
	var bike := Drivetrain.new()
	root.add_child(bike)
	bike.build(0.0, Vector3(0, 2, 0), Vector3(0, 4, 0), 0.85, true, AABB(), spec, "yamaha_yzf_r1m")
	var wheel: Node3D = bike._front_wheel
	var axle: Vector3 = bike.front_axle
	check(is_equal_approx(bike._front_disc_radius, 1.6), "320 mm discs (%.0f)" % (bike._front_disc_radius * 200.0))
	check(wheel.has_node("RotorCarrierLeft/ABSToneRingLeft") and not wheel.has_node("RotorCarrier/ABSToneRing"), "the ABS ring is on the left disc")
	var pickup := (bike.get_node("BrakeHardware/FrontABSSensor") as Node3D).global_position
	check(pickup.x > axle.x, "and so is its pickup")
	var spokes := 0.0 # the farthest any spoke reaches out where the caliper passes
	for part: MeshInstance3D in wheel.get_node("Rim").find_children("*", "MeshInstance3D", true, false):
		var to_wheel := wheel.global_transform.affine_inverse() * part.global_transform
		for p in part.mesh.get_faces():
			var at := to_wheel * p
			var r := Vector2(at.y, at.z).length()
			if r > 1.2 and r < 1.75:
				spokes = maxf(spokes, absf(at.x))
	for side: float in [-1.0, 1.0]:
		var suffix := "" if side < 0.0 else "Left"
		var disc := wheel.get_node("BrakeRotor" + suffix) as Node3D
		var caliper := bike.get_node("BrakeHardware/FrontCaliper" + suffix) as Node3D
		var nearest := INF
		var farthest := 0.0
		var inboard := INF
		for part: MeshInstance3D in caliper.find_children("*", "MeshInstance3D", true, false):
			for p in part.mesh.get_faces():
				var at := part.global_transform * p - axle
				var r := Vector2(at.y, at.z).length()
				farthest = maxf(farthest, r)
				inboard = minf(inboard, absf(at.x))
				if r < 1.6:
					nearest = minf(nearest, absf(at.x - disc.position.x))
		var foot := bike.get_node("Chassis/ForkFoot%d" % side) as Node3D
		for part: MeshInstance3D in foot.find_children("*", "MeshInstance3D", true, false):
			for p in part.mesh.get_faces():
				var at := part.global_transform * p - axle
				if Vector2(at.y, at.z).length() < 1.65:
					nearest = minf(nearest, absf(at.x - disc.position.x))
		var half := BikeBrakes.ROTOR_THICKNESS * 0.5
		print("side %+.0f: %.1f mm from the disc's face to a pad or the fork, %.1f mm caliper to rim, %.1f mm caliper to spokes" % [
			side, (nearest - half) * 100.0, (1.975 - farthest) * 100.0, (inboard - spokes) * 100.0])
		check(nearest > half, "side %+.0f: nothing fixed runs into the disc" % side)
		check(farthest < 1.975, "side %+.0f: the caliper fits inside the rim" % side)
		check(inboard > spokes, "side %+.0f: the caliper clears the spokes" % side)
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)
