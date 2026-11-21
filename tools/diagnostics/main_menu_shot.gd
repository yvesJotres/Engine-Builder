extends SceneTree

# A screenshot of the title screen in a real window, plus the credits dialog it opens (look-gate item 9: credits
# were theme-pass-only but never captured). Writes the requested path AND the antislop pair names into
# tools/diagnostics/out so the contact sheets have an after state for ui_main_menu and a credits row.
#   godot --path . --windowed --resolution 1280x720 -s tools/diagnostics/main_menu_shot.gd -- OUT.png
func _init() -> void:
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	for i in 90:
		await process_frame
	var path := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://main_menu.png"
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(path)
	var out := ProjectSettings.globalize_path("res://tools/diagnostics/out")
	DirAccess.make_dir_recursive_absolute(out)
	img.save_png(out + "/ui_main_menu.png")
	menu.credits_button.pressed.emit()
	for i in 24:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out + "/ui_credits.png")
	print("shot main menu + credits")
	quit()
