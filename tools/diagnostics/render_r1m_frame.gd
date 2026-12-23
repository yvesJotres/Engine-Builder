extends SceneTree

# Renders the R1M's chassis alone: the Chassis node of the drivetrain, every other drivetrain child hidden.
# Run windowed (get_image needs a renderer):
#   godot --path . -s res://tools/diagnostics/render_r1m_frame.gd -- <out_dir>


func _init() -> void:
	var out_dir := str(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else "tools/diagnostics/out/r1m_frame"
	var preset_id := "yamaha_yzf_r1m"
	var spec := EngineSpec.new()
	var preset: Dictionary = Presets.PRESETS[preset_id]
	for key in preset.keys():
		spec.set(key, preset[key])
	var model := EngineModel.new()
	get_root().add_child(model)
	model.build(spec, preset_id)
	var bounds: AABB = model.chassis_envelope()
	var half_width := maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25)
	var dt := Drivetrain.new()
	get_root().add_child(dt)
	dt.build(Ground.Y, GearboxModel.countershaft_position(model.crank_position(), spec), Vector3.INF,
		half_width, spec.abs_hardware(), bounds, spec, preset_id)
	var chassis := dt.find_child("Chassis", true, false) as Node3D
	# hide everything in the drivetrain except the chassis, and the engine too, so the frame reads on its own
	model.visible = false
	for child in dt.get_children():
		if child != chassis:
			(child as Node3D).visible = false
	await process_frame

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.1, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.64, 0.68, 0.76)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var world := WorldEnvironment.new()
	world.environment = env
	get_root().add_child(world)
	var cam := Camera3D.new()
	cam.fov = 38.0
	get_root().add_child(cam)
	cam.current = true
	for item in [[Vector3(-35.0, 40.0, 0.0), 1.8], [Vector3(20.0, -140.0, 0.0), 0.8], [Vector3(60.0, 5.0, 0.0), 0.5]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = item[0]
		lamp.light_energy = item[1]
		get_root().add_child(lamp)

	DirAccess.make_dir_recursive_absolute(out_dir)
	var centre := Vector3(0.0, 1.5, 0.0)
	await _shoot(cam, centre + Vector3(-22.0, 2.0, 0.0), centre, out_dir + "/r1m_frame_side.png")
	await _shoot(cam, centre + Vector3(-14.0, 7.0, 12.0), centre, out_dir + "/r1m_frame_three_quarter.png")
	quit(0)


func _shoot(cam: Camera3D, eye: Vector3, target: Vector3, path: String) -> void:
	cam.global_position = eye
	cam.look_at(target, Vector3.UP)
	for i in 3:
		await process_frame
	var err := get_root().get_texture().get_image().save_png(path)
	print("%s: %s" % [path, "saved" if err == OK else str(err)])
