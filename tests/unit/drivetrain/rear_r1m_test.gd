extends SceneTree

# The R1M's own rear brake: closed drilled disc, nothing fixed in the way of the turning parts, hoses and cup clear of the
# rest of the bike, and a pushrod that the pedal really moves.
# Run: godot --headless --path . -s tests/unit/drivetrain/rear_r1m_test.gd

const LINES := ["FrontFeed0", "FrontBrakeHose0", "RearFeed0", "RearBrakeHose0", "RearReservoirHose"]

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
	var brakes := bike.get_node("BrakeHardware")
	var axle: Vector3 = bike.rear_axle
	var wheel: Node3D = bike._wheel_pivot
	var disc_x: float = axle.x + (wheel.get_node("BrakeRotor") as Node3D).position.x

	# the turning parts
	var ring := wheel.get_node("BrakeRotor") as MeshInstance3D
	check(is_equal_approx(ring.get_aabb().size.y, 2.2), "a 220 mm disc (%.1f)" % (ring.get_aabb().size.y * 100.0))
	var half := BikeBrakes.ROTOR_THICKNESS * 0.5
	var ring_out := half + BikeBrakes.TONE_RING_THICKNESS
	var pad := INF
	var bracket := INF
	var arm := INF
	var inboard := INF
	var farthest := 0.0
	var spokes := 0.0
	for part: MeshInstance3D in wheel.get_node("Rim").find_children("*", "MeshInstance3D", true, false):
		for p in part.mesh.get_faces():
			var at := part.global_transform * p - axle
			if Vector2(at.y, at.z).length() > 0.7 and Vector2(at.y, at.z).length() < 1.5:
				spokes = maxf(spokes, absf(at.x))
	for part: MeshInstance3D in brakes.get_node("RearCaliper").find_children("*", "MeshInstance3D", true, false):
		for p in part.mesh.get_faces():
			var at := part.global_transform * p - axle
			var r := Vector2(at.y, at.z).length()
			farthest = maxf(farthest, r)
			inboard = minf(inboard, absf(at.x))
			if part.name == "Bracket":
				bracket = minf(bracket, absf(at.x) - absf(disc_x) - ring_out)
			elif r < 1.1:
				pad = minf(pad, absf(at.x - disc_x) - half)
	for part_name in ["Swingarm-1", "AxleHousing-1", "AxlePlate-1"]:
		var part := bike.get_node("Chassis/" + part_name) as MeshInstance3D
		for p in part.mesh.get_faces():
			var at := part.global_transform * p - axle
			if at.length() < 1.6:
				arm = minf(arm, absf(at.x) - absf(disc_x) - 0.12)
	print("disc to pad %.1f mm, ABS ring to bracket %.1f, bracket to arm %.1f, caliper to spokes %.1f, caliper to rim %.1f" % [pad * 100.0, bracket * 100.0, arm * 100.0, (inboard - spokes) * 100.0, (1.975 - farthest) * 100.0])
	for gap: Array in [["disc to pad", pad], ["ABS ring to bracket", bracket], ["bracket to arm", arm], ["caliper to spokes", inboard - spokes], ["caliper to rim", 1.975 - farthest]]:
		check(gap[1] > 0.0, "%s: %.1f mm" % [gap[0], gap[1] * 100.0])

	# the lines and the cup against everything they are not fixed to
	var boxes := []
	for root_node: Node in [bike, model]:
		for part: MeshInstance3D in root_node.find_children("*", "MeshInstance3D", true, false):
			if part.is_visible_in_tree() and part.mesh != null:
				boxes.append([part, part.global_transform * part.get_aabb()])
	for line_name: String in LINES:
		var line := brakes.get_node(line_name) as MeshInstance3D
		var route: PackedVector3Array = line.get_meta("route")
		var radius := RearR1M.FEED_R if line_name == "RearReservoirHose" else BikeBrakes.HOSE_RADIUS
		_clear(line_name, route, radius, boxes, ["Hose", "Feed", "Banjo", "Clip", "Spigot", "RearReservoir"] )
	var cup := brakes.get_node("RearReservoir") as MeshInstance3D
	var cap := brakes.get_node("RearReservoirCap") as MeshInstance3D
	_clear("cup", PackedVector3Array([cup.position - Vector3(0, 0.1, 0), cap.position]), RearR1M.CUP_R * 0.01 + 0.01, boxes, ["RearReservoir"])

	# the pedal's clevis drives the rod up into the cylinder, and the rod's ends stay on both
	var rod := brakes.get_node("RearPushrod") as MeshInstance3D
	var tips := []
	for press: float in [0.0, 1.0]:
		bike.update(0.0, 0.0, 0.016, press)
		var length := (rod.mesh as CylinderMesh).height
		var foot := rod.global_transform * Vector3(0, -length * 0.5, 0)
		var clevis := bike._brake_pedal.get_node("Clevis") as MeshInstance3D
		var pin := clevis.global_transform * clevis.get_aabb()
		check(pin.grow(0.01).has_point(foot), "brake %.0f: the rod sits on the pedal's clevis" % press)
		tips.append(rod.global_transform * Vector3(0, length * 0.5, 0))
	print("pushrod travel %.1f mm" % ((tips[1] - tips[0]).y * 100.0))
	check(tips[1].y - tips[0].y > 0.01, "the pedal pushes the rod up")
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)


func _clear(what: String, route: PackedVector3Array, radius: float, boxes: Array, skip: Array) -> void:
	var hull := AABB(route[0], Vector3.ZERO)
	for p in route:
		hull = hull.expand(p)
	hull = hull.grow(radius)
	var worst := INF
	var nearest := ""
	for item: Array in boxes:
		var part: MeshInstance3D = item[0]
		if not (item[1] as AABB).intersects(hull) or skip.any(func(word: String) -> bool: return str(part.name).contains(word)):
			continue
		var faces := part.mesh.get_faces()
		var gap := INF
		var spot := Vector3.ZERO
		for i in range(0, faces.size(), 3):
			var a := part.global_transform * faces[i]
			var b := part.global_transform * faces[i + 1]
			var c := part.global_transform * faces[i + 2]
			if not AABB(a, Vector3.ZERO).expand(b).expand(c).grow(0.001).intersects(hull):
				continue
			for k in route.size() - 1:
				var here := _segment_to_triangle(route[k], route[k + 1], a, b, c)
				if here < gap:
					gap = here
					spot = route[k]
		if gap < worst:
			worst = gap
			nearest = str(part.get_path()).get_slice("/", 3) + "/" + str(part.name)
		if gap < radius:
			check(false, "%s runs %.1f mm into %s near %s" % [what, (radius - gap) * 100.0, part.name, spot])
	print("%s: nearest is %s, %.1f mm clear" % [what, nearest, (worst - radius) * 100.0])


func _segment_to_triangle(p: Vector3, q: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	if Geometry3D.segment_intersects_triangle(p, q, a, b, c) != null:
		return 0.0
	var best := INF
	for edge: Array in [[a, b], [b, c], [c, a]]:
		var pair := Geometry3D.get_closest_points_between_segments(p, q, edge[0], edge[1])
		best = minf(best, pair[0].distance_to(pair[1]))
	var normal := (b - a).cross(c - a).normalized()
	for end: Vector3 in [p, q]:
		var foot := end - normal * normal.dot(end - a)
		if Geometry3D.ray_intersects_triangle(foot + normal, -normal, a, b, c) != null:
			best = minf(best, end.distance_to(foot))
	return best
