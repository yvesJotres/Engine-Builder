extends SceneTree

# The whole bike with its gearbox, clutch, chain and exhaust, built the way main.gd builds it (the gearbox case is left off a
# preset listed in GearboxModel.CASE_CONFLICTS). Three views each: the side of the bike, a three-quarter view, and a close view of
# the gearbox and the crank behind it. Needs a window.
# Run: godot --path . -s res://tools/diagnostics/render_bike_gearbox.gd -- <preset>...


func _init() -> void:
	var world := Node3D.new()
	get_root().add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.1, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.64, 0.68, 0.76)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	for item in [[Vector3(-35.0, 40.0, 0.0), 1.8], [Vector3(20.0, -140.0, 0.0), 0.8], [Vector3(60.0, 5.0, 0.0), 0.5]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = item[0]
		lamp.light_energy = item[1]
		world.add_child(lamp)
	var cam := Camera3D.new()
	cam.fov = 34.0
	world.add_child(cam)
	cam.current = true
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/diagnostics/out"))
	for id in Array(OS.get_cmdline_user_args()):
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		var rig := Node3D.new()
		world.add_child(rig)
		var model := EngineModel.new()
		rig.add_child(model)
		model.build(spec, id)
		var tank := FuelTankModel.new()
		rig.add_child(tank)
		tank.place(model.highest_y() + 0.4, (model.crank_position().z + model.throttle_position().z) * 0.5, spec.tank_back_mm)
		var bounds: AABB = model.chassis_envelope()
		var half_width := maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25)
		var dt := Drivetrain.new()
		rig.add_child(dt)
		var crank := model.crank_position()
		dt.build(Ground.Y, GearboxModel.countershaft_position(crank, spec), tank.outlet_position(), half_width, spec.abs_hardware(), bounds, spec, id)
		var primary_x: float = -model.primary_gear_x() if dt._chain_x < 0.0 else model.primary_gear_x()
		var clutch := Clutch.new()
		rig.add_child(clutch)
		clutch.build(crank, spec, primary_x)
		var gearbox := GearboxModel.new()
		rig.add_child(gearbox)
		gearbox.build(crank, spec, primary_x, dt._chain_x, not GearboxModel.CASE_CONFLICTS.has(id))
		gearbox.snap_selector(3)
		var layout := ExhaustLayout.build(spec, model.exhaust_ports(), crank, Ground.Y, dt.rear_axle, model.exhaust_port_directions(), dt._rear_axle_span)
		var exhaust := Exhaust.new()
		rig.add_child(exhaust)
		exhaust.build(layout, null)
		await process_frame
		await process_frame
		var main_z := GearboxModel.mainshaft_position(crank, spec).z
		var counter_z := GearboxModel.countershaft_position(crank, spec).z
		var box_centre := Vector3(crank.x, crank.y - 0.1, (crank.z + counter_z) * 0.5)
		var whole := Vector3(crank.x, crank.y - 0.8, (crank.z + dt.rear_axle.z) * 0.5)
		await _shoot(cam, whole + Vector3(-26.0, 1.5, 0.0), whole, 34.0, "%s/bike_%s_side.png" % [ProjectSettings.globalize_path("res://tools/diagnostics/out"), id])
		await _shoot(cam, whole + Vector3(-19.0, 8.0, 14.0), whole, 34.0, "%s/bike_%s_three_quarter.png" % [ProjectSettings.globalize_path("res://tools/diagnostics/out"), id])
		await _shoot(cam, box_centre + Vector3(-6.5, 2.2, 3.2), box_centre, 34.0, "%s/bike_%s_gearbox.png" % [ProjectSettings.globalize_path("res://tools/diagnostics/out"), id])
		print("%s: crank z %.2f, mainshaft %.2f, countershaft %.2f, rear axle z %.2f, chain x %.2f, case %s" % [id, crank.z, main_z, counter_z, dt.rear_axle.z, dt._chain_x,
			"off (known conflict)" if GearboxModel.CASE_CONFLICTS.has(id) else "on"])
		rig.queue_free()
		await process_frame
	quit(0)


func _shoot(cam: Camera3D, eye: Vector3, target: Vector3, fov: float, path: String) -> void:
	cam.fov = fov
	cam.global_position = eye
	cam.look_at(target, Vector3.UP)
	for i in 4:
		await process_frame
	var err := get_root().get_texture().get_image().save_png(path)
	print("CAPTURE %s %s" % [path, "ok" if err == OK else str(err)])
