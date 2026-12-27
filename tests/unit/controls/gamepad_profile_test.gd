extends SceneTree

# New controller bindings: calibration profiles, stick shaping, the digital-clutch fallback, and the menu InputMap.
# Run: godot --headless --path . -s tests/unit/controls/gamepad_profile_test.gd (prints PASS or FAIL)

var _fails := 0


func _init() -> void:
	await process_frame
	Gamepad._reset_bindings()

	# The extra ride controls have sensible defaults and are named on the hint.
	check(Gamepad.BRAKE_BUTTON == JOY_BUTTON_A, "A is the brake")
	check(Gamepad.QUICKSHIFTER_BUTTON == JOY_BUTTON_X, "X toggles the quickshifter")
	check(Gamepad.LAUNCH_BUTTON == JOY_BUTTON_B, "B toggles launch control")
	check(Gamepad.RESET_BUTTON == JOY_BUTTON_RIGHT_STICK, "R3 resets the bike")
	check(Gamepad.DASH_BUTTON == JOY_BUTTON_LEFT_STICK, "L3 is the dash/slow-motion button")
	check(Gamepad.CLUTCH_BUTTON == -1, "by default the clutch is the analog trigger")
	check(Gamepad.mapping_hint().contains("X QUICKSHIFT"), "the hint names the quickshifter")
	check(Gamepad.mapping_hint().contains("R3 RESET"), "the hint names the reset button")
	check(Gamepad.mapping_hint().contains("L3 DASH"), "the hint names the dash button")

	# A no-pad read of every new button is false, so a keyboard session never fires a phantom action.
	check(not Gamepad.is_pressed(-1, Gamepad.RESET_BUTTON), "no pad: reset is not pressed")
	check(not Gamepad.is_pressed(-1, Gamepad.QUICKSHIFTER_BUTTON), "no pad: quickshifter is not pressed")

	# Stick shaping: deadzone, full-range mapping, inversion.
	check(Gamepad.shape_stick(0.0, 0.0) == 0.0, "a centred stick reads 0")
	check(Gamepad.shape_stick(0.1, 0.0) == 0.0, "inside the stick deadzone reads 0")
	check(is_equal_approx(Gamepad.shape_stick(1.0, 0.0), 1.0), "a stick at full deflection reads 1 at the edge")
	check(absf(Gamepad.shape_stick(0.5, 0.0) - 0.375) < 0.001, "outside the deadzone the rest of the travel is spread out")
	check(Gamepad.shape_stick(0.5, 0.0, true) < 0.0, "an inverted stick reads the opposite sign")
	check(absf(Gamepad.shape_stick(0.5, 0.5)) < 0.001, "a stick whose calibrated rest is off-centre reads 0 at rest")

	# A partial squeeze must not become the new full scale: with the running peak only accepted once it is near the
	# top of the travel, a deeper squeeze of a trigger does not jump from 0.06 to 1.0 (the GameSir's real failure).
	Gamepad._reset_bindings()
	Gamepad.reset_axis_tracking()
	Gamepad.note_axis(5, 0.0)
	Gamepad.note_axis(5, 0.119)
	check(Gamepad.normalize_axis(5, 0.238) < 0.3, "a slightly deeper squeeze does not normalise to full scale")
	check(absf(Gamepad.normalize_axis(5, 0.238) - 0.238) < 0.01, "before full travel, the raw 0..1 reading is kept")
	Gamepad.note_axis(5, 0.95)
	check(absf(Gamepad.normalize_axis(5, 0.475) - 0.5) < 0.01, "after a near-full pull, the learned peak maps to full scale")
	Gamepad.reset_axis_tracking()

	# Axis detection for the calibration wizard.
	var before: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var after: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.8, 0.0, 0.0, 0.0, 0.0]
	check(Gamepad.moved_axis(before, after) == 5, "the trigger that moved is found")
	check(Gamepad.moved_axis(before, after, 5) == -1, "an excluded axis is never chosen for the other trigger")
	check(Gamepad.moved_axis(before, before) == -1, "nothing moving finds no axis")

	# A calibrated profile: raw buttons and a bipolar (rest -1) clutch trigger.
	var profile := Gamepad._current_profile()
	profile["brake_button"] = 21
	profile["quickshifter_button"] = 22
	profile["throttle_axis"] = 5
	profile["throttle_rest"] = 0.0
	profile["throttle_peak"] = 1.0
	profile["clutch_axis"] = 4
	profile["clutch_rest"] = -1.0
	profile["clutch_peak"] = 1.0
	profile["left_x_axis"] = 0
	profile["left_x_rest"] = 0.02
	profile["left_x_inverted"] = true
	Gamepad._reset_bindings()
	Gamepad._apply_dict(profile)
	check(Gamepad.BRAKE_BUTTON == 21, "a calibrated raw button replaces the default brake index")
	check(Gamepad.QUICKSHIFTER_BUTTON == 22, "a calibrated raw button replaces the default quickshifter index")
	check(absf(Gamepad.normalize_axis(4, -1.0)) < 0.01, "a bipolar trigger at rest reads 0")
	check(absf(Gamepad.normalize_axis(4, 0.0) - 0.5) < 0.01, "a bipolar trigger half way reads half")
	check(absf(Gamepad.normalize_axis(4, 1.0) - 1.0) < 0.01, "a bipolar trigger fully pulled reads 1")
	check(absf(Gamepad.shape_trigger(Gamepad.normalize_axis(4, 0.5)) - Gamepad.shape_trigger(0.75)) < 0.001,
		"the trigger curve runs on the calibrated, normalised travel")
	check(absf(Gamepad.left_x_rest - 0.02) < 0.0001 and Gamepad.left_x_inverted, "calibrated stick rest/inversion are stored")

	# The GameSir G8+ fallback: both triggers report the same axis, so the clutch moves to B and launch control goes
	# to Engine setup. The profile must not leave launch control on the clutch button.
	var fallback := Gamepad._current_profile()
	fallback["throttle_axis"] = 5
	fallback["clutch_axis"] = -1
	fallback["clutch_button"] = JOY_BUTTON_B
	fallback["clutch_button_label"] = "B"
	fallback["launch_button"] = -1
	Gamepad._reset_bindings()
	Gamepad._apply_dict(fallback)
	check(Gamepad.CLUTCH_BUTTON == JOY_BUTTON_B, "a shared trigger axis falls back to the B clutch button")
	check(Gamepad.LAUNCH_BUTTON == -1, "launch control is disabled while B is the clutch")
	check(Gamepad.mapping_hint().contains("B CLUTCH"), "the hint names the digital clutch button")
	check(not Gamepad.mapping_hint().contains("B LAUNCH"), "the hint no longer claims B launches when B is the clutch")

	# A saved profile from an unmapped pad can have a D-pad direction sharing Start/L3/R3's code. Loading it must keep
	# the real buttons and drop the colliding D-pad directions (the GameSir G8+ profile did exactly this).
	var collision := Gamepad._current_profile()
	collision["pause_button"] = 11
	collision["dash_button"] = 13
	collision["reset_button"] = 14
	collision["dpad_up_button"] = 11
	collision["dpad_left_button"] = 13
	collision["dpad_right_button"] = 14
	collision["dpad_down_button"] = 12
	Gamepad._reset_bindings()
	Gamepad._apply_dict(collision)
	check(Gamepad.PAUSE_BUTTON == 11 and Gamepad.DPAD_UP_BUTTON == -1, "Start keeps code 11; D-pad up is disabled")
	check(Gamepad.DASH_BUTTON == 13 and Gamepad.DPAD_LEFT_BUTTON == -1, "L3 keeps code 13; D-pad left is disabled")
	check(Gamepad.RESET_BUTTON == 14 and Gamepad.DPAD_RIGHT_BUTTON == -1, "R3 keeps code 14; D-pad right is disabled")
	check(Gamepad.DPAD_DOWN_BUTTON == 12, "unshared D-pad down survives")

	# A button-only right trigger makes the throttle digital, so main's ramp is used, not an analog position.
	var button_throttle := Gamepad._current_profile()
	button_throttle["throttle_button"] = 9
	button_throttle["throttle_button_label"] = "RT"
	button_throttle["throttle_axis"] = -1
	Gamepad._reset_bindings()
	Gamepad._apply_dict(button_throttle)
	check(Gamepad.THROTTLE_BUTTON == 9 and Gamepad.throttle_is_digital(), "a button-only RT is a digital throttle")
	check(Gamepad.mapping_hint().contains("RT THROTTLE"), "the hint still calls the button-only right trigger RT throttle")

	# Menu InputMap: the calibrated accept button reaches ui_accept and the keyboard still works.
	Gamepad._reset_bindings()
	Gamepad.UI_ACCEPT_BUTTON = JOY_BUTTON_Y
	Gamepad.refresh_ui_mapping()
	var pad_accept := false
	var key_accept := false
	for event in InputMap.action_get_events("ui_accept"):
		if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_Y:
			pad_accept = true
		elif event is InputEventKey:
			key_accept = true
	check(pad_accept, "the calibrated accept button is in ui_accept")
	check(key_accept, "keyboard accept survives the pad remap")
	Gamepad._reset_bindings()
	Gamepad.refresh_ui_mapping()

	print("RESULT: " + ("PASS" if _fails == 0 else "FAIL (%d)" % _fails))
	quit(1 if _fails > 0 else 0)


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		_fails += 1
