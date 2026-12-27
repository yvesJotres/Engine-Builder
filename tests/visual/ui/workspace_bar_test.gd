extends SceneTree

var failures := 0

func check(condition: bool, detail: String) -> void:
	if not condition:
		push_error(detail)
		failures += 1

func settle() -> void:
	for i in 8:
		await process_frame

func _init() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await settle()
	var bar = main._workspace
	var panel = main._panel
	for width in [1920, 1280, 960, 720, 1440]:
		root.size = Vector2i(width, roundi(width * 0.5625))
		await settle()
		check(bar.visible == (width >= 1280), "Toolbar breakpoint %d" % width)
		if bar.visible:
			check(bar._bar.get_global_rect().end.x <= width - 185, "Performance strip clearance %d" % width)
			bar._focus_button.button_pressed = true
			check(not panel.visible and not main._stats.visible, "Focus hides inspectors")
			panel.builds_toggle.button_pressed = true
			check(panel.visible and main._stats.visible, "Opening Builds restores the inspectors")
			panel.builds_toggle.button_pressed = false
			main._set_paused(true)
			check(panel.workspace_rows[0].get_parent() == panel._top, "Paused setup owns its actions")
			main._set_paused(false)
			check(panel.workspace_rows[0].get_parent() == bar._bar, "Resume restores tools")
		else:
			check(panel.workspace_rows[1].get_parent() == panel._top, "Compact setup owns its views")
			check(panel._frame.get_global_rect().encloses(panel.workspace_rows[1].get_global_rect()) or panel._header_in_scroll,
				"Camera controls fit the panel")
	print("Workspace failures ", failures)
	quit(int(failures > 0))
