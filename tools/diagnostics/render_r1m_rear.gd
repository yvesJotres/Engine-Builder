extends SceneTree

# The R1M's rear brake, footrests and brake lines in their real colours, from six sides. Run windowed:
#   godot --path . -s res://tools/diagnostics/render_r1m_rear.gd -- <out_dir>


func _init() -> void:
	await process_frame
	var out_dir := str(OS.get_cmdline_user_args()[0])
	var id := "yamaha_yzf_r1m"
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[id]:
		spec.set(key, Presets.PRESETS[id][key])
	var model := EngineModel.new()
	get_root().add_child(model)
	model.build(spec, id)
	var bounds: AABB = model.chassis_envelope()
	var bike := Drivetrain.new()
	get_root().add_child(bike)
	bike.airbox = model.intake_envelope()
	bike.engine_boxes = BikeChassis.Frames.engine_boxes(model)
	bike.build(Ground.Y, GearboxModel.countershaft_position(model.crank_position(), spec),
		Vector3(0, model.highest_y() + 0.33, (model.crank_position().z + model.throttle_position().z) * 0.5 - 0.35),
		maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25), spec.abs_hardware(), bounds, spec, id)
	bike.update(0.0, 0.0, 0.016, 0.0)
	get_root().size = Vector2i(1800, 1500)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.75, 0.76, 0.78)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.95, 0.96, 1.0)
	var world := WorldEnvironment.new()
	world.environment = env
	get_root().add_child(world)
	for item in [[Vector3(-40, -60, 0), 1.6], [Vector3(-20, 170, 0), 0.8], [Vector3(-10, 80, 0), 0.8]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = item[0]
		lamp.light_energy = item[1]
		get_root().add_child(lamp)
	var cam := Camera3D.new()
	cam.fov = 20.0
	get_root().add_child(cam)
	cam.current = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	var axle := bike.rear_axle
	var pivot := (bike.get_node("Chassis/SwingarmPivot") as Node3D).position
	var hanger := pivot + Vector3(-1.8, 0.7, -1.3)
	for shot: Array in [["right", pivot + Vector3(-30, 1, -2), pivot + Vector3(0, 0.6, -2.4)], ["disc", axle + Vector3(-9, 2, -3), axle + Vector3(-1, 0.4, 0)], ["disc_top", axle + Vector3(-5, 8, 5), axle + Vector3(-1, 0.6, 0.3)],
			["hanger", hanger + Vector3(-10, 2.5, -3), hanger], ["hanger_rear", hanger + Vector3(-4, 4, -10), hanger], ["left", pivot + Vector3(16, 3, -5), pivot + Vector3(0, 0, -1)],
			["lines", pivot + Vector3(-9, 17, -6), pivot + Vector3(-0.8, 3, 2)]]:
		cam.global_position = shot[1]
		cam.look_at(shot[2])
		for i in 4:
			await process_frame
		get_root().get_texture().get_image().save_png("%s/%s_rear_%s.png" % [out_dir, id, shot[0]])
	print("saved")
	quit()
