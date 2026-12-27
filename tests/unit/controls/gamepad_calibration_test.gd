extends SceneTree

# Controller calibration: the pure profile builder behind scripts/ui/gamepad_calibration.gd, plus a headless smoke
# test of the overlay itself (open / group / layer / no duplicates / no-pad state / close).
# Run: godot --headless --path . -s tests/unit/controls/gamepad_calibration_test.gd (prints PASS or FAIL)

const Calibration := preload("res://scripts/ui/gamepad_calibration.gd")
const GROUP := "gamepad_calibration"

# Raw button indices the fake controller reports. Deliberately not the SDL defaults, so every mapping check proves
# the recorded index was used rather than a default that happened to match.
const BTN := {
	"a": 21, "b": 22, "x": 23, "y": 24, "lb": 25, "rb": 26,
	"back": 27, "start": 28, "l3": 29, "r3": 30,
	"dpad_up": 31, "dpad_down": 32, "dpad_left": 33, "dpad_right": 34,
}

var _fails := 0


func _init() -> void:
	await process_frame
	Gamepad._reset_bindings() # a clean default profile, whatever else ran before
	_test_normal_mapping()
	_test_separate_trigger_axes()
	_test_trigger_collision_fallback()
	_test_button_only_clutch()
	_test_button_only_throttle()
	_test_dpad_collision_yields_to_real_button()
	_test_stick_inversion()
	_test_tie_preference()
	_test_missing_bits_keep_defaults()
	await _test_overlay_open_headless()
	print("RESULT: " + ("PASS" if _fails == 0 else "FAIL (%d)" % _fails))
	quit(1 if _fails > 0 else 0)


func _recorded() -> Dictionary:
	return {
		"name": "Test Pad",
		"buttons": BTN.duplicate(),
		"right_trigger": {"axis": 5, "rest": 0.0, "peak": 1.0, "moved": [5]},
		"left_trigger": {"axis": 4, "rest": 0.0, "peak": 1.0, "moved": [4]},
		"left_stick": {
			"x": {"axis": 0, "rest": 0.0, "inverted": false},
			"y": {"axis": 1, "rest": 0.0, "inverted": false},
		},
		"right_stick": {
			"x": {"axis": 2, "rest": 0.0, "inverted": false},
			"y": {"axis": 3, "rest": 0.0, "inverted": false},
		},
	}


func _test_normal_mapping() -> void:
	var rec := _recorded()
	var untouched := rec.duplicate(true)
	var p := Calibration.build_profile(rec)
	var defaults := Gamepad._current_profile()
	check(_same_keys(p, defaults), "the profile carries every key Gamepad._current_profile() uses, and no others")
	check(str(p["name"]) == "Test Pad", "the controller name is kept")
	check(rec == untouched, "build_profile leaves the recording untouched")

	# The requested layout: A brake/accept, B launch/cancel, X quickshifter, Y starter, LB downshift, RB upshift,
	# Back kill, Start pause, L3 dash, R3 reset, D-pad directions.
	var expected := {
		"brake_button": "a", "ui_accept_button": "a",
		"launch_button": "b", "ui_cancel_button": "b",
		"quickshifter_button": "x", "starter_button": "y",
		"downshift_button": "lb", "upshift_button": "rb",
		"kill_button": "back", "pause_button": "start",
		"dash_button": "l3", "reset_button": "r3",
		"dpad_up_button": "dpad_up", "dpad_down_button": "dpad_down",
		"dpad_left_button": "dpad_left", "dpad_right_button": "dpad_right",
	}
	for profile_key in expected:
		check(int(p[profile_key]) == int(BTN[expected[profile_key]]),
			"%s follows the recorded %s button (%d)" % [profile_key, expected[profile_key], int(BTN[expected[profile_key]])])

	check(int(p["throttle_axis"]) == 5, "the right trigger is the throttle axis")
	check(absf(float(p["throttle_rest"])) < 0.0001 and absf(float(p["throttle_peak"]) - 1.0) < 0.0001,
		"the throttle keeps its recorded rest and peak")
	check(int(p["clutch_axis"]) == 4, "a separate left trigger axis is the analog clutch")
	check(absf(float(p["clutch_rest"])) < 0.0001 and absf(float(p["clutch_peak"]) - 1.0) < 0.0001,
		"the clutch keeps its recorded rest and peak")
	check(int(p["clutch_button"]) == -1 and str(p["clutch_button_label"]) == "",
		"separate trigger axes use no digital clutch button")
	check(int(p["launch_button"]) == int(BTN["b"]), "separate triggers leave B on launch control")
	var summary := Calibration.summary_text(p)
	check(summary.contains("Throttle: right trigger, axis 5") and summary.contains("Clutch: LT analog, axis 4"),
		"the saved summary names the calibrated throttle and clutch axes")
	check(summary.contains("B launch / cancel") and not summary.contains("launch control disabled"),
		"the saved summary keeps B on launch when the triggers are separate")

	check(int(p["left_x_axis"]) == 0 and int(p["left_y_axis"]) == 1, "the left stick keeps its recorded axes")
	check(int(p["right_x_axis"]) == 2 and int(p["right_y_axis"]) == 3, "the right stick keeps its recorded axes")
	check(not bool(p["left_x_inverted"]) and not bool(p["left_y_inverted"])
		and not bool(p["right_x_inverted"]) and not bool(p["right_y_inverted"]),
		"a normal pad records no inverted stick")
	check(absf(float(p["left_x_rest"])) < 0.0001 and absf(float(p["right_y_rest"])) < 0.0001,
		"a centred stick keeps its recorded rest")


