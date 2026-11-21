extends SceneTree


func intersects(mesh: Mesh, from: Vector3, to: Vector3) -> bool:
	var faces := mesh.get_faces()
	for i in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(from, to, faces[i], faces[i + 1], faces[i + 2]) != null:
			return true
	return false


func _init() -> void:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["yamaha_rd350"]:
		spec.set(key, Presets.PRESETS["yamaha_rd350"][key])
	var four := Cylinder.new()
	four.setup(spec.bore_mm, spec.stroke_mm, spec.compression_ratio, spec.reciprocating_kg(), spec.rod_over_crank_radius())
	var model := EngineModel.new()
	root.add_child(model)
	model.build(spec, "yamaha_rd350")
	await process_frame
	for angle in [0.0, 45.0, 90.0, 120.0, 180.0, 270.0]:
		model.update_crank(angle)
		var displacement_m: float = (four.volume(angle) - four.clearance) / four.piston_area
		var model_displacement_m: float = (spec.stroke_mm * Units.MM_TO_SCENE - model._pistons[0].position.y) / Units.M_TO_SCENE
		assert(absf(displacement_m - model_displacement_m) < 1.0e-7)
	for i in spec.cylinders:
		var barrel := model._banks[i].get_node("TwoStrokeBarrel%d" % i) as CSGCombiner3D
		var mesh: Mesh = barrel.get_meshes()[1]
		var casting := barrel.get_node("Casting") as CSGCylinder3D
		var exhaust := barrel.get_node("ExhaustPortCut") as CSGBox3D
		var transfer := barrel.get_node("TransferPortRight") as CSGBox3D
		assert(not intersects(mesh, Vector3(0, casting.height, 0), Vector3(0, -casting.height, 0)))
		assert(not intersects(mesh, Vector3(0, exhaust.position.y, 0), Vector3(0, exhaust.position.y, casting.radius * 2.0)))
		assert(not intersects(mesh, Vector3(0, transfer.position.y, 0), Vector3(casting.radius * 2.0, transfer.position.y, 0)))
		assert(intersects(mesh, Vector3(0, casting.height * 0.45, 0), Vector3(0, casting.height * 0.45, casting.radius * 2.0)))
		var exhaust_anchor := model.to_local(model._banks[i].to_global(Vector3(barrel.position.x, barrel.position.y + exhaust.position.y, casting.radius)))
		assert(exhaust_anchor.distance_to(model._ports[i]) < 0.00001)
	model.update_crank(spec.exhaust_port_open_deg)
	var exhaust0 := model._banks[0].get_node("TwoStrokeBarrel0/ExhaustPortCut") as CSGBox3D
	var barrel0 := model._banks[0].get_node("TwoStrokeBarrel0") as CSGCombiner3D
	var crown: float = model._pistons[0].position.y + EngineModel.PISTON_CROWN * spec.bore_mm * Units.MM_TO_SCENE
	assert(absf(crown - (barrel0.position.y + exhaust0.position.y + exhaust0.size.y * 0.5)) < 0.00001)
	model.free()
	print("two_stroke_geometry_consistency_test: PASS")
	quit()
