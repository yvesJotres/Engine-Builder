extends SceneTree


func _init() -> void:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["kawasaki_zx25r"]:
		spec.set(key, Presets.PRESETS["kawasaki_zx25r"][key])
	var engine := EngineModel.new()
	root.add_child(engine)
	engine.build(spec, "kawasaki_zx25r")
	for child in engine.get_children():
		if child is Node3D and child != engine._crank_node:
			child.visible = false
	engine._flywheel.visible = false
	var primary_x := engine.primary_gear_x()
	var gearbox := GearboxModel.new()
	root.add_child(gearbox)
	gearbox.build(engine.crank_position(), spec, primary_x)
	var clutch := Clutch.new()
	root.add_child(clutch)
	clutch.build(engine.crank_position(), spec, primary_x)
	gearbox.synchronize_primary(30.0, spec.primary_ratio, engine._rotation_direction)
	clutch.update(gearbox._primary_clutch_angle, 1.0, gearbox._mainshaft_angle)
	engine.update_crank(30.0)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.16, 0.17, 0.19)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = 0.8
	root.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -40, 0)
	root.add_child(light)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.5
	camera.current = true
	var target := engine.crank_position().lerp(GearboxModel.countershaft_position(engine.crank_position(), spec), 0.5)
	for view in [["primary", Vector3(-5, 2, 3)], ["gearbox", Vector3(4, 2, -4)]]:
		camera.look_at_from_position(target + view[1], target)
		for frame in 12:
			await process_frame
		var path := "res://tools/diagnostics/out/power_path_%s.png" % view[0]
		assert(root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path)) == OK)
		print("CAPTURE ", path)
	camera.size = 1.8
	var coupling_target := clutch.position + Vector3(0.10, 0, 0)
	camera.look_at_from_position(coupling_target + Vector3(0.2, 3, 4), coupling_target)
	for frame in 12:
		await process_frame
	var coupling_path := "res://tools/diagnostics/out/power_path_clutch_coupling.png"
	assert(root.get_texture().get_image().save_png(ProjectSettings.globalize_path(coupling_path)) == OK)
	print("CAPTURE ", coupling_path)
	quit()
