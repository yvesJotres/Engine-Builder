extends SceneTree


func _init() -> void:
	var world := Node3D.new()
	root.add_child.call_deferred(world)
	await process_frame
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.12, 0.13, 0.15)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.8
	world.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, -35, 0)
	world.add_child(light)
	var bike := Drivetrain.new()
	world.add_child(bike)
	var spec := EngineSpec.new()
	var preset_id := ""
	if OS.get_cmdline_user_args().has("--zx25r"):
		preset_id = "kawasaki_zx25r"
		for key in Presets.PRESETS[preset_id]:
			spec.set(key, Presets.PRESETS[preset_id][key])
	if OS.get_cmdline_user_args().has("--belt"):
		spec.final_drive_style = "belt"
	if preset_id.is_empty():
		bike.build(0.0, Vector3(0, 2, 0), Vector3(0, 4, 0), 0.85, false, AABB(), spec)
	else:
		var engine := EngineModel.new()
		world.add_child(engine)
		engine.build(spec)
		var bounds := engine.chassis_envelope()
		var crank := engine.crank_position()
		var counter := GearboxModel.countershaft_position(crank, spec)
		bike.build(Ground.Y, counter, Vector3(0, 4, 0), maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25), true, bounds, spec, preset_id)
		var gearbox := GearboxModel.new()
		world.add_child(gearbox)
		gearbox.build(crank, spec, engine.primary_gear_x(), bike._chain_x)
		print("engine bounds %s, chain x %.3f, counter %s, rear %s" % [bounds, bike._chain_x, counter, bike.rear_axle])
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 8.0
	world.add_child(camera)
	var target := bike.rear_axle + Vector3(0, 0.5, 1.0)
	camera.look_at_from_position(target + Vector3(18, 5, 3), target)
	camera.current = true
	for i in 10:
		await process_frame
	var path := ProjectSettings.globalize_path("res://tools/diagnostics/out/drivetrain_%s.png" % (preset_id if not preset_id.is_empty() else spec.final_drive_style))
	var error := root.get_texture().get_image().save_png(path)
	print("Drivetrain screenshot: %s (%d)" % [path, error])
	quit(error)
