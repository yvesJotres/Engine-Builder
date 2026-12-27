extends SceneTree

# The bike's two wheels on their own, side on, three-quarter and tread on. Run windowed:
#   godot --path . -s res://tools/diagnostics/render_r1m_wheels.gd -- <out_dir> [preset]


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
	bike.build(0.0, Vector3(0, 2, 0), Vector3(0, 4, 0), 0.85, false, AABB(), spec, preset_id)
	for node in bike.find_children("*", "GeometryInstance3D", true, false):
		var path := str(bike.get_path_to(node))
		(node as Node3D).visible = path.contains("Tyre") or path.contains("Rim")
	get_root().size = Vector2i(2000, 1300)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.75, 0.76, 0.78)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.72, 0.76)
	var world := WorldEnvironment.new()
	world.environment = env
	get_root().add_child(world)
	for item in [[Vector3(-40, 60, 0), 1.6], [Vector3(-20, 170, 0), 0.8]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = item[0]
		lamp.light_energy = item[1]
		get_root().add_child(lamp)
	var cam := Camera3D.new()
	cam.fov = 26.0
	get_root().add_child(cam)
	cam.current = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	var middle := (bike.front_axle + bike.rear_axle) * 0.5
	for shot: Array in [["side", middle + Vector3(33, 0, 0), middle], ["front", bike.front_axle + Vector3(13, 5, 12), bike.front_axle],
			["rear", bike.rear_axle + Vector3(13, 5, -12), bike.rear_axle], ["front_tread", bike.front_axle + Vector3(0, 0, 18), bike.front_axle],
			["rear_tread", bike.rear_axle + Vector3(0, 0, -18), bike.rear_axle]]:
		bike._wheel_pivot.visible = shot[0] in ["side"] or str(shot[0]).begins_with("rear")
		bike._front_wheel.visible = shot[0] in ["side"] or str(shot[0]).begins_with("front")
		cam.global_position = shot[1]
		cam.look_at(shot[2])
		for i in 4:
			await process_frame
		get_root().get_texture().get_image().save_png("%s/%s_wheels_%s.png" % [out_dir, preset_id, shot[0]])
	print("saved")
	quit()
