extends SceneTree

# The two-stroke expansion chamber isolated with the clutch it passes: engine and frame hidden, the clutch and the chamber's first
# sections drawn, from the outboard side, from below and from behind. Needs a window.
# Run: godot --path . -s res://tools/diagnostics/render_chamber_clutch.gd -- <preset> [tag]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var id: String = args[0] if args.size() > 0 else "yamaha_rd350"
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
	var bounds := engine.chassis_envelope()
	var half_width := maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25)
	var bike := Drivetrain.new()
	world.add_child(bike)
	var crank := engine.crank_position()
	bike.build(Ground.Y, GearboxModel.countershaft_position(crank, spec), Vector3(0, engine.highest_y() + 0.4, 0), half_width, spec.abs_hardware(), bounds, spec, id)
	var primary_x: float = -engine.primary_gear_x() if bike._chain_x < 0.0 else engine.primary_gear_x()
	var clutch := Clutch.new()
	world.add_child(clutch)
	clutch.build(crank, spec, primary_x)
	var exhaust := Exhaust.new()
	world.add_child(exhaust)
	exhaust.build(ExhaustLayout.build(spec, engine.exhaust_ports(), crank, Ground.Y, bike.rear_axle, engine.exhaust_port_directions(), bike._rear_axle_span))
	engine.visible = false
	bike.visible = false
	await process_frame
	await process_frame
	var main := GearboxModel.mainshaft_position(crank, spec)
	var centre := Vector3(primary_x, main.y - 0.4, main.z)
	var dir := ProjectSettings.globalize_path("res://tools/diagnostics/out")
	DirAccess.make_dir_recursive_absolute(dir)
	var sign := -1.0 if primary_x < 0.0 else 1.0
	for view in [["side", Vector3(sign * 8.0, 0.0, 0.0), 5.0], ["below", Vector3(sign * 1.0, -8.0, 0.5), 5.0], ["rear", Vector3(sign * 2.0, 0.5, -8.0), 5.0]]:
		cam.size = view[2]
		var up := Vector3.FORWARD if view[0] == "below" else Vector3.UP
		cam.look_at_from_position(centre + view[1], centre, up)
		for i in 6:
			await process_frame
		var path := "%s/chamber_clutch_%s_%s_%s.png" % [dir, tag, id, view[0]]
		print("CAPTURE %s %s" % [path, "ok" if get_root().get_texture().get_image().save_png(path) == OK else "failed"])
	quit(0)
