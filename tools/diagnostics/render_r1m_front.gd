extends SceneTree

# The R1M's front end in its real colours, alone, from five sides. Run windowed:
#   godot --path . -s res://tools/diagnostics/render_r1m_front.gd -- <out_dir> [preset]


func _init() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var out_dir := str(args[0])
	var preset_id := str(args[1]) if args.size() > 1 else "yamaha_yzf_r1m"
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[preset_id]:
		spec.set(key, Presets.PRESETS[preset_id][key])
	var bike := Drivetrain.new()
	get_root().add_child(bike)
	bike.build(0.0, Vector3(0, 2, 0), Vector3(0, 4, 0), 0.85, spec.abs_hardware(), AABB(), spec, preset_id)
	for node in bike.find_children("*", "GeometryInstance3D", true, false):
		var part := node as Node3D
		part.visible = part.visible and ((part as GeometryInstance3D).global_transform * (part as GeometryInstance3D).get_aabb()).get_center().z > bike.front_axle.z - 5.2 \
			and not str(bike.get_path_to(part)).contains("/Frame")
	get_root().size = Vector2i(1800, 1800)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.75, 0.76, 0.78)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.72, 0.76)
	var world := WorldEnvironment.new()
	world.environment = env
	get_root().add_child(world)
	for item in [[Vector3(-40, 60, 0), 1.4], [Vector3(-20, 170, 0), 0.8], [Vector3(-10, -80, 0), 0.8]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = item[0]
		lamp.light_energy = item[1]
		get_root().add_child(lamp)
	var cam := Camera3D.new()
	cam.fov = 20.0
	get_root().add_child(cam)
	cam.current = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	var axle := bike.front_axle
	var top := axle + Vector3(0, 2.2, -0.8)
	for shot: Array in [["left", top + Vector3(27, 0, 0), top], ["foot", axle + Vector3(9, 1.5, 3), axle + Vector3(0, 0.3, -0.4)], ["foot_rear", axle + Vector3(8, 3, -9), axle + Vector3(0, 0.3, -0.4)],
			["front", top + Vector3(0, 0, 27), top], ["right", top + Vector3(-22, 4, 14), top], ["top", top + Vector3(9, 13, -16), top + Vector3(0, 2, -1)]]:
		cam.global_position = shot[1]
		cam.look_at(shot[2])
		for i in 4:
			await process_frame
		get_root().get_texture().get_image().save_png("%s/%s_front_%s.png" % [out_dir, preset_id, shot[0]])
	print("saved")
	quit()
