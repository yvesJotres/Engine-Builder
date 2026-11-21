extends SceneTree


func intersects(mesh: Mesh, from: Vector3, to: Vector3) -> bool:
	var faces := mesh.get_faces()
	for i in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(from, to, faces[i], faces[i + 1], faces[i + 2]) != null:
			return true
	return false


func _init() -> void:
	await process_frame
	for id in ["honda_cbr150r", "honda_cbr250rr", "ducati_panigale_v4", "kawasaki_zx25r"]:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		var model := EngineModel.new()
		root.add_child(model)
		model.build(spec, id)
		await process_frame
		if id == "honda_cbr250rr":
			var bosses := model.get_node("CrankcaseCover").find_children("CaseBoss*", "MeshInstance3D", false, false)
			assert(bosses.size() == 4)
			var ribs := model.get_node("OilPan").find_children("SumpRib*", "MeshInstance3D", false, false)
			assert(ribs.size() == 12)
			model.set_assembled_view(false)
			assert((ribs[0].material_override as StandardMaterial3D).albedo_color.a < 1.0)
			assert((bosses[0].material_override as StandardMaterial3D).albedo_color.a < 1.0)
			model.set_assembled_view(true)
			assert((ribs[0].material_override as StandardMaterial3D).albedo_color.a == 1.0)
		for cam in model._cams:
			var bank: Node3D = model._banks[cam.cyl]
			var cover := model._banks[0].get_node_or_null("InlineCamCover") as CSGCombiner3D
			if cover == null:
				cover = bank.get_node("RockerCover%d" % cam.cyl)
			var casting := cover.get_node("Casting") as CSGBox3D
			var cavity := cover.get_node("CamCavity") as CSGBox3D
			var centre := cover.to_local(cam.node.global_position)
			var radius := EngineModel.CAM_BASE + maxf(spec.intake_lift_mm, spec.exhaust_lift_mm) * Units.MM_TO_SCENE
			assert(centre.y + radius < cavity.position.y + cavity.size.y * 0.5)
			assert(absf(centre.z) + radius < cavity.size.z * 0.5)
			var mesh: Mesh = cover.get_meshes()[1]
			var roof := casting.size.y * 0.5
			assert(not intersects(mesh, centre, centre + Vector3(0, radius, 0)))
			# Offset along the shaft to avoid the plug well on small-bore engines.
			assert(intersects(mesh, Vector3(centre.x + 0.16, roof - 0.04, centre.z), Vector3(centre.x + 0.16, roof + 0.04, centre.z)))
			assert(not intersects(mesh, Vector3(centre.x, roof - 0.04, 0), Vector3(centre.x, roof + 0.04, 0)))
			model.set_assembled_view(true)
			assert((cover.material_override as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED)
			model.set_assembled_view(false)
			assert((cover.material_override as StandardMaterial3D).albedo_color.a < 1.0)
		model.free()
	print("cam_cover_geometry_test: PASS")
	quit()
