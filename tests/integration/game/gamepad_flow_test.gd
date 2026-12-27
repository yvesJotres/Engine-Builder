extends SceneTree

# End-to-end controller flow in the real game scene: pause/resume from the pad, the Engine setup route into a
# gamepad-navigable panel, the typing guard, and the new reset/aid bindings. No physical pad is needed: the events go
# through main._unhandled_input exactly as an unpressed GUI would deliver them.
# Run: godot --headless --path . -s tests/integration/game/gamepad_flow_test.gd (prints PASS or FAIL)

var _fails := 0


func _init() -> void:
	await process_frame
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 8:
		await process_frame
	main.set_process(false)

	# Start pauses and brings up the pause plate.
	main._unhandled_input(_button(Gamepad.PAUSE_BUTTON))
	check(main._paused, "Start pauses the game")
	check(main._pause.visible, "the pause plate is shown")

	# Back resumes while paused (the pause hint promises it).
	main._unhandled_input(_button(Gamepad.KILL_BUTTON))
	check(not main._paused, "Back resumes while paused")
	check(not main._pause.visible, "the pause plate hides again")

	# Pause -> Engine setup: keep paused, hide the plate, show the panel with pad focus enabled.
	main._set_paused(true)
	main._pause.setup_requested.emit()
	check(main._setup_open, "Engine setup opens from the pause menu")
	check(main._panel.visible, "setup shows the settings panel")
	check(main._panel.pad_navigation, "setup turns on pad navigation in the panel")
	check(not main._pause.visible, "the pause plate is hidden behind setup")

	# Start closes setup back to the pause plate, not to the game.
	main._unhandled_input(_button(Gamepad.PAUSE_BUTTON))
	check(not main._setup_open, "Start closes setup")
	check(main._paused, "closing setup stays paused")
	check(main._pause.visible, "closing setup returns to the pause plate")
	check(not main._panel.pad_navigation, "closing setup turns pad navigation off again")

	# Start resumes from the pause plate.
	main._unhandled_input(_button(Gamepad.PAUSE_BUTTON))
	check(not main._paused, "Start resumes the game")

	# A focused text field owns the pad: R3 must not reset the bike while naming a build.
	main._panel._build_name.grab_focus()
	check(main._typing_in_field(), "the build name field owns the keyboard/pad focus")
	main._sim.gear.gear = 2
	main._sim.speed = 12.0
	main._unhandled_input(_button(Gamepad.RESET_BUTTON))
	check(main._sim.gear.gear == 2 and main._sim.speed == 12.0, "R3 does nothing while a text field has focus")
	main.get_viewport().gui_release_focus()

	# R3 resets the bike to neutral, stopped, throttle shut.
	main._throttle = 0.6
	main._unhandled_input(_button(Gamepad.RESET_BUTTON))
	check(main._sim.gear.gear == 0, "R3 puts the gearbox in neutral")
	check(absf(main._sim.speed) < 0.001, "R3 stops the bike")
	check(main._throttle == 0.0, "R3 closes the throttle")

	# R3 on an open dyno stops/closes the dyno screen instead of resetting the bike.
	main._sim.gear.gear = 2
	main._sim.speed = 12.0
	main._dyno_view.open()
	main._unhandled_input(_button(Gamepad.RESET_BUTTON))
	check(not main._dyno_view.is_open(), "R3 closes an open dyno screen")
	check(main._sim.gear.gear == 2 and main._sim.speed == 12.0, "R3 on the dyno screen does not reset the bike")

	# While paused no riding button may reach the sim.
	main._set_paused(true)
	main._sim.gear.gear = 2
	main._sim.speed = 12.0
	main._unhandled_input(_button(Gamepad.RESET_BUTTON))
	check(main._sim.gear.gear == 2 and main._sim.speed == 12.0, "riding buttons do nothing while paused")

	print("RESULT: " + ("PASS" if _fails == 0 else "FAIL (%d)" % _fails))
	quit(1 if _fails > 0 else 0)


func _button(index: int) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = true
	return event


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		_fails += 1
