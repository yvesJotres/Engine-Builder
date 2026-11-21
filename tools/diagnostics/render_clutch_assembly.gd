extends SceneTree

# The clutch isolated with what it connects to: the primary gears, the mainshaft and the gearbox. The engine is built (it gives
# the crank position and the primary gear's place) but hidden. Views: oblique, end-on from the outboard side, side, and an
# engaged-against-released pair. Needs a window.
# Run: godot --path . -s res://tools/diagnostics/render_clutch_assembly.gd -- <preset> [tag]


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
	env.ambient_light_energy = 1.0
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
	engine.visible = false
	var crank := engine.crank_position()
	var primary_x: float = engine.primary_gear_x()
	var gearbox := GearboxModel.new()
	world.add_child(gearbox)
	gearbox.build(crank, spec, primary_x, NAN, false)
	var clutch := Clutch.new()
	world.add_child(clutch)
	clutch.build(crank, spec, primary_x)
	gearbox.snap_selector(0)
	clutch.update(30.0, 1.0, 30.0)
	await process_frame
	await process_frame
	var main := GearboxModel.mainshaft_position(crank, spec)
	var centre := Vector3(primary_x, main.y, (crank.z + main.z) * 0.5)
	var dir := ProjectSettings.globalize_path("res://tools/diagnostics/out")
	DirAccess.make_dir_recursive_absolute(dir)
	print("%s: primary_x %.2f, clutch at x %.2f, mainshaft z %.3f, crank z %.3f, basket radius %.2f" % [id, primary_x, clutch.position.x, main.z, crank.z, Clutch.BASKET_RADIUS])
	cam.size = 3.2
	var sign := -1.0 if primary_x < 0.0 else 1.0
	for view in [["oblique", Vector3(sign * 4.0, 2.6, 3.4), 3.2], ["end", Vector3(sign * 6.0, 0.0, 0.0), 3.0], ["side", Vector3(0.0, 0.3, 6.0), 3.2]]:
		cam.size = view[2]
		cam.look_at_from_position(centre + view[1], centre if view[0] != "end" else Vector3(centre.x, main.y, main.z))
		for i in 6:
			await process_frame
		var path := "%s/clutch_%s_%s_%s.png" % [dir, tag, id, view[0]]
		print("CAPTURE %s %s" % [path, "ok" if get_root().get_texture().get_image().save_png(path) == OK else "failed"])
	# released: the plates apart
	clutch.update(30.0, 0.0, 30.0)
	cam.size = 3.2
	cam.look_at_from_position(centre + Vector3(sign * 4.0, 2.6, 3.4), centre)
	for i in 6:
		await process_frame
	var released := "%s/clutch_%s_%s_released.png" % [dir, tag, id]
	print("CAPTURE %s %s" % [released, "ok" if get_root().get_texture().get_image().save_png(released) == OK else "failed"])
	quit(0)
