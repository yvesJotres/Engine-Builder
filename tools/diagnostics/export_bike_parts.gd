extends SceneTree

# Writes every visible part of a preset, engine included, as triangles in bike space, for tools/diagnostics/loose_parts.py.
#   godot --headless --path . -s res://tools/diagnostics/export_bike_parts.gd -- <out.txt> [preset]


func _init() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var id := str(args[1]) if args.size() > 1 else "yamaha_yzf_r1m"
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[id]:
		spec.set(key, Presets.PRESETS[id][key])
	var model := EngineModel.new()
	model.name = "Engine"
	get_root().add_child(model)
	model.build(spec, id)
	var bounds: AABB = model.chassis_envelope()
	var bike := Drivetrain.new()
	bike.name = "Bike"
	get_root().add_child(bike)
	bike.airbox = model.intake_envelope()
	bike.engine_boxes = BikeChassis.Frames.engine_boxes(model)
	bike.build(Ground.Y, GearboxModel.countershaft_position(model.crank_position(), spec),
		Vector3(0, model.highest_y() + 0.33, (model.crank_position().z + model.throttle_position().z) * 0.5 - 0.35),
		maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25), spec.abs_hardware(), bounds, spec, id)
	bike.update(0.0, 0.0, 0.016, 0.0)
	for i in 3: # the castings are cut out between frames
		await process_frame
	var file := FileAccess.open(str(args[0]), FileAccess.WRITE)
	for part: MeshInstance3D in get_root().find_children("*", "MeshInstance3D", true, false):
		if not part.is_visible_in_tree() or part.mesh == null:
			continue
		var line := PackedStringArray()
		for p in part.mesh.get_faces():
			var at := part.global_transform * p
			line.append("%.4f,%.4f,%.4f" % [at.x, at.y, at.z])
		file.store_line(str(part.get_path()).trim_prefix("/root/") + "|" + ";".join(line))
	for part: CSGShape3D in get_root().find_children("*", "CSGShape3D", true, false): # the castings
		if not part.is_visible_in_tree() or not part.is_root_shape():
			continue
		var solid := part.get_meshes()
		if solid.size() < 2:
			continue
		var line := PackedStringArray()
		for p in (solid[1] as Mesh).get_faces():
			var at := part.global_transform * p
			line.append("%.4f,%.4f,%.4f" % [at.x, at.y, at.z])
		file.store_line(str(part.get_path()).trim_prefix("/root/") + "|" + ";".join(line))
	file.close()
	print("saved")
	quit()
