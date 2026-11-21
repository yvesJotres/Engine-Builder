extends SceneTree

# The segmented choice (UiTheme.segmented): one button chosen, a tap calls back with its index, select changes it silently. The dyno screen's brake-load
# buttons report 0.25 to 1.0 and follow a load set elsewhere (the dyno cell's slider) by the nearest of the four.
# Run: godot --headless --path . -s res://tests/unit/ui/segmented_test.gd

const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")
var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	var taps := []
	var tray := UiTheme.segmented(["a", "b", "c"], 1, func(i: int) -> void: taps.append(i))
	root.add_child(tray)
	var buttons := tray.get_child(0).get_children()
	check(buttons.size() == 3 and (buttons[1] as Button).button_pressed, "the chosen one starts pressed")
	(buttons[2] as Button).pressed.emit()
	check(taps == [2], "a tap reports its index: %s" % [taps])
	UiTheme.segmented_select(tray, 0)
	check((buttons[0] as Button).button_pressed and taps == [2], "select changes the choice without a callback")

	var view := DynoView.new()
	root.add_child(view)
	await process_frame
	var loads := []
	view.brake_load_changed.connect(func(f: float) -> void: loads.append(f))
	var brake_buttons := view._brake_tray.get_child(0).get_children()
	(brake_buttons[3] as Button).pressed.emit()
	check(loads == [1.0], "100 percent reports 1.0: %s" % [loads])
	view.set_brake_load(0.7)
	check((brake_buttons[2] as Button).button_pressed, "0.7 shows as the nearest, 75")
	print("PASS segmented_test" if _fails == 0 else "FAIL segmented_test %d" % _fails)
	quit(1 if _fails > 0 else 0)
