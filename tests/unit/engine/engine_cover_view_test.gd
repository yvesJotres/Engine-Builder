extends SceneTree


func intersects(mesh: Mesh, from: Vector3, to: Vector3) -> bool:
	var faces := mesh.get_faces()
	for i in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(from, to, faces[i], faces[i + 1], faces[i + 2]) != null:
			return true
	return false


func _init() -> void:
	# Rounded lower corners retain the full circular crank sweep.
	var lower := EngineModel._case_profile(Vector2(-1, 1).normalized(), 1.0)
	assert(lower.length() >= 1.0)
	assert(lower.length() < sqrt(2.0) - 0.02)
	var model := EngineModel.new()
	root.add_child(model)
	for preset_id in ["honda_cbr150r", "honda_cbr250rr", "ducati_panigale_v4"]:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[preset_id]:
			spec.set(key, Presets.PRESETS[preset_id][key])
		model.set_assembled_view(false)
		model.build(spec)
		# Inline cylinders may share a casting. Sump ribs and the alternator
		# are separate covers, so a fixed count per cylinder is incorrect.
		var names := model._covers.map(func(part): return part.name)
		assert(names.has(&"CrankcaseCover") and names.has(&"AlternatorCover"))
		assert(names.has(&"OilPan"))
		if names.has(&"InlineCylinderCasting"):
			assert(names.has(&"InlineCylinderHead") and names.has(&"InlineHeadGasket") and names.has(&"InlineCamCover"))
		else:
			for i in spec.cylinders:
				for prefix in ["CylinderCover", "HeadCover", "HeadGasket", "RockerCover"]:
					assert(names.has(StringName(prefix + str(i))))
		var alternator := model.get_node("AlternatorCover") as MeshInstance3D
		assert(alternator.material_override.vertex_color_use_as_albedo)
		assert(is_equal_approx(alternator.material_override.albedo_color.a, 0.2))
		var crank := model._crank_node as Crankshaft
		var case_mesh: Mesh = model._covers[0].mesh
		var case_size := case_mesh.get_aabb().size
		assert(not intersects(case_mesh, Vector3(-case_size.x, 0, 0), Vector3(case_size.x, 0, 0)))
		var shaft_hole := EngineSpec.MAIN_JOURNAL_RADIUS * Units.M_TO_SCENE + 0.02
		assert(not intersects(case_mesh, Vector3(-case_size.x, shaft_hole * 0.99, 0), Vector3(case_size.x, shaft_hole * 0.99, 0)))
		assert(intersects(case_mesh, Vector3(-case_size.x, shaft_hole * 0.9, shaft_hole * 0.9), Vector3(case_size.x, shaft_hole * 0.9, shaft_hole * 0.9)))
		assert(not intersects(case_mesh, Vector3.ZERO, Vector3(0, case_size.y, 0)))
		assert(intersects(case_mesh, Vector3.ZERO, Vector3(0, -case_size.y, 0)))
		assert(intersects(case_mesh, Vector3.ZERO, Vector3(0, 0, case_size.z)))
		var pin_eye := maxf(spec.bore_mm * Units.MM_TO_SCENE * 0.22, EngineSpec.CRANK_PIN_RADIUS * Units.M_TO_SCENE * 1.3)
		var swept_radius := maxf(spec.counterweight_radius_m() * Units.M_TO_SCENE, maxf(spec.web_arm_radius_m() * Units.M_TO_SCENE, spec.crank_throw_m() * Units.M_TO_SCENE + pin_eye))
		var case_inner := case_size.y * 0.5 - spec.bore_mm * Units.MM_TO_SCENE * 0.04
		assert(case_inner >= swept_radius + 0.01999)
		var supports := model._inspection_shells.filter(func(node): return node.name.begins_with("MainBearingSupport"))
		assert(supports.size() == crank.journals.size())
		var webs := model._inspection_shells.filter(func(node): return node.name.begins_with("BearingWeb"))
		assert(webs.size() == crank.journals.size() * 3)
		for i in supports.size():
			assert(is_equal_approx(supports[i].position.x, crank.journals[i].position.x))
			assert(is_equal_approx(supports[i].position.y, model._crank_y))
			assert(supports[i].visible)
			var journal_mesh := crank.journals[i].mesh as CylinderMesh
			assert(supports[i].mesh.get_aabb().size.y <= journal_mesh.height)
			var vertices: PackedVector3Array = supports[i].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var inner_radius := INF
			for vertex in vertices:
				inner_radius = minf(inner_radius, Vector2(vertex.x, vertex.z).length())
			assert(absf(inner_radius - journal_mesh.top_radius) < 0.00001)
			var journal_webs := webs.filter(func(node): return is_equal_approx(float(node.get_meta("journal_x")), crank.journals[i].position.x))
			assert(journal_webs.size() == 3)
			for web in journal_webs:
				var bounds: AABB = web.transform * web.get_aabb()
				assert(bounds.size.x <= journal_mesh.height)
				assert(web.visible)
		for i in spec.cylinders:
			var bore_surface := model._banks[i].get_node("BoreSurface%d" % i) as MeshInstance3D
			assert(bore_surface.visible)
			assert(absf(bore_surface.mesh.get_aabb().size.x - spec.bore_mm * 0.001 * Units.M_TO_SCENE * 1.01) < 0.001)
			assert(absf(bore_surface.mesh.get_aabb().size.z - spec.bore_mm * Units.MM_TO_SCENE * 1.01) < 0.001)
			assert(absf(bore_surface.mesh.get_aabb().get_center().z) < 0.001)
			var bore_material := bore_surface.material_override as StandardMaterial3D
			assert(bore_material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA)
			assert(bore_material.albedo_color.a > 0.0 and bore_material.albedo_color.a < 1.0)
		for cover in model._covers:
			assert(cover.visible)
		model.set_assembled_view(true)
		assert(is_equal_approx(alternator.material_override.albedo_color.a, 1.0))
		for cover in model._covers:
			assert(cover.visible)
		for shell in model._inspection_shells:
			assert(not shell.visible)
		for angle in range(0, 720, 15):
			model.update_crank(float(angle))
			for piston in model._pistons:
				assert(piston.position.is_finite())
		model.build(spec)
		assert(model._covers[0].visible)
		await process_frame
	model.free()
	print("engine_cover_view_test: PASS")
	quit(0)
