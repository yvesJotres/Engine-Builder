extends SceneTree

# t_4cb693e2 A6 evidence: real-window shots of the ignition and start tutorial cards, the SAME two cards both ways.
#   phone copy:  godot --path . --windowed --resolution 1671x771 -s tools/diagnostics/tutorial_touch_shots.gd -- OUT_DIR touch
#   desktop copy: godot --path . --windowed --resolution 1920x1080 -s tools/diagnostics/tutorial_touch_shots.gd -- OUT_DIR desktop
# The touch run sets _touch=true directly (a Windows probe cannot report an Android touchscreen), rebuilds the phone step
# list, and shows the pad-aware card; the desktop run changes nothing. The flag file is a throwaway and voice is off in shots.

const Tutorial := preload("res://scripts/tutorial/tutorial.gd")

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := String(args[0]) if args.size() > 0 else "user://touch_shots"
	var mode := String(args[1]) if args.size() > 1 else "touch"
	DirAccess.make_dir_recursive_absolute(out)
	Tutorial.FLAG_PATH = "user://tutorial_touch_shots_%s.cfg" % mode
	Tutorial.VOICE_ENABLED = false
	# A6 canvas: project.godot boots fullscreen (window/size/mode=3), so the CLI --resolution is
	# ignored and the R1 batch measured 1920x1080 on both modes. Force the window explicitly --
	# phone = A56 logical 1671x771, desktop = 1920x1080 -- before main lays out.
	var canvas := Vector2i(1671, 771) if mode == "touch" else Vector2i(1920, 1080)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(canvas)
	for i in 10:
		await process_frame
	print("canvas requested=%dx%d window=%s mode=%d viewport=%s" % [canvas.x, canvas.y,
		DisplayServer.window_get_size(), DisplayServer.window_get_mode(), root.get_visible_rect().size])
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 30:
		await process_frame
	main.start_tutorial()
	for i in 60:
		await process_frame
	var tut: Node = main._tutorial
	if mode == "touch":
		tut._touch = true
		tut._steps = tut._make_steps()
	var ids: Array = tut._steps.map(func(s: Dictionary) -> String: return String(s["id"]))
	for id in ["ignition", "start"]:
		tut._go(ids.find(id))
		for i in 90: # the card glides to its place
			await process_frame
		var img := get_root().get_viewport().get_texture().get_image()
		img.save_png("%s/card_%s_%s.png" % [out, id, mode])
		print("shot %s/card_%s_%s.png measured=%dx%d" % [out, id, mode, img.get_width(), img.get_height()])
	tut._end(false)
	await process_frame
	quit(0)
