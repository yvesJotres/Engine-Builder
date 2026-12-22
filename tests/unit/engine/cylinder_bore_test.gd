extends SceneTree


func intersects(mesh: Mesh, from: Vector3, to: Vector3) -> bool:
	var faces := mesh.get_faces()
	for i in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(from, to, faces[i], faces[i + 1], faces[i + 2]) != null:
			return true
	return false


func _init() -> void:
	for id in ["honda_cbr150r", "honda_cbr250rr_2020", "kawasaki_zx25r"]:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		var model := EngineModel.new()
		root.add_child(model)
		model.build(spec, id)
		await process_frame
		var barrel := model._banks[0].get_node("CylinderCover0" if id == "honda_cbr150r" else "InlineCylinderCasting") as CSGCombiner3D
		var meshes := barrel.get_meshes()
		assert(meshes.size() >= 2)
		var mesh: Mesh = meshes[1]
		var casting := barrel.get_node("Casting") as CSGBox3D
		var chamfer_x := casting.size.x * 0.5 - spec.bore_mm * Units.MM_TO_SCENE * 0.02
		var chamfer_z := casting.size.z * 0.5 - spec.bore_mm * Units.MM_TO_SCENE * 0.02
		assert(not intersects(mesh, Vector3(chamfer_x, casting.size.y, chamfer_z), Vector3(chamfer_x, -casting.size.y, chamfer_z)))
		var half_height := casting.size.y
		assert(barrel.find_children("CylinderBore*", "CSGCylinder3D", false, false).size() == spec.cylinders)
		for hole in barrel.find_children("CylinderBore*", "CSGCylinder3D", false, false):
			var x: float = hole.position.x
			assert(not intersects(mesh, Vector3(x, half_height, 0), Vector3(x, -half_height, 0)))
			# Probe the actual jacket between its two full-width flanges.
			var bore := spec.bore_mm * Units.MM_TO_SCENE
			for side in ([-1.0, 1.0] if spec.casting_profile == "ribbed_primary" else []):
				var start := Vector3(x, 0, side * bore * 0.57)
				var outside := Vector3(x, 0, side * bore * 0.61)
				assert(not intersects(mesh, start, outside))
				assert(intersects(mesh, Vector3(x, 0, side * bore * 0.52), start))
				for end in [-1.0, 1.0]:
					var offset: Vector3 = Vector3.UP * end * (casting.size.y * 0.5 - bore * 0.05)
					assert(intersects(mesh, start + offset, outside + offset))
			var metal_x := x + spec.bore_mm * Units.MM_TO_SCENE * 0.55
			assert(intersects(mesh, Vector3(metal_x, half_height, 0), Vector3(metal_x, -half_height, 0)))
		var gasket_names := ["HeadGasket0"] if id == "honda_cbr150r" else ["InlineHeadGasket", "InlineCylinderBaseGasket"]
		for name in gasket_names:
			var gasket := model._banks[0].get_node(name) as CSGCombiner3D
			var gasket_mesh: Mesh = gasket.get_meshes()[1]
			for hole in gasket.find_children("CylinderBore*", "CSGCylinder3D", false, false):
				var x: float = hole.position.x
				assert(not intersects(gasket_mesh, Vector3(x, 1, 0), Vector3(x, -1, 0)))
		model.free()
	print("cylinder_bore_test: PASS")
	quit()
