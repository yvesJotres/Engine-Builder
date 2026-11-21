extends SceneTree

# A screenshot of the pause menu over the game, in a real window.
#   godot --path . --windowed -s tools/diagnostics/pause_menu_shot.gd -- OUT.png
func _init() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 40:
		await process_frame
	main._set_paused(true)
	for i in 20:
		await process_frame
	var path := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://pause_menu.png"
	root.get_viewport().get_texture().get_image().save_png(path)
	quit()
