extends SceneTree

# Renders the forced-induction parts side by side for a visual check against docs/reference_images.
# Run (needs a window): godot --path . -s res://tools/diagnostics/render_boost_hardware.gd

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
	var parts := {
		"turbo": [BoostHardware.make_turbo(BoostHardware.load_part()), 0.9],
		"blower": [BoostHardware.make_centrifugal_blower(69.0), 0.8],
		"blow_off_valve": [BoostHardware.make_blow_off_valve(50.0), 1.0],
		"roots": [BoostHardware.make_roots_rotors(3, 150.0, 45.0, 60.0), 1.6],
	}
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.fov = 40.0
	camera.current = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/diagnostics/out"))
	for name in parts:
		var node: Node3D = parts[name][0]
		world.add_child(node)
		var centre := Vector3.ZERO
		var d: float = parts[name][1] * 2.6
		camera.look_at_from_position(centre + Vector3(d * 0.55, d * 0.45, d), centre)
		for i in 6:
			await process_frame
		var path := ProjectSettings.globalize_path("res://tools/diagnostics/out/boost_%s.png" % name)
		print("capture %s: %d" % [path, root.get_texture().get_image().save_png(path)])
		node.queue_free()
		await process_frame
	quit(0)
