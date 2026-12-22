extends SceneTree

# The clutch control from the hand lever to the gearbox input shaft, on the assembled bike as main.gd builds it. Everything
# else is hidden in the isolated views. Needs a window.
# Run: godot --path . -s res://tools/diagnostics/capture_clutch_path.gd -- <preset> [tag]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var id: String = args[0]
	var tag: String = args[1] if args.size() > 1 else "now"
	root.size = Vector2i(1400, 1000)
	var world := Node3D.new()
	root.add_child.call_deferred(world)
	await process_frame
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.30, 0.33, 0.38)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.83, 0.9)
	env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	for item in [[Vector3(-35.0, 40.0, 0.0), 1.4], [Vector3(-20.0, -120.0, 0.0), 1.0]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = item[0]
		lamp.light_energy = item[1]
		world.add_child(lamp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.01
	world.add_child(cam)
	cam.current = true
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[id]:
		spec.set(key, Presets.PRESETS[id][key])
	var engine := EngineModel.new()
	world.add_child(engine)
	engine.build(spec, id)
	var crank := engine.crank_position()
	var bounds := engine.chassis_envelope()
	var bike := Drivetrain.new()
	world.add_child(bike)
	var half_width := maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25)
	bike.build(Ground.Y, GearboxModel.countershaft_position(crank, spec), Vector3(0, engine.highest_y() + 0.4, 0), half_width, spec.abs_hardware(), bounds, spec, id)
	var primary_x: float = -engine.primary_gear_x() if bike._chain_x < 0.0 else engine.primary_gear_x()
	var clutch := Clutch.new()
	world.add_child(clutch)
	clutch.build(crank, spec, primary_x)
	BikeControlLines.build(bike, engine, clutch, bounds, spec)
	var gearbox := GearboxModel.new()
	world.add_child(gearbox)
	gearbox.build(crank, spec, primary_x, bike._chain_x, not GearboxModel.CASE_CONFLICTS.has(id))
	for i in 4:
		await process_frame
	var out := signf(primary_x)
	var at := clutch.global_position
	var lever := bike._clutch_lever.global_position if is_instance_valid(bike._clutch_lever) else bike.to_global(bike._head)
	var dir := ProjectSettings.globalize_path("res://tools/diagnostics/out")
	DirAccess.make_dir_recursive_absolute(dir)
	var mid := (at + lever) * 0.5
	# name, target, offset, size, assembled engine and cover, lever pull
	for shot in [
			["bike", mid, Vector3(out * 12, 3, 6), 13.0, true, 0.0],
			["path", mid, Vector3(out * 12, 3, 6), 10.0, false, 0.0],
			["lever", lever, Vector3(3, 5, 5), 4.5, false, 0.0],
			["lever_in", lever, Vector3(3, 5, 5), 4.5, false, 1.0],
			["cover", at, Vector3(out * 6, 2.5, 4), 3.0, true, 0.0],
			["clutch", at, Vector3(out * 6, 2.5, 4), 2.6, false, 0.0],
			["clutch_top", at, Vector3(0.01, 8, 0.01), 2.6, false, 0.0],
			["clutch_rear_in", at, Vector3(0, 1.0, -8), 2.6, false, 1.0],
			["far_side", at, Vector3(-out * 6, 2.0, -3), 4.0, false, 0.0]]:
		var assembled: bool = shot[4]
		engine.visible = assembled
		clutch.set_cover_assembled(assembled)
		_isolate(bike, assembled)
		clutch.update(30.0, 1.0 - shot[5], 30.0)
		bike.update(0.0, 0.0, 0.0, 0.0, 0.0, shot[5])
		cam.size = shot[3]
		cam.look_at_from_position(shot[1] + shot[2], shot[1])
		for i in 5:
			await process_frame
		var path := "%s/clutchpath_%s_%s_%s.png" % [dir, tag, id, shot[0]]
		root.get_texture().get_image().save_png(path)
	print("CAPTURED ", id)
	quit(0)


# Only the bars, lever and clutch lines stay visible on the bike.
func _isolate(bike: Node3D, all: bool) -> void:
	for node in bike.find_children("*", "GeometryInstance3D", true, false):
		var path := str(bike.get_path_to(node))
		(node as GeometryInstance3D).visible = all or path.contains("Clutch") or (path.begins_with("Cockpit") and not path.contains("Right"))
