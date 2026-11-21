extends SceneTree

# Gearbox captures for real presets, three views each, plus the clearances the picture should agree with.
# Needs a window. Run: godot --path . -s res://tools/diagnostics/render_gearbox_views.gd -- <preset>...


func _init() -> void:
	var world := Node3D.new()
	root.add_child.call_deferred(world)
	await process_frame
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.08, 0.09, 0.11)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.82, 0.85)
	env.environment.ambient_light_energy = 1.0
	world.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, 30, 0)
	light.light_energy = 1.3
	world.add_child(light)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	world.add_child(camera)
	var ids: Array = Array(OS.get_cmdline_user_args())
	if ids.is_empty():
		ids = ["honda_cbr1000rrr_sp"]
	for id in ids:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		var model := GearboxModel.new()
		world.add_child(model)
		var crank := Vector3(0.0, 1.0, 0.0)
		model.build(crank, spec, -0.6)
		var main_z := GearboxModel.mainshaft_position(crank, spec).z
		var counter_z := GearboxModel.countershaft_position(crank, spec).z
		var centre := Vector3(-0.1, crank.y + 0.1, (crank.z + counter_z) * 0.5)
		camera.size = 3.4
		for selected in [0, 3]:
			model.snap_selector(selected)
			for view in [["oblique", Vector3(3.5, 2.5, 3.0)], ["end", Vector3(0.0, 0.2, 5.0)], ["top", Vector3(0.0, 5.0, 0.2)], ["side", Vector3(5.0, 0.3, 0.0)]]:
				camera.look_at_from_position(centre + view[1], centre, Vector3.UP if view[0] != "top" else Vector3(0, 0, -1))
				for i in 8:
					await process_frame
				var path := ProjectSettings.globalize_path("res://tools/diagnostics/out/gearbox_%s_gear%d_%s.png" % [id, selected, view[0]])
				print("CAPTURE %s status=%d" % [path, root.get_texture().get_image().save_png(path)])
		model.queue_free()
		await process_frame
	quit()