func _test_separate_trigger_axes() -> void:
	# Non-default trigger axes with bipolar (rest -1) travel, as DirectInput/HID pads report them.
	var rec := _recorded()
	rec["right_trigger"] = {"axis": 6, "rest": -1.0, "peak": 1.0, "moved": [6]}
	rec["left_trigger"] = {"axis": 7, "rest": -1.0, "peak": 1.0, "moved": [7]}
	var p := Calibration.build_profile(rec)
	check(int(p["throttle_axis"]) == 6 and int(p["clutch_axis"]) == 7,
		"two separate trigger axes are both kept (throttle 6, clutch 7)")
	check(absf(float(p["throttle_rest"]) + 1.0) < 0.0001 and absf(float(p["throttle_peak"]) - 1.0) < 0.0001,
		"a bipolar throttle keeps rest -1 and peak 1")
	check(absf(float(p["clutch_rest"]) + 1.0) < 0.0001 and absf(float(p["clutch_peak"]) - 1.0) < 0.0001,
		"a bipolar clutch keeps rest -1 and peak 1")
	check(int(p["clutch_button"]) == -1 and str(p["clutch_button_label"]) == "",
		"separate trigger axes stay analog")
	check(int(p["launch_button"]) == int(BTN["b"]) and int(p["ui_cancel_button"]) == int(BTN["b"]),
		"B stays launch and menu cancel when the clutch is analog")


func _test_trigger_collision_fallback() -> void:
	# The GameSir G8+ case: both triggers report one axis. Analog clutch is impossible, so the recorded B becomes the
	# digital clutch and launch control is disabled.
	var rec := _recorded()
	rec["left_trigger"] = {"axis": 5, "rest": 0.0, "peak": 1.0, "moved": [5]}
	var p := Calibration.build_profile(rec)
	check(int(p["clutch_button"]) == int(BTN["b"]), "a shared trigger axis falls back to the recorded B as the clutch")
	check(str(p["clutch_button_label"]) == "B", "the fallback clutch is labelled B")
	check(int(p["launch_button"]) == -1, "launch control is disabled on the trigger fallback")
	check(int(p["clutch_axis"]) == -1, "the analog clutch axis is turned off on the fallback")
	check(int(p["ui_cancel_button"]) == int(BTN["b"]), "B still cancels menus when it is the clutch")
	check(int(p["throttle_axis"]) == 5, "the throttle keeps the shared axis")
	check(int(p["brake_button"]) == int(BTN["a"]) and int(p["ui_accept_button"]) == int(BTN["a"]),
		"A stays brake and menu accept on the fallback")
	var fallback_summary := Calibration.summary_text(p)
	check(fallback_summary.contains("B button (digital), launch control disabled") and fallback_summary.contains("B clutch / cancel"),
		"the saved summary explains the digital clutch fallback")

	# A moved-axis set overlap also counts when the two triggers picked different primary axes.
	rec = _recorded()
	rec["right_trigger"] = {"axis": 5, "rest": 0.0, "peak": 1.0, "moved": [4, 5]}
	rec["left_trigger"] = {"axis": 4, "rest": 0.0, "peak": 1.0, "moved": [4, 5]}
	p = Calibration.build_profile(rec)
	check(int(p["clutch_button"]) == int(BTN["b"]) and int(p["launch_button"]) == -1,
		"an overlap in the moved-axis sets triggers the fallback even with different primary axes")

	# One axis in common is enough, even when the rest of the sets differ.
	rec = _recorded()
	rec["right_trigger"] = {"axis": 5, "rest": 0.0, "peak": 1.0, "moved": [4, 5]}
	rec["left_trigger"] = {"axis": 4, "rest": 0.0, "peak": 1.0, "moved": [4, 6]}
	p = Calibration.build_profile(rec)
	check(int(p["clutch_button"]) == int(BTN["b"]), "a single shared moved axis is enough for the fallback")


