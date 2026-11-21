extends SceneTree

# A car preset as the game draws it: the engine, the car with its drivetrain around it, and the exhaust, from the side, from
# above, from below and from the rear quarter. Built the way main.gd builds a car. Needs a window.
# Run: godot --path . -s res://tools/diagnostics/render_car.gd -- <preset_id> [tag]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var id: String = args[0]
	var tag: String = args[1] if args.size() > 1 else "now"
	var world := Node3D.new()
	get_root().add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.1, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.73, 0.8)
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	for item in [[Vector3(-35.0, 40.0, 0.0), 1.6], [Vector3(20.0, -140.0, 0.0), 0.9]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = item[0]
		lamp.light_energy = item[1]
		world.add_child(lamp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	world.add_child(cam)
	cam.current = true
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[id]:
		spec.set(key, Presets.PRESETS[id][key])
	var engine := EngineModel.new()
	world.add_child(engine)
	engine.build(spec, id)
	var car := CarModel.new()
	world.add_child(car)
	car.build(spec, Ground.Y, engine)
	var layout := ExhaustLayout.build(spec, engine.exhaust_ports(), engine.crank_position(), Ground.Y, car.rear_axle, engine.exhaust_port_directions(), 0.0, car)
	engine.place_boost_on_exhaust(layout)
	var exhaust := Exhaust.new()
	world.add_child(exhaust)
	exhaust.build(layout, null)
	# the body hides what is under it, so the drive line views drop it (the real car has a floor; this one has a shell)
	var show_body := "--body" in args # the game hides the shell; pass --body to draw it
	await process_frame
	await process_frame
	car.set_shell_visible(show_body)
	var centre := car.world_point(Vector3(0.0, Ground.Y + 4.0, (car.rear_axle.z + car.front_axle.z) * 0.5))
	var forward := car.world_dir(Vector3.BACK) # the car's forward in the scene
	var right := car.world_dir(Vector3.RIGHT)
	var size := maxf(spec.vehicle_length_mm * Units.MM_TO_SCENE * 1.1, 40.0)
	print("%s: crank %s, engine at %.1f along the car, car forward %s, wheelbase %.0f mm, %d exhaust pipes" % [id, str(engine.crank_position()), car.engine_z, str(forward), spec.wheelbase_mm, layout.pipes.size()])
	var dir := ProjectSettings.globalize_path("res://tools/diagnostics/out")
	DirAccess.make_dir_recursive_absolute(dir)
	var views := [
		["side", right * 70.0, Vector3.UP],
		["top", Vector3(0.0, 70.0, 0.0), forward],
		["below", Vector3(0.0, -70.0, 0.0), forward],
		["quarter", right * 40.0 - forward * 40.0 + Vector3(0.0, 28.0, 0.0), Vector3.UP],
	]
	for view in views:
		cam.size = size
		cam.look_at_from_position(centre + view[1], centre, view[2])
		for i in 6:
			await process_frame
		var path := "%s/car_%s_%s_%s.png" % [dir, tag, id, view[0]]
		print("CAPTURE %s %s" % [path, "ok" if get_root().get_texture().get_image().save_png(path) == OK else "failed"])
	quit(0)
