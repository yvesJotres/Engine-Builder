extends SceneTree

# Use full-turn envelopes in engine coordinates, independent of the starting angle.
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", message)


func _init() -> void:
	await process_frame
	var count := 0
	for id in Presets.PRESETS:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		if spec.vehicle_type == "car" or spec.gear_ratios.is_empty():
			continue
		var engine := EngineModel.new()
		root.add_child(engine)
		engine.build(spec, id)
		await process_frame
		_check_drive(engine, id)
		count += 1
		engine.free()
	print("Drive sweeps: %d presets, %d failures" % [count, failures])
	quit(1 if failures or not count else 0)


func _check_drive(engine: EngineModel, id: String) -> void:
	var body := engine.get_node("CrankcaseCover") as MeshInstance3D
	var cover := engine.get_node("AlternatorCover") as MeshInstance3D
	var case_face := (body.transform * body.get_aabb()).end.x
	var cover_face := (cover.transform * cover.get_aabb()).position.x
	# a cam chain on the right runs between the crank's primary gear and the cover over the crank's end
	var right: bool = engine._spec.cam_drive_side == "right"
	if right:
		var clutch := Clutch.new()
		root.add_child(clutch)
		clutch.build(engine.crank_position(), engine._spec, engine.primary_gear_x())
		var end := clutch.get_node("CrankEndCover") as MeshInstance3D
		case_face = absf(engine.primary_gear_x()) + GearboxModel.GEAR_WIDTH
		cover_face = -(end.global_transform * end.get_aabb()).position.x
		clutch.free()
	var last := case_face
	for drive in engine._timing_chains:
		var half: float = drive.mesh.mesh.get_aabb().size.x * 0.5
		var x: float = -drive.x if right else drive.x
		check(x - half > last and x + half < cover_face, id + " timing lane crosses wall or adjacent chain")
		last = x + half
	if engine.has_node("AlternatorBackplate"):
		var plate := engine.get_node("AlternatorBackplate") as MeshInstance3D
		var edge := (plate.transform * plate.get_aabb()).end.x
		for item in engine._crank_node.get_children():
			if item.name.begins_with("FlangeBolt") or item.name == "FlywheelFlange":
				check((item.transform * item.get_aabb()).position.x > edge, id + " flange hits alternator backing")

	var weight := engine._balancer.get_node_or_null("BalancerWeight") as MeshInstance3D
	if weight == null:
		return
	var eccentric := weight.mesh as CylinderMesh
	var sweep := weight.position.length() + eccentric.top_radius
	var centre := engine._balancer.position
	var faces := body.transform * body.mesh.get_faces()
	_check_wall(faces, centre, eccentric.height * 0.5, sweep, id + " weight")
	_check_wall(faces, centre, engine._shaft_len * 0.5 + 0.08, 0.08, id + " balancer shaft")
	check(centre.distance_to(engine._crank_node.position) > sweep + EngineModel.crankcase_inner_radius(engine._spec), id + " weight against crank")
	for part in engine._covers + engine._two_stroke_exterior:
		if not (part is CSGCombiner3D or part.name == "OilPan"):
			continue
		var node: Node3D = part.get_node_or_null("Casting") if part is CSGCombiner3D else part
		if not node:
			continue
		var extent: Vector3
		if node is CSGBox3D:
			extent = node.size * 0.5
		elif node is CSGCylinder3D:
			extent = Vector3(node.radius, node.height * 0.5, node.radius)
		elif node is MeshInstance3D:
			extent = node.get_aabb().size * 0.5
		else:
			continue
		var middle := (node as MeshInstance3D).get_aabb().get_center() if node is MeshInstance3D else Vector3.ZERO
		var p := (node.to_local(engine._balancer.global_position) - middle).abs()
		var gap := Vector2(maxf(0, p.y - extent.y), maxf(0, p.z - extent.z)).length()
		check(p.x > extent.x + eccentric.height * 0.5 or gap > sweep, id + " weight vs " + str(part.name))
		check(p.x > extent.x + engine._shaft_len * 0.5 or gap > 0.08, id + " shaft vs " + str(part.name))

	var gears := [engine._crank_node.get_node("BalancerDrive")]
	for pivot in engine._balance_idlers:
		gears.append(pivot.get_child(0))
	gears.append(engine._balancer.get_node("BalancerDriven"))
	check(gears.size() == 4, id + " missing balance gearing")
	var previous := Vector3.ZERO
	var pitch := 0.0
	for i in gears.size():
		var gear := gears[i] as CSGPolygon3D
		var axis := engine.to_local(gear.global_position) - Vector3.RIGHT * (gear.depth * 0.5)
		var radius := 0.0
		for point in gear.polygon:
			radius = maxf(radius, point.length())
		var teeth := EngineModel.BALANCE_TEETH if i == 0 or i == gears.size() - 1 else EngineModel.IDLER_TEETH
		var current := radius * teeth / (teeth + 2.0)
		if i > 0:
			check(absf(previous.x - axis.x) < 0.00001 and absf(previous.distance_to(axis) - pitch - current) < 0.0001, id + " balance gear mesh")
		previous = axis
		pitch = current
		_check_wall(faces, axis, gear.depth * 0.5, radius, id + " gear %d" % i)
		for support in engine._inspection_shells:
			if support.name.begins_with("MainBearingSupport") or support.name.begins_with("BearingWeb"):
				var box: AABB = support.transform * support.get_aabb()
				check(box.end.x < axis.x - gear.depth * 0.5, id + " bearing crosses balance gear plane")


# Clip each candidate face to the swept width before testing its projection
# against the circular envelope. This catches contacts between vertices.
func _check_wall(faces: PackedVector3Array, centre: Vector3, half: float, radius: float, label: String) -> void:
	var extent := Vector3(half, radius, radius)
	for i in range(0, faces.size(), 3):
		if not TriBox.intersects(faces[i], faces[i + 1], faces[i + 2], centre, extent):
			continue
		var poly := PackedVector3Array([faces[i] - centre, faces[i + 1] - centre, faces[i + 2] - centre])
		for sign_x in [-1.0, 1.0]:
			var clipped := PackedVector3Array()
			for j in poly.size():
				var a := poly[j - 1]
				var b := poly[j]
				if (a.x * sign_x > half) != (b.x * sign_x > half):
					clipped.append(a.lerp(b, (sign_x * half - a.x) / (b.x - a.x)))
				if b.x * sign_x <= half:
					clipped.append(b)
			poly = clipped
		var projection := PackedVector2Array()
		for p in poly:
			projection.append(Vector2(p.y, p.z))
		var hit := projection.size() >= 3 and Geometry2D.is_point_in_polygon(Vector2.ZERO, projection)
		for j in projection.size():
			if Geometry2D.get_closest_point_to_segment(Vector2.ZERO, projection[j - 1], projection[j]).length() <= radius:
				hit = true
		if hit:
			check(false, label + " intersects crankcase")
			return
