extends SceneTree

# The drawn differential, three views. Run (needs a window): godot --path . -s res://tools/diagnostics/render_differential.gd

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
	var d := CarDifferential.new()
	world.add_child(d)
	d.build(3.9)
	d.advance(0.7, 0.2)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.current = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/diagnostics/out"))
	var views := {"quarter": Vector3(3.2, 2.4, 4.4), "top": Vector3(0.01, 6.0, 0.01), "front": Vector3(0.0, 0.8, 6.0)}
	for name in views:
		camera.look_at_from_position(views[name], Vector3.ZERO, Vector3.FORWARD if name == "top" else Vector3.UP)
		for i in 5:
			await process_frame
		var path := ProjectSettings.globalize_path("res://tools/diagnostics/out/differential_%s.png" % name)
		print("capture %s: %d" % [path, root.get_texture().get_image().save_png(path)])
	quit(0)
