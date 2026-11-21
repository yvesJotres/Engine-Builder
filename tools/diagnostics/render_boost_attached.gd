extends SceneTree

# Engines with their drawn turbo or blower. Run (needs a window): godot --path . -s res://tools/diagnostics/render_boost_attached.gd

func _init() -> void:
	var world := Node3D.new()
	root.add_child.call_deferred(world)
	await process_frame
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.1, 0.11, 0.13)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.87, 0.9)
	env.environment.ambient_light_energy = 0.9
	world.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, -35, 0)
	world.add_child(light)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.current = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/diagnostics/out"))
	for id in ["kawasaki_h2r"]:
		var spec := EngineSpec.new()
		for k in Presets.PRESETS[id]:
			spec.set(k, Presets.PRESETS[id][k])
		var model := EngineModel.new()
		world.add_child(model)
		model.build(spec, id)
		model.update_crank(100.0)
		var c := model.crank_position()
		camera.look_at_from_position(c + Vector3(1.0, 4.5, -7.0), c + Vector3(0.0, 0.8, -1.0))
		for i in 6:
			await process_frame
		var path := ProjectSettings.globalize_path("res://tools/diagnostics/out/boost_engine_%s.png" % id)
		print("capture %s: %d" % [path, root.get_texture().get_image().save_png(path)])
		model.queue_free()
		await process_frame
	quit(0)
