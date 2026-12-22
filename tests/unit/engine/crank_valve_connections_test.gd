extends SceneTree


func _init() -> void:
	await process_frame
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["kawasaki_zx25r"]:
		spec.set(key, Presets.PRESETS["kawasaki_zx25r"][key])
	var engine := EngineModel.new()
	root.add_child(engine)
	engine.build(spec, "kawasaki_zx25r")
	await process_frame
	var head := engine._banks[0].get_node("InlineCylinderHead") as CSGCombiner3D
	var head_bounds := (head.get_node("Casting") as CSGBox3D).size
	for x in engine._pin_x:
		assert(absf(x) < head_bounds.x * 0.5)
	for bank in engine._banks:
		for child in bank.get_children():
			assert(not str(child.name).begins_with("HeadCover"))
	engine.set_assembled_view(true)
	assert(head.visible)
	engine.set_assembled_view(false)
	assert(head.visible)
	var crank: Crankshaft = engine._crank_node
	for i in crank.throws.size():
		var pin: MeshInstance3D = crank.crank_pins[i]
		var half_pin := (pin.mesh as CylinderMesh).height * 0.5
		for side in 2:
			var web: CSGPolygon3D = crank.counterweights[i * 2 + side]
			var meshes := web.get_meshes()
			assert(meshes.size() >= 2)
			var bounds: AABB = web.transform * (meshes[1] as Mesh).get_aabb()
			assert(Geometry2D.is_point_in_polygon(Vector2(0, crank.throw_radius), web.polygon))
			var inner_edge := bounds.end.x if side == 0 else bounds.position.x
			assert(absf(inner_edge - (-half_pin if side == 0 else half_pin)) < 0.0001)
			var outer_x: float = crank.throws[i].position.x + (bounds.position.x if side == 0 else bounds.end.x)
			var nearest := INF
			for journal in crank.journals:
				var half: float = (journal.mesh as CylinderMesh).height * 0.5
				nearest = minf(nearest, absf(outer_x - (journal.position.x + (half if side == 0 else -half))))
			assert(nearest < 0.0001)
	for cam_index in engine._cams.size():
		var cam: Node3D = engine._cams[cam_index].node
		var lobes: Array[Node] = cam.find_children("*", "CSGPolygon3D", false, false)
		assert(lobes.size() == 2)
		for side in 2:
			var valve: Node3D = engine._valves[cam_index * 2 + side].node
			assert(valve.has_node("ValveTappet"))
			var lobe := lobes[side] as CSGPolygon3D
			var lobe_bounds: AABB = lobe.transform * (lobe.get_meshes()[1] as Mesh).get_aabb()
			assert(absf(cam.position.x + lobe_bounds.get_center().x - valve.position.x) < 0.0001)
			var bucket := valve.get_node("ValveTappet") as MeshInstance3D
			var axis := valve.transform.basis.y.normalized()
			var top := valve.position + axis * (bucket.position.y + (bucket.mesh as CylinderMesh).height * 0.5)
			# build() leaves the model posed at crank 0, so mid-lift cylinders sit
			# below the base-circle plane by exactly their drawn lift.
			var vd: Dictionary = engine._valves[cam_index * 2 + side]
			var lift: float = (vd.rest - valve.position).dot(vd.axis)
			assert(top.distance_to(cam.position + Vector3(valve.position.x - cam.position.x, 0, 0) - axis * EngineModel.CAM_BASE - axis * lift) < 0.0001)
	for side in 2:
		var first_cam: Node3D = engine._cams[side].node
		var last_cam: Node3D = engine._cams[6 + side].node
		var extension := first_cam.get_node("TimingCamExtension") as MeshInstance3D
		var pulley := first_cam.get_node("TimingCamPulley") as Node3D
		var extension_center := first_cam.position.x + extension.position.x
		var half_extension := (extension.mesh as CylinderMesh).height * 0.5
		var last_shaft := last_cam.get_child(0) as MeshInstance3D
		var last_end := last_cam.position.x + (last_shaft.mesh as CylinderMesh).height * 0.5
		assert(extension_center - half_extension <= last_end)
		assert(extension_center + half_extension >= first_cam.position.x + pulley.position.x)
		assert(engine._banks[0].has_node("CamBearing0%s" % ("Intake" if side == 0 else "Exhaust")))
	for angle in [0.0, 120.0, 240.0, 360.0, 480.0, 600.0]:
		engine.update_crank(angle)
		for i in engine._pistons.size():
			var piston: Node3D = engine._pistons[i]
			var rod: Node3D = engine._rods[i]
			assert(piston.has_node("PistonBody") and piston.has_node("WristPinBoss"))
			assert(piston.has_node("CompressionRing") and piston.has_node("OilRingRail"))
			assert(rod.get_node("RodWeb").mesh is ArrayMesh)
			assert(rod.has_node("BigEnd/RodCap") and rod.has_node("BigEnd/BearingShell"))
			assert(engine._rod_smalls[i].global_position.distance_to(piston.get_node("WristPin").global_position) < 0.0001)
			assert(engine._rod_bigs[i].global_position.distance_to(crank.crank_pins[i].global_position) < 0.0001)
			assert(absf(engine._rod_bigs[i].global_basis.y.dot(crank.crank_pins[i].global_basis.y)) > 0.9999)
			assert(engine._rod_bigs[i].mesh is ArrayMesh)
		for v in engine._valves:
			var spring: MeshInstance3D = v.spring
			var retainer: MeshInstance3D = v.node.get_node("ValveSpringRetainer")
			var retainer_bottom: Vector3 = v.node.position + v.axis * (retainer.position.y - (retainer.mesh as CylinderMesh).height * 0.5)
			var spring_bottom := spring.transform * Vector3(-0.05, 0, 0)
			var spring_top := spring.transform * Vector3(0.05, 0, 0)
			assert(spring_bottom.distance_to(v.rest + v.axis * (float(v.spring_base) - float(v.seat))) < 0.0001)
			assert(spring_top.distance_to(retainer_bottom) < 0.0001)
	engine.free()
	print("crank and valve connections: PASS")
	quit()
