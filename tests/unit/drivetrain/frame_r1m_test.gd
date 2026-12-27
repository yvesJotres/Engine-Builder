extends SceneTree

# The R1M's engine is bolted into its frame at three places on each side, at the points read off the photos, and nothing of
# the mounts stands in the way of the chain, the swingarm, the shock, the hoses or the parts outside the crankcase.
# Run: godot --headless --path . -s tests/unit/drivetrain/frame_r1m_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	var id := "yamaha_yzf_r1m"
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[id]:
		spec.set(key, Presets.PRESETS[id][key])
	var model := EngineModel.new()
	root.add_child(model)
	model.build(spec, id)
	var bounds: AABB = model.chassis_envelope()
	var bike := Drivetrain.new()
	root.add_child(bike)
	bike.airbox = model.intake_envelope()
	bike.engine_boxes = BikeChassis.Frames.engine_boxes(model)
	bike.build(Ground.Y, GearboxModel.countershaft_position(model.crank_position(), spec),
		Vector3(0, model.highest_y() + 0.33, (model.crank_position().z + model.throttle_position().z) * 0.5 - 0.35),
		maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25), spec.abs_hardware(), bounds, spec, id)
	bike.update(0.0, 0.0, 0.016, 0.0)
	for i in 4:
		await process_frame
	var chassis := bike.get_node("Chassis")
	var pivot: Vector3 = (chassis.get_node("SwingarmPivot") as Node3D).position
	var engine: Array[PackedVector3Array] = []
	for part: Node in model.find_children("CylinderCover*", "", true, false) + model.find_children("*CylinderCasting", "", true, false) + model.find_children("CrankcaseCover", "", true, false):
		engine.append(_faces(part))
		for child in part.find_children("*", "Node3D", true, false):
			engine.append(_faces(child))
	var mounts := [] # everything that belongs to the engine's bolts
	for side: int in [-1, 1]:
		for joint: Array in [["FrameMountBolt", "FrameFrontBoss", "FrameMountSpacer", "EngineFrontLug", FrameR1M.FRONT, "FrameArm0_"],
				["FrameUpperBolt", "FrameUpperBoss", "FrameUpperSpacer", "EngineUpperLug", FrameR1M.REAR[0], "FrameSpar"],
				["FrameLowerBolt", "FrameLowerBoss", "FrameLowerSpacer", "EngineLowerLug", FrameR1M.REAR[1], "PivotPlate"]]:
			var word := "%s %d" % [joint[0], side]
			var parts := []
			for i in 4:
				var part := chassis.get_node_or_null("%s%d" % [joint[i], side]) as MeshInstance3D
				check(part != null, "%s%d is built" % [joint[i], side])
				if part == null:
					continue
				parts.append(_faces(part))
				mounts.append([part.name, parts[-1]])
			if parts.size() < 4:
				continue
			var bolt := _box(parts[0])
			var at := bolt.get_center() - pivot
			var wanted: Vector2 = joint[4] * 0.01
			if joint[0] == "FrameLowerBolt":
				var turned := Basis(Vector3.RIGHT, -bike._running_gear.frame_leg_tilt) * Vector3(0, wanted.y, wanted.x)
				wanted = Vector2(turned.z, turned.y)
			check(Vector2(at.z, at.y).distance_to(wanted) < 0.02, "%s at the photo's point (%.1f mm off)" % [word, Vector2(at.z, at.y).distance_to(wanted) * 100.0])
			var inner := minf(absf(bolt.position.x), absf(bolt.end.x))
			var outer := maxf(absf(bolt.position.x), absf(bolt.end.x))
			var lug := _box(parts[3])
			var boss := _box(parts[1])
			check(inner < minf(absf(lug.position.x), absf(lug.end.x)) + 0.02 and outer > maxf(absf(boss.position.x), absf(boss.end.x)) - 0.02, "%s runs through the lug and the frame" % word)
			check(_crosses(parts[1], _faces(chassis.get_node("%s%d" % [joint[5], side]))), "%s: the frame's boss is in the frame" % word)
			var held := false
			for casting in engine:
				held = held or _crosses(parts[3], casting)
			check(held, "%s: the engine's lug grows out of a casting" % word)
	# and what they must not touch; the rear caliper too, which swingarm_clearance_test only knows as a box
	for part: MeshInstance3D in bike.get_node("BrakeHardware/RearCaliper").find_children("*", "MeshInstance3D", true, false):
		mounts.append([part.name, _faces(part)])
	for name_start: String in ["Swingarm", "Shock", "Link", "Rocker", "FrontBrakeHose", "RearFeed", "FrontFeed", "Chain", "ShiftPedal"]:
		for part: MeshInstance3D in bike.find_children(name_start + "*", "MeshInstance3D", true, false):
			if part.mesh == null or part.mesh.get_surface_count() == 0:
				continue
			var other := _faces(part)
			for mount: Array in mounts:
				if _crosses(mount[1], other):
					check(false, "%s cuts into %s" % [mount[0], part.name])
	# the chain passes between the engine's lugs and the frame's legs. Its loop is read off the path: a headless run keeps no
	# MultiMesh transforms. A link is a plate high and one outer face wide.
	var half_wide: float = bike._dims.outer_face
	var half_high: float = bike._dims.pitch * 0.5
	check(bike._path.size() > 20, "the chain has a path")
	for mount: Array in mounts:
		var air := INF
		for j in range(0, mount[1].size(), 3):
			var low := INF
			var high := -INF
			for k in 3:
				low = minf(low, mount[1][j + k].x - bike._chain_x)
				high = maxf(high, mount[1][j + k].x - bike._chain_x)
			var beside := maxf(maxf(low, -high) - half_wide, 0.0)
			for i in bike._path.size():
				var a := bike._path[i]
				var b := bike._path[(i + 1) % bike._path.size()]
				var apart := INF
				for k in 3:
					var p := Vector2(mount[1][j + k].y, mount[1][j + k].z)
					var q := Vector2(mount[1][j + (k + 1) % 3].y, mount[1][j + (k + 1) % 3].z)
					var near := Geometry2D.get_closest_points_between_segments(a, b, p, q)
					apart = minf(apart, near[0].distance_to(near[1]))
				air = minf(air, Vector2(beside, maxf(apart - half_high, 0.0)).length())
		if air < 0.15:
			print("  %s to the chain: %.1f mm" % [mount[0], air * 100.0])
		check(air > 0.03, "%s clears the chain (%.1f mm)" % [mount[0], air * 100.0])
	print("frame_r1m_test: %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	quit(1 if _fails > 0 else 0)


func _faces(node: Node) -> PackedVector3Array:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return (node as MeshInstance3D).global_transform * (node as MeshInstance3D).mesh.get_faces()
	if node is CSGShape3D and (node as CSGShape3D).is_root_shape():
		var made := (node as CSGShape3D).get_meshes()
		if made.size() == 2:
			return (node as CSGShape3D).global_transform * (made[1] as Mesh).get_faces()
	return PackedVector3Array()


func _box(faces: PackedVector3Array) -> AABB:
	var box := AABB(faces[0], Vector3.ZERO)
	for p in faces:
		box = box.expand(p)
	return box


# Whether an edge of either surface goes through the other.
func _crosses(a: PackedVector3Array, b: PackedVector3Array) -> bool:
	if a.is_empty() or b.is_empty() or not _box(a).intersects(_box(b)):
		return false
	return _pierces(a, b, _box(b)) or _pierces(b, a, _box(a))


func _pierces(edges: PackedVector3Array, faces: PackedVector3Array, box: AABB) -> bool:
	var near := _box(edges).intersection(box).grow(0.001)
	var hit := PackedInt32Array()
	for j in range(0, faces.size(), 3):
		if AABB(faces[j], Vector3.ZERO).expand(faces[j + 1]).expand(faces[j + 2]).grow(0.0005).intersects(near):
			hit.append(j)
	for i in range(0, edges.size(), 3):
		if not AABB(edges[i], Vector3.ZERO).expand(edges[i + 1]).expand(edges[i + 2]).grow(0.0005).intersects(near):
			continue
		for k in 3:
			for j in hit:
				if Geometry3D.segment_intersects_triangle(edges[i + k], edges[i + (k + 1) % 3], faces[j], faces[j + 1], faces[j + 2]) != null:
					return true
	return false