func _test_button_only_clutch() -> void:
	# A left trigger that only reports as a button (no axis moved): that button is the digital clutch, while B keeps
	# launch and menu cancel.
	var rec := _recorded()
	rec["left_trigger"] = {"axis": -1, "rest": 0.0, "peak": 1.0, "moved": [], "button": 35}
	var p := Calibration.build_profile(rec)
	check(int(p["clutch_button"]) == 35 and int(p["clutch_axis"]) == -1,
		"a button-only left trigger becomes the clutch button with no analog axis")
	check(str(p["clutch_button_label"]) == "LT", "the button-only clutch is labelled LT")
	check(int(p["launch_button"]) == int(BTN["b"]), "a button-only clutch leaves B on launch control")
	check(int(p["ui_cancel_button"]) == int(BTN["b"]), "a button-only clutch leaves B on menu cancel")
	check(int(p["throttle_axis"]) == 5, "the throttle is unaffected by a button-only clutch")
	var summary := Calibration.summary_text(p)
	check(summary.contains("LT button (digital)") and summary.contains("B launch / cancel") and not summary.contains("launch control disabled"),
		"the saved summary keeps B on launch for a button-only left trigger")


func _test_button_only_throttle() -> void:
	# A right trigger that only reports as a button (no axis moved) becomes a digital throttle, while the left trigger
	# keeps its own analog axis. This is the GameSir G8+ Bluetooth report that made calibration sit on "Squeeze RT".
	var rec := _recorded()
	rec["right_trigger"] = {"axis": -1, "rest": 0.0, "peak": 1.0, "moved": [], "button": 35}
	rec["left_trigger"] = {"axis": 4, "rest": 0.0, "peak": 1.0, "moved": [4, 5]}
	var p := Calibration.build_profile(rec)
	check(int(p["throttle_button"]) == 35 and int(p["throttle_axis"]) == -1,
		"a button-only right trigger becomes the throttle button with no analog axis")
	check(str(p["throttle_button_label"]) == "RT", "the button-only throttle is labelled RT")
	check(int(p["clutch_axis"]) == 4 and int(p["clutch_button"]) == -1,
		"a button throttle leaves the left trigger analog")
	check(int(p["launch_button"]) == int(BTN["b"]) and int(p["ui_cancel_button"]) == int(BTN["b"]),
		"a button throttle leaves B on launch and menu cancel")
	var summary := Calibration.summary_text(p)
	check(summary.contains("Throttle: right trigger button (digital)") and summary.contains("Clutch: LT analog, axis 4"),
		"the saved summary explains the digital throttle and analog clutch")


