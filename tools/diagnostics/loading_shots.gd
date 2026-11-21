extends SceneTree

# Screenshots of the loading screen in a real window: the engine at three moments of the turn, then the fade into the game.
#   godot --path . --windowed -s tools/diagnostics/loading_shots.gd -- OUT_DIR
func _init() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://loading"
	DirAccess.make_dir_recursive_absolute(out)
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	for i in 20:
		await process_frame
	menu.play_button.pressed.emit()
	var shot := 0
	var start := Time.get_ticks_msec()
	var next_at := [250, 380, 520, 700]
	while shot < next_at.size() and Time.get_ticks_msec() - start < 6000:
		await process_frame
		if Time.get_ticks_msec() - start >= next_at[shot]:
			root.get_viewport().get_texture().get_image().save_png("%s/loading_%d.png" % [out, shot])
			shot += 1
	print("shots ", shot)
	quit()
