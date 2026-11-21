extends SceneTree

# Frame times from the title screen into the game, through the loading screen: every frame longer than 60 ms, which is where the screen
# (and its animation) stands still.
#   godot --path . --windowed -s tools/diagnostics/load_spikes.gd
func _init() -> void:
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	for i in 20:
		await process_frame
	var t0 := Time.get_ticks_msec()
	menu.play_button.pressed.emit()
	var last := t0
	var worst := []
	var frame := 0
	var after := 0
	while Time.get_ticks_msec() - t0 < 20000:
		await process_frame
		var now := Time.get_ticks_msec()
		if now - last > 60:
			worst.append("frame %d: %d ms (at +%d ms)" % [frame, now - last, now - t0])
		last = now
		frame += 1
		if get_nodes_in_group("loading_screen").is_empty():
			after += 1
			if after > 20:
				break
	print("loading screen gone after ", Time.get_ticks_msec() - t0, " ms")
	for w in worst:
		print(w)
	quit()
