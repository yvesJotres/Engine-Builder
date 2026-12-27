extends SceneTree


func _init() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._process(1.0 / 60.0)
	var stats = main._stats
	var ok: bool = stats.get_parent() == main and not main._panel.is_ancestor_of(stats)
	ok = ok and stats._metrics.visible and stats._rpm.text.is_valid_float() and stats._sensors.text.contains("Exhaust")
	ok = ok and not stats._dyno_body.visible and stats._readings.get_child_count() > 0
	stats._toggle_dyno()
	await process_frame
	await process_frame
	var controls: Control = stats._dyno_body
	ok = ok and controls.visible and controls.get_global_rect().end.y <= stats._readings.get_global_rect().position.y
	# Car presets have no motorcycle dyno equipment.
	ok = ok and ((main._car_mode and main._cell == null) or (main._cell != null and main._cell._readout == null))
	# A shorter panel must scroll rather than place controls over the readings.
	stats._panel.anchor_bottom = 0.0
	stats._panel.offset_bottom = 360.0
	await process_frame
	await process_frame
	ok = ok and stats._scroll.get_v_scroll_bar().max_value > stats._scroll.get_v_scroll_bar().page
	ok = ok and controls.get_global_rect().end.y <= stats._readings.get_global_rect().position.y
	stats._toggle_stats()
	ok = ok and not stats._scroll.visible
	stats._toggle_stats()
	ok = ok and stats._scroll.visible
	main.free()
	print("RESULT: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
