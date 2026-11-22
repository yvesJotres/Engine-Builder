extends SceneTree

# DOHC vs SOHC of the same engine, end-on along the crank (the camshafts show as circles) and oblique. Run windowed:
#   godot --path . -s res://tools/diagnostics/render_cam_layout.gd -- <preset id>

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var id := str(args[0]) if args.size() > 0 else "honda_cbr150r"
	var world := Node3D.new()
	root.add_child.call_deferred(world)
	await process_frame
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.08, 0.09, 0.11)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.75, 0.78, 0.82)
	environment.environment.ambient_light_energy = 0.9
	world.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, -35, 0)
	light.light_energy = 1.4
	world.add_child(light)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	world.add_child(camera)
	for layout in ["dohc", "sohc", "ohv"]:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		spec.cam_layout = layout
		var model := EngineModel.new()
		world.add_child(model)
		model.build(spec, id)
		model.update_crank(60.0)
		model.set_assembled_view(false) # inspection: the covers are off, so the cams and followers show
		var head := model.crank_position() + Vector3(0.0, 2.6, 0.0)
		camera.size = 5.0
		for view in [["end", Vector3(14.0, 1.0, 0.0)], ["oblique", Vector3(7.0, 4.0, 7.0)]]:
			camera.look_at_from_position(head + view[1], head)
			for i in 10:
				await process_frame
			var path := "res://tools/diagnostics/out/camlayout_%s_%s_%s.png" % [id, layout, view[0]]
			var status := root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
			print("CAPTURE %s status=%d" % [path, status])
		model.queue_free()
		await process_frame
	quit()