func _test_dpad_collision_yields_to_real_button() -> void:
	# Godot's synthetic D-pad button codes (11..14) can collide with raw Start/L3/R3 codes on an unmapped pad. The real
	# button keeps the code; the colliding D-pad direction is disabled so Start does not also move the camera.
	var rec := _recorded()
	rec["buttons"] = BTN.duplicate()
	rec["buttons"]["dpad_up"] = BTN["start"]
	rec["buttons"]["dpad_left"] = BTN["l3"]
	rec["buttons"]["dpad_right"] = BTN["r3"]
	var p := Calibration.build_profile(rec)
	check(int(p["dpad_up_button"]) == -1 and int(p["pause_button"]) == int(BTN["start"]),
		"a D-pad up code shared with Start is disabled; Start keeps it")
	check(int(p["dpad_left_button"]) == -1 and int(p["dash_button"]) == int(BTN["l3"]),
		"a D-pad left code shared with L3 is disabled; L3 keeps it")
	check(int(p["dpad_right_button"]) == -1 and int(p["reset_button"]) == int(BTN["r3"]),
		"a D-pad right code shared with R3 is disabled; R3 keeps it")
	check(int(p["dpad_down_button"]) == int(BTN["dpad_down"]), "an unshared D-pad direction is kept")


func _test_stick_inversion() -> void:
	# Every direction's axis/rest/inverted flag is stored independently, including a reversed axis.
	var rec := _recorded()
	rec["left_stick"] = {
		"x": {"axis": 0, "rest": 0.05, "inverted": true},
		"y": {"axis": 1, "rest": -0.02, "inverted": false},
	}
	rec["right_stick"] = {
		"x": {"axis": 2, "rest": 0.03, "inverted": false},
		"y": {"axis": 3, "rest": -0.04, "inverted": true},
	}
	var p := Calibration.build_profile(rec)
	check(bool(p["left_x_inverted"]) and not bool(p["left_y_inverted"]), "left stick inversion is stored per axis")
	check(not bool(p["right_x_inverted"]) and bool(p["right_y_inverted"]), "right stick inversion is stored per axis")
	check(absf(float(p["left_x_rest"]) - 0.05) < 0.0001 and absf(float(p["left_y_rest"]) + 0.02) < 0.0001,
		"the left stick rests are stored")
	check(absf(float(p["right_x_rest"]) - 0.03) < 0.0001 and absf(float(p["right_y_rest"]) + 0.04) < 0.0001,
		"the right stick rests are stored")

	# The flags must actually turn the raw reading into the direction the player pushed. "Up" is negative in Godot,
	# "right" is positive; an inverted axis is one whose raw reading has the opposite sign.
	check(Gamepad.shape_stick(-1.0, float(p["left_x_rest"]), bool(p["left_x_inverted"])) > 0.9,
		"an inverted left-x axis pushed to raw -1 reads right (+1) after shaping")
	check(Gamepad.shape_stick(1.0, float(p["right_x_rest"]), bool(p["right_x_inverted"])) > 0.9,
		"a normal right-x axis pushed to raw +1 reads right (+1) after shaping")
	check(Gamepad.shape_stick(-1.0, float(p["left_y_rest"]), bool(p["left_y_inverted"])) < -0.9,
		"a normal up axis pushed to raw -1 reads up (-1) after shaping")
	check(Gamepad.shape_stick(1.0, float(p["right_y_rest"]), bool(p["right_y_inverted"])) < -0.9,
		"an inverted right-y axis pushed to raw +1 reads up (-1) after shaping")


