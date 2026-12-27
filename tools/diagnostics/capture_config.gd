extends SceneTree

# One preset, three views (side of the whole run, three-quarter, engine and header close): the before/after record of
# every engine configuration. Run windowed, one process per preset:
#   godot --path . -s res://tools/diagnostics/capture_config.gd -- <preset_id> <out_dir>



func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var preset_id := str(args[0])
	var out_dir := str(args[1])

	var spec := EngineSpec.new()
	var preset: Dictionary = Presets.PRESETS[preset_id]
	for key in preset.keys():
		spec.set(key, preset[key])

	# build the bike the way main.gd _rebuild_scene does, so the diagnostic matches the game: preset_id into
	# EngineModel (valvetrain archetype is keyed off it), plus the Clutch, GearboxModel and FuelLine nodes the
	# game adds and this tool used to drop, the per-preset tank shell, and the ground plane.
	var model := EngineModel.new()
	get_root().add_child(model)
	model.build(spec, preset_id)
	get_root().add_child(Ground.new())
	var tank := FuelTankModel.new()
	get_root().add_child(tank)
	var tank_scene: PackedScene = null
	var tank_asset := "res://assets/models/%s/tank.glb" % preset_id
	if ResourceLoader.exists(tank_asset, "PackedScene"):
		tank_scene = load(tank_asset) as PackedScene
	tank.set_shell_scene(tank_scene)
	tank.set_capacity(spec.fuel_capacity_l)
	tank.place(model.highest_y() + 0.4, (model.crank_position().z + model.throttle_position().z) * 0.5, spec.tank_back_mm)
	var bounds: AABB = model.chassis_envelope()
	var half_width := maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25)
	var dt := Drivetrain.new()
	get_root().add_child(dt)
	dt.build(Ground.Y, GearboxModel.countershaft_position(model.crank_position(), spec), tank.outlet_position(),
		half_width, spec.abs_hardware(), bounds, spec, preset_id)
	if spec.v3r_style:
		dt.add_v3r_bodywork(tank.outlet_position())
	var primary_x: float = -model.primary_gear_x() if dt._chain_x < 0.0 else model.primary_gear_x()
	var clutch := Clutch.new()
	get_root().add_child(clutch)
	clutch.build(model.crank_position(), spec, primary_x)
	var gearbox := GearboxModel.new()
	get_root().add_child(gearbox)
	gearbox.build(model.crank_position(), spec, primary_x, dt._chain_x, not GearboxModel.CASE_CONFLICTS.has(preset_id))
	gearbox.synchronize_primary(0.0, spec.primary_ratio, model._rotation_direction)
	var fuel_line := FuelLine.new()
	get_root().add_child(fuel_line)
	fuel_line.build(tank.outlet_position(), model.fuel_feed_positions(), spec.induction)
	var layout := ExhaustLayout.build(spec, model.exhaust_ports(), model.crank_position(), Ground.Y, dt.rear_axle)
	var exhaust := Exhaust.new()
	get_root().add_child(exhaust)
	exhaust.build(layout, null)
	# default matches the game's "Transparent Engine" on (covers ghosted so the valvetrain and clutch show);
	# pass a third arg "assembled" for opaque covers, e.g. to record the solid clutch cover.
	var assembled := args.size() > 2 and str(args[2]) == "assembled"
	model.set_assembled_view(assembled)
	clutch.set_cover_assembled(assembled)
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
	var first: ExhaustLayout.Pipe = layout.pipes[0]
	var last: ExhaustLayout.Pipe = layout.pipes[-1]
	var mid: Vector3 = (first.pts[0] + last.pts[-1]) * 0.5
	await _shoot(cam, mid + Vector3(-18.0, 3.0, 0.0), mid, "%s/%s_side.png" % [out_dir, preset_id])
	await _shoot(cam, mid + Vector3(-13.0, 6.0, 9.0), mid, "%s/%s_three_quarter.png" % [out_dir, preset_id])
	var port: Vector3 = first.pts[0]
	await _shoot(cam, port + Vector3(-5.5, 2.0, 5.5), port, "%s/%s_engine.png" % [out_dir, preset_id])
	quit(0)


func _shoot(cam: Camera3D, eye: Vector3, target: Vector3, path: String) -> void:
	cam.global_position = eye
	cam.look_at(target, Vector3.UP)
	for i in 3:
		await process_frame
	var err := get_root().get_texture().get_image().save_png(path)
	print("%s: %s" % [path, "saved" if err == OK else str(err)])
