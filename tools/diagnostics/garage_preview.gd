extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Pass an output path prefix after --")
		quit(1)
		return
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	if args.size() > 1:
		var preset: int = scene._panel._preset_ids.find(args[1])
		if preset < 0:
			push_error("Unknown preset: " + args[1])
			quit(1)
			return
		PanelPresets.select_preset(scene._panel, preset, false)
		scene.flush_rebuild()
	scene._set_cell(true)
	scene._on_quality_changed(1)
	for layer in scene.find_children("*", "CanvasLayer", true, false):
		if not scene._garage.is_ancestor_of(layer):
			layer.visible = false
	print("Preset ", scene._selected_preset_id, " resolution ", root.size)
	scene._orbit.yaw = -1.15
	scene._orbit.pitch = 0.24
	scene._orbit.distance = 13.0
	var start := 0
	for i in 170:
		await process_frame
		if i == 29:
			start = Time.get_ticks_usec()
			print("Warm ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		if i == 169:
			print("FPS ", 140000000.0 / (Time.get_ticks_usec()-start), " calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			root.get_texture().get_image().save_png(args[0] + ".png")
	scene._orbit.yaw = 2.18
	scene._orbit.distance = 16.0
	for i in 22:
		await process_frame
	root.get_texture().get_image().save_png(args[0] + "-reverse.png")
	if args.size() > 2 and args[2] == "room":
		for view in [
			["wide", -0.85, -0.15, 26.0, Vector3(0, 8, 0)],
			["front", 0.08, 0.18, 23.0, Vector3(0, 4, 0)],
			["top", -1.0, 1.35, 26.0, Vector3(0, 0, 0)],
		]:
			scene._orbit.yaw = view[1]
			scene._orbit.pitch = view[2]
			scene._orbit.distance = view[3]
			scene._orbit.target = view[4]
			for i in 12:
				await process_frame
			root.get_texture().get_image().save_png(args[0] + "-" + view[0] + ".png")
		scene._orbit.target = Vector3(0, 2.6, -2)
	scene._orbit.yaw = -1.15
	scene._orbit.pitch = 0.24
	scene._orbit.distance = 13.0
	scene._on_quality_changed(0)
	for i in 10:
		await process_frame
	root.get_texture().get_image().save_png(args[0] + "-low.png")
	quit()
