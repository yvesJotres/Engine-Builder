extends SceneTree

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Pass an output prefix and optional preset after --")
		quit(1)
		return
	var preset := args[1] if args.size() > 1 else "kawasaki_zx25r_se"
	var model := EngineModel.new()
	root.add_child(model)
	var spec := DynoRunner.spec_for(preset)
	model.build(spec, preset)
	model.set_assembled_view(false)
	model.update_crank(0.0)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-36,-30,0)
	root.add_child(light)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("23282e")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bbbbbb")
	var camera := Camera3D.new()
	camera.environment = env
	root.add_child(camera)
	var at := model.chamber_plug(0)
	var bank: Node3D = model._chambers[0].bank
	camera.position = at + bank.global_basis * Vector3(-0.35,0.08,1.45)
	camera.look_at(at + bank.global_basis * Vector3(0.35,-0.10,0), bank.global_basis.y)
	var cyls := []
	for i in spec.cylinders:
		cyls.append(TwoStrokeCylinder.new() if spec.stroke_type == "two_stroke" else Cylinder.new())
	var c = cyls[0]
	c.burn_energy = 1000
	c.temp = 2250
	for step in [[0.0,0.0,"cold"],[0.08,0.0,"spark"],[0.7,24.0,"burn"],[0.99,70.0,"expansion"]]:
		c._burnt = step[0]
		c.burn_energy_left = (1.0-c._burnt)*c.burn_energy
		c.phi = step[1]
		model.update_crank(c.phi)
		model.update_combustion(cyls,0.012)
		print(step[2], " ", model.chamber_local(0), " ", model.flame_local(0))
		for i in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		frame.resize(960,roundi(960.0 * frame.get_height()/frame.get_width()),Image.INTERPOLATE_LANCZOS)
		frame.save_png(args[0]+"-"+step[2]+".png")
	quit()
