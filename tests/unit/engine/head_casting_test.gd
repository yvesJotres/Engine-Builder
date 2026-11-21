extends SceneTree


func _init() -> void:
	await process_frame
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["honda_cbr150r"]:
		spec.set(key, Presets.PRESETS["honda_cbr150r"][key])
	var engine := EngineModel.new()
	root.add_child(engine)
	engine.build(spec)
	var bank := engine.get_node("Bank0")
	var head := bank.get_node("HeadCover0") as CSGCombiner3D
	await process_frame
	assert(head.get_meshes().size() >= 2)
	assert(head.find_children("ValveBore*", "CSGCylinder3D", false, false).size() == 4)
	assert(head.find_children("IntakePort*", "CSGCylinder3D", false, false).size() == 1)
	assert(head.find_children("ExhaustPort*", "CSGCylinder3D", false, false).size() == 1)
	assert(bank.has_node("SparkPlug0/CeramicInsulator"))
	assert(bank.has_node("HeadGasket0"))
	engine.set_assembled_view(true)
	assert(head.visible)
	engine.set_assembled_view(false)
	assert(head.visible)
	assert((head.material_override as StandardMaterial3D).albedo_color.a < 1.0)
	engine.free()
	for id in ["kawasaki_zx25r", "honda_cbr1000rrr_sp", "ducati_panigale_v4"]:
		var test_spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			test_spec.set(key, Presets.PRESETS[id][key])
		var model := EngineModel.new()
		root.add_child(model)
		model.build(test_spec, id)
		if id == "kawasaki_zx25r":
			assert(model._banks[0].has_node("InlineCylinderBaseGasket"))
		var ports := model.exhaust_ports()
		var directions := model.exhaust_port_directions()
		var layout := ExhaustLayout.build(test_spec, ports, model.crank_position(), Ground.Y, Vector3.ZERO, directions)
		for i in test_spec.cylinders:
			var cylinder_bank: Node3D = model._banks[i]
			var cylinder_head: CSGCombiner3D = model._banks[0].get_node("InlineCylinderHead") if id == "kawasaki_zx25r" else cylinder_bank.get_node("HeadCover%d" % i)
			var intake_holes := cylinder_head.find_children("IntakePort*", "CSGCylinder3D", false, false)
			var exhaust_holes := cylinder_head.find_children("ExhaustPort*", "CSGCylinder3D", false, false)
			var hole_index := i if id == "kawasaki_zx25r" else 0
			var intake: CSGCylinder3D = intake_holes[hole_index]
			var exhaust: CSGCylinder3D = exhaust_holes[hole_index]
			var joint: Node3D = cylinder_bank.get_node("IntakePortJoint%d" % i)
			var start: Vector3 = joint.get_meta("port")
			var stub_end: Vector3 = joint.get_meta("end")
			var hole_centre: Vector3 = cylinder_bank.to_local(intake.global_position)
			assert(absf(start.x - hole_centre.x) < 0.0001 and absf(start.y - hole_centre.y) < 0.0001)
			assert(is_equal_approx(absf(start.z - hole_centre.z), intake.height * 0.5 - test_spec.bore_mm * Units.MM_TO_SCENE * 0.02))
			assert(absf((stub_end - start).normalized().z) > 0.9999)
			assert(is_equal_approx(intake.radius, sqrt(Cylinder.runner_area_of(test_spec) / PI) * Units.M_TO_SCENE - IntakeModel.OPEN_TUBE_WALL))
			var exhaust_centre := model.to_local(exhaust.global_position)
			var local_port := model.to_local(ports[i])
			assert(exhaust_centre.distance_to(local_port) < exhaust.height * 0.5)
			var primary = layout.pipes.filter(func(p): return p.kind == "primary" and p.cyl == i)[0]
			assert(is_equal_approx(exhaust.radius, primary.radii[0] - Exhaust.WALL))
			assert(primary.pts[0].distance_to(ports[i]) < 0.0001)
			assert((primary.pts[1] - primary.pts[0]).normalized().dot(directions[i]) > 0.9999)
		model.free()
	print("head casting: PASS")
	quit()