func _test_tie_preference() -> void:
	var rest := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	# Axes 4 and 5 moved the same amount: the right trigger's axis 5 wins the tie.
	var tie := [0.0, 0.0, 0.0, 0.0, 0.7, 0.7, 0.0, 0.0, 0.0, 0.0]
	check(Calibration.pick_moved_axis(rest, tie, 5, 0.35) == 5, "a tie between axes 4 and 5 prefers axis 5")
	# A clearly larger move on another axis is not a tie.
	var bigger := [0.0, 0.0, 0.0, 0.0, 0.6, 0.7, 0.9, 0.0, 0.0, 0.0]
	check(Calibration.pick_moved_axis(rest, bigger, 5, 0.35) == 6, "a clearly larger axis beats the tie preference")
	# Nothing past the threshold: no axis.
	var small := [0.0, 0.0, 0.0, 0.0, 0.2, 0.2, 0.0, 0.0, 0.0, 0.0]
	check(Calibration.pick_moved_axis(rest, small, 5, 0.35) == -1, "movement below the threshold picks no axis")
	# Stick directions use their own default axis as the tie preference.
	var diagonal := [0.8, 0.8, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	check(Calibration.pick_moved_axis(rest, diagonal, 0, 0.5) == 0, "a diagonal left-stick push prefers its x axis")
	check(Calibration.pick_moved_axis(rest, diagonal, 1, 0.5) == 1, "a diagonal left-stick push up prefers its y axis")


func _test_missing_bits_keep_defaults() -> void:
	var defaults := Gamepad._current_profile()
	var p := Calibration.build_profile({})
	check(_same_keys(p, defaults), "an empty recording still returns the full profile")
	check(str(p["name"]) == "", "a missing name is empty")
	check(int(p["launch_button"]) == JOY_BUTTON_B and int(p["clutch_button"]) == -1,
		"missing buttons fall back to the defaults")
	check(int(p["throttle_axis"]) == JOY_AXIS_TRIGGER_RIGHT and int(p["clutch_axis"]) == JOY_AXIS_TRIGGER_LEFT,
		"missing triggers fall back to the default axes")

	# A partial recording: B was captured, A was skipped. B maps, A keeps its default.
	var partial := {"buttons": {"b": 42}}
	p = Calibration.build_profile(partial)
	check(int(p["launch_button"]) == 42 and int(p["ui_cancel_button"]) == 42,
		"a recorded B maps to launch and menu cancel")
	check(int(p["brake_button"]) == JOY_BUTTON_A and int(p["ui_accept_button"]) == JOY_BUTTON_A,
		"an unrecorded A keeps the default brake and accept")

	# Skipping the left trigger entirely keeps the default analog clutch while B still follows the recording.
	var no_left := _recorded()
	no_left.erase("left_trigger")
	p = Calibration.build_profile(no_left)
	check(int(p["clutch_axis"]) == JOY_AXIS_TRIGGER_LEFT and int(p["clutch_button"]) == -1,
		"a skipped left trigger keeps the default analog clutch")
	check(int(p["launch_button"]) == int(BTN["b"]) and int(p["ui_cancel_button"]) == int(BTN["b"]),
		"a skipped left trigger does not disturb B")


func _test_overlay_open_headless() -> void:
	Calibration.open(self)
	var nodes := get_nodes_in_group(GROUP)
	check(nodes.size() == 1, "open() adds exactly one overlay to the gamepad_calibration group")
	var overlay: CanvasLayer = null
	if nodes.size() > 0:
		overlay = nodes[0] as CanvasLayer
	check(overlay != null and overlay.layer == 200, "the overlay sits on layer 200")
	check(overlay != null and overlay.process_mode == Node.PROCESS_MODE_ALWAYS,
		"the overlay keeps processing while the world is paused")

	# Headless has no controller: the overlay must say so and offer Retry + Cancel, not Start.
	if overlay != null:
		check(overlay._phase == Calibration.Phase.NO_PAD, "with no pad the overlay opens in the no-controller state")
		check(str(overlay._prompt_label.text) == "No controller connected", "the no-pad prompt says no controller is connected")
		check(overlay._retry_button.visible and overlay._cancel_button.visible and not overlay._start_button.visible,
			"the no-pad state offers Retry and Cancel and hides Start")
		check(overlay._retry_button.text == "Retry" and overlay._cancel_button.text == "Cancel",
			"the Retry and Cancel buttons are labelled for a mouse")
		check(overlay._retry_button.focus_mode == Control.FOCUS_NONE and overlay._cancel_button.focus_mode == Control.FOCUS_NONE,
			"the overlay buttons never hold focus a pad press could activate")
		check(overlay._skip_button.text == "Skip" and overlay._done_button.text == "Done" and overlay._start_button.text == "Start",
			"Start, Skip and Done are present for the wizard and summary")

	Calibration.open(self)
	check(get_nodes_in_group(GROUP).size() == 1, "open() does not stack a second overlay")

	if overlay != null:
		overlay._close()
		await process_frame
		await process_frame
	check(get_nodes_in_group(GROUP).is_empty(), "closing the overlay frees it")


func _same_keys(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for key in b:
		if not a.has(key):
			return false
	return true


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		_fails += 1
