extends CanvasLayer

# One-time controller calibration wizard.
#
# Opened from the menus with:
#     preload("res://scripts/ui/gamepad_calibration.gd").open(get_tree())
#
# The wizard walks the player through every button, both triggers and all four stick directions, then builds a
# Gamepad profile and persists it with Gamepad.apply_calibration(). Until a pad is calibrated, a controller whose
# raw button/axis indices differ from SDL's leaves functions dead with no error; this wizard records what the pad
# actually sends.
#
# The overlay is modal for the pad: every joypad event is consumed in _input, so no button focused underneath (a
# menu's Resume, for instance) can be activated by the same press. Mouse and keyboard are NOT consumed there, so
# Start/Skip/Retry/Cancel/Done stay clickable; Escape aborts. Raw joypad events and axes are read straight from the
# active pad instead of through the InputMap, because menu navigation depends on the mapping being recorded.

const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")

const GROUP := "gamepad_calibration"
const LAYER := 200

# --- recording constants ---
const AXIS_COUNT := 10 # axes 0..9, the range gamepad.gd describes
const TRIGGER_PRESS := 0.35 # a trigger is squeezed once any watched axis moves more than this
const TRIGGER_MOVED := 0.25 # an axis "moved meaningfully" past this (and so joins the moved-axis set)
const TRIGGER_RELEASE := 0.2 # back within this of baseline before the trigger is released
const STICK_PRESS := 0.5 # a stick push has to reach half deflection
const STICK_RELEASE := 0.2 # back within this of baseline before the stick is released
const TIE_PREFERENCE := 5 # axis 5 wins a tie, so an ambiguous/combined trigger records as the right trigger

# The 14 buttons, in the order the wizard asks for them: [key in the recorded "buttons" dict, prompt label].
const BUTTON_STEPS := [
	["a", "A (south)"],
	["b", "B (east)"],
	["x", "X (west)"],
	["y", "Y (north)"],
	["lb", "LB"],
	["rb", "RB"],
	["back", "Back / View"],
	["start", "Start / Menu"],
	["l3", "L3 (left stick click)"],
	["r3", "R3 (right stick click)"],
	["dpad_up", "D-pad Up"],
	["dpad_down", "D-pad Down"],
	["dpad_left", "D-pad Left"],
	["dpad_right", "D-pad Right"],
]

# The four stick pushes. "expected" is the raw sign a correct axis should move in (right = +1, up = -1); a push
# that moves the other way sets inverted. "prefer" is the default axis for that direction, used to break a tie.
const STICK_STEPS := [
	{"kind": "stick", "key": "left_stick", "part": "x", "prefer": 0, "expected": 1.0, "label": "left stick", "prompt": "Push the left stick all the way right"},
	{"kind": "stick", "key": "left_stick", "part": "y", "prefer": 1, "expected": -1.0, "label": "left stick", "prompt": "Push the left stick all the way up"},
	{"kind": "stick", "key": "right_stick", "part": "x", "prefer": 2, "expected": 1.0, "label": "right stick", "prompt": "Push the right stick all the way right"},
	{"kind": "stick", "key": "right_stick", "part": "y", "prefer": 3, "expected": -1.0, "label": "right stick", "prompt": "Push the right stick all the way up"},
]

enum Phase { READY, NO_PAD, PRESS, RELEASE, SUMMARY }

var _pad := -1
var _steps: Array = []
var _step_index := 0
var _phase: int = Phase.READY
var _recorded: Dictionary = {}
var _baseline: Array = [] # axis value when the current step started (the control at rest)
var _peak: Array = [] # value at the farthest excursion from _baseline, per axis (rest until pushed)
var _hold_button := -1 # button recorded by a button step, waiting for its release
var _lt_button_candidate := -1 # left trigger pressed as a button: used only if it reports no axis
var _rt_button_candidate := -1 # right trigger pressed as a button: used only if it reports no axis
var _summary := ""

var _panel: PanelContainer
var _title_label: Label
var _prompt_label: Label
var _hint_label: Label
var _progress_label: Label
var _live_label: Label
var _summary_label: Label
var _start_button: Button
var _skip_button: Button
var _retry_button: Button
var _cancel_button: Button
var _done_button: Button


# Adds the wizard to the root of `tree` on layer 200. Does nothing when one is already open.
static func open(tree: SceneTree) -> void:
	if tree == null or tree.root == null:
		return
	for node in tree.get_nodes_in_group(GROUP):
		if node != null and not node.is_queued_for_deletion():
			return
	var overlay := new()
	overlay.name = "GamepadCalibration"
	overlay.layer = LAYER
	overlay.add_to_group(GROUP)
	tree.root.add_child(overlay)


# --- profile construction (pure, no I/O) -------------------------------------------------------------------------

# Builds the Gamepad profile dictionary from what the wizard recorded. Every key in Gamepad._current_profile() is
# present; anything the recording does not cover keeps the current default (or the class default on a fresh boot).
#
# `recorded` shape (all parts optional, so a skipped step just falls back):
# {
#   "name": String,                       # controller name, copied into the profile
#   "buttons": {                          # raw joypad button_index per step
#     "a": int, "b": int, "x": int, "y": int, "lb": int, "rb": int,
#     "back": int, "start": int, "l3": int, "r3": int,
#     "dpad_up": int, "dpad_down": int, "dpad_left": int, "dpad_right": int,
#   },
#   "right_trigger": {                    # analog throttle
#     "axis": int, "rest": float, "peak": float, "moved": [int, ...],
#   },
#   "left_trigger": {                     # analog clutch, digital clutch button, or absent
#     "axis": int, "rest": float, "peak": float, "moved": [int, ...],
#     "button": int,                      # >= 0 when the trigger only reported as a button
#   },
#   "left_stick":  {"x": {"axis": int, "rest": float, "inverted": bool},
#                   "y": {"axis": int, "rest": float, "inverted": bool}},
#   "right_stick": {"x": {"axis": int, "rest": float, "inverted": bool},
#                   "y": {"axis": int, "rest": float, "inverted": bool}},
# }
#
# Trigger decisions:
#   - left trigger recorded as a button -> that button is the digital clutch (label "LT"); B stays launch/cancel.
#   - left trigger's moved-axis set overlaps the right trigger's -> the pad reports both triggers on one axis or
#     cross-talks between them, so the clutch moves to the recorded B (label "B"), launch_button becomes -1 and
#     clutch_axis becomes -1. B still cancels menus.
#   - otherwise the left trigger is the analog clutch on its recorded axis.
static func build_profile(recorded: Dictionary) -> Dictionary:
	var profile: Dictionary = Gamepad._current_profile()
	profile["name"] = str(recorded.get("name", ""))

	var buttons: Dictionary = recorded.get("buttons", {})
	var b_index := _recorded_button(buttons, "b", int(profile["launch_button"]))
	var a_index := _recorded_button(buttons, "a", int(profile["brake_button"]))
	profile["brake_button"] = a_index
	profile["ui_accept_button"] = a_index
	profile["quickshifter_button"] = _recorded_button(buttons, "x", int(profile["quickshifter_button"]))
	profile["starter_button"] = _recorded_button(buttons, "y", int(profile["starter_button"]))
	profile["downshift_button"] = _recorded_button(buttons, "lb", int(profile["downshift_button"]))
	profile["upshift_button"] = _recorded_button(buttons, "rb", int(profile["upshift_button"]))
	profile["kill_button"] = _recorded_button(buttons, "back", int(profile["kill_button"]))
	profile["pause_button"] = _recorded_button(buttons, "start", int(profile["pause_button"]))
	profile["dash_button"] = _recorded_button(buttons, "l3", int(profile["dash_button"]))
	profile["reset_button"] = _recorded_button(buttons, "r3", int(profile["reset_button"]))
	profile["dpad_up_button"] = _recorded_button(buttons, "dpad_up", int(profile["dpad_up_button"]))
	profile["dpad_down_button"] = _recorded_button(buttons, "dpad_down", int(profile["dpad_down_button"]))
	profile["dpad_left_button"] = _recorded_button(buttons, "dpad_left", int(profile["dpad_left_button"]))
	profile["dpad_right_button"] = _recorded_button(buttons, "dpad_right", int(profile["dpad_right_button"]))

	# Triggers: right is the throttle (axis, or a button-only fallback); left is the analog clutch unless a button or
	# the collision fallback takes over.
	var rt: Dictionary = recorded.get("right_trigger", {})
	var rt_button := int(rt.get("button", -1))
	var rt_axis := -1
	var rt_moved: Array = []
	if rt_button >= 0:
		# The right trigger only reported as a button: ramped on hold like the keyboard's W.
		profile["throttle_button"] = rt_button
		profile["throttle_button_label"] = "RT"
		profile["throttle_axis"] = -1
		profile["throttle_rest"] = 0.0
		profile["throttle_peak"] = 1.0
	elif rt.has("axis") or rt.has("rest") or rt.has("peak"):
		profile["throttle_button"] = -1
		profile["throttle_button_label"] = ""
		rt_axis = int(rt.get("axis", int(profile["throttle_axis"])))
		if rt_axis < 0:
			rt_axis = int(profile["throttle_axis"])
		profile["throttle_axis"] = rt_axis
		if rt.has("rest"):
			profile["throttle_rest"] = float(rt["rest"])
		if rt.has("peak"):
			profile["throttle_peak"] = float(rt["peak"])
		rt_moved = _moved_set(rt, rt_axis)
	else:
		# Skipped: keep the current throttle mapping.
		rt_axis = int(profile["throttle_axis"])

	var lt: Dictionary = recorded.get("left_trigger", {})
	var lt_button := int(lt.get("button", -1))
	var lt_axis := int(lt.get("axis", -1))
	var lt_moved := _moved_set(lt, lt_axis)

	if lt_button >= 0:
		# The left trigger only reported as a button: a hold-button clutch, like the keyboard's Shift. B keeps
		# its launch and menu-cancel job.
		profile["clutch_button"] = lt_button
		profile["clutch_button_label"] = "LT"
		profile["clutch_axis"] = -1
		profile["clutch_rest"] = 0.0
		profile["clutch_peak"] = 1.0
		profile["launch_button"] = b_index
		profile["ui_cancel_button"] = b_index
	elif not lt_moved.is_empty() and _sets_overlap(lt_moved, rt_moved):
		# Both triggers report the same axis (or one squeezes the other's axis): analog clutch is impossible, so B
		# becomes the clutch and launch control moves to Engine setup.
		profile["clutch_button"] = b_index
		profile["clutch_button_label"] = "B"
		profile["clutch_axis"] = -1
		profile["clutch_rest"] = 0.0
		profile["clutch_peak"] = 1.0
		profile["launch_button"] = -1
		profile["ui_cancel_button"] = b_index
	elif lt.has("axis") or lt.has("rest") or lt.has("peak"):
		# A separate axis: the analog clutch.
		if lt_axis < 0:
			lt_axis = int(profile["clutch_axis"])
		profile["clutch_axis"] = lt_axis
		if lt.has("rest"):
			profile["clutch_rest"] = float(lt["rest"])
		if lt.has("peak"):
			profile["clutch_peak"] = float(lt["peak"])
		profile["clutch_button"] = -1
		profile["clutch_button_label"] = ""
		profile["launch_button"] = b_index
		profile["ui_cancel_button"] = b_index
	else:
		# Left trigger skipped: keep the default/current analog clutch, B still launches and cancels.
		profile["launch_button"] = b_index
		profile["ui_cancel_button"] = b_index

	# Sticks: each direction records the axis it moved, the rest value and whether the raw sign is inverted.
	for stick_key in ["left_stick", "right_stick"]:
		var prefix := "left" if stick_key == "left_stick" else "right"
		var stick: Dictionary = recorded.get(stick_key, {})
		for part in ["x", "y"]:
			var entry: Variant = stick.get(part, null)
			if not (entry is Dictionary):
				continue
			var data: Dictionary = entry
			var profile_key := "%s_%s" % [prefix, part]
			if data.has("axis"):
				profile[profile_key + "_axis"] = int(data["axis"])
			if data.has("rest"):
				profile[profile_key + "_rest"] = float(data["rest"])
			if data.has("inverted"):
				profile[profile_key + "_inverted"] = bool(data["inverted"])

	Gamepad.sanitize_profile(profile) # a D-pad direction that collides with a real button yields to the real button
	return profile


# Gamepad.moved_axis() with a tie preference: when two axes moved the same amount (within rounding), `prefer`
# wins. Axis 5 is preferred for triggers so an ambiguous squeeze still records as the right trigger.
static func pick_moved_axis(before: Array, after: Array, prefer := TIE_PREFERENCE, min_delta := TRIGGER_PRESS) -> int:
	var best := Gamepad.moved_axis(before, after, -1, min_delta)
	if best < 0:
		return -1
	if best != prefer and prefer >= 0 and prefer < mini(before.size(), after.size()):
		var best_delta := absf(float(after[best]) - float(before[best]))
		var prefer_delta := absf(float(after[prefer]) - float(before[prefer]))
		if prefer_delta > min_delta and absf(prefer_delta - best_delta) <= 0.0001:
			return prefer
	return best


static func _recorded_button(buttons: Dictionary, key: String, fallback: int) -> int:
	if buttons.has(key):
		var value := int(buttons[key])
		if value >= 0:
			return value
	return fallback


# The axes a trigger moved: the explicit "moved" set plus its primary axis, which always moved.
static func _moved_set(trigger: Dictionary, axis: int) -> Array:
	var out: Array = []
	var moved: Variant = trigger.get("moved", [])
	if moved is Array:
		for entry in moved:
			var a := int(entry)
			if a >= 0 and not out.has(a):
				out.append(a)
	if axis >= 0 and not out.has(axis):
		out.append(axis)
	return out


static func _sets_overlap(a: Array, b: Array) -> bool:
	for value in a:
		if b.has(value):
			return true
	return false


# One-line-per-section summary shown after a successful save.
static func summary_text(profile: Dictionary) -> String:
	var launch_off := int(profile.get("launch_button", -1)) < 0
	var clutch := "LT analog, axis %d (%.2f to %.2f)" % [
		int(profile.get("clutch_axis", -1)), float(profile.get("clutch_rest", 0.0)), float(profile.get("clutch_peak", 1.0))]
	if int(profile.get("clutch_button", -1)) >= 0:
		var label := str(profile.get("clutch_button_label", ""))
		if label == "":
			label = "button"
		clutch = "%s button (digital)" % label
		if launch_off:
			clutch += ", launch control disabled"
	var throttle := "right trigger, axis %d (%.2f to %.2f)" % [
		int(profile.get("throttle_axis", -1)), float(profile.get("throttle_rest", 0.0)), float(profile.get("throttle_peak", 1.0))]
	if int(profile.get("throttle_button", -1)) >= 0:
		throttle = "right trigger button (digital)"
	var b_role := "B clutch / cancel" if launch_off else "B launch / cancel"
	var lines := PackedStringArray()
	lines.append("Throttle: " + throttle)
	lines.append("Clutch: " + clutch)
	lines.append("A brake / accept, %s, X quickshifter, Y starter" % b_role)
	lines.append("LB downshift, RB upshift, Back kill, Start pause")
	lines.append("L3 dash / slow-mo, R3 reset, D-pad aids / camera")
	lines.append("Sticks: left axes %d/%d, right axes %d/%d" % [
		int(profile.get("left_x_axis", -1)), int(profile.get("left_y_axis", -1)),
		int(profile.get("right_x_axis", -1)), int(profile.get("right_y_axis", -1))])
	if int(profile.get("throttle_button", -1)) >= 0 or str(profile.get("clutch_button_label", "")) == "LT":
		lines.append("Triggers reported as buttons. If they have analog travel, turn off Hair Trigger mode (GameSir G8+: hold M + LT/RT for 2 s) and calibrate again. If they still report as buttons, use a USB-C cable or the controller's wireless dongle: Bluetooth on Windows may not expose analog triggers.")
	Gamepad.sanitize_profile(profile)
	if int(profile.get("dpad_up_button", 0)) < 0 or int(profile.get("dpad_left_button", 0)) < 0 or int(profile.get("dpad_right_button", 0)) < 0:
		lines.append("Some D-pad directions share codes with Start/L3/R3 on this controller; those directions are disabled so the real buttons work.")
	return "\n".join(lines)


# --- lifecycle -----------------------------------------------------------------------------------------------------

func _ready() -> void:
	add_to_group(GROUP)
	layer = LAYER
	# Opened over the pause menu while main.gd has paused the sim; the wizard must keep processing either way.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_steps = _step_defs()
	_build_ui()
	_show_ready()


func _show_ready() -> void:
	_pad = Gamepad.device()
	if _pad < 0:
		_show_no_pad()
		return
	_phase = Phase.READY
	_refresh_ui()


func _show_no_pad() -> void:
	_pad = -1
	_phase = Phase.NO_PAD
	_refresh_ui()


func _start_wizard() -> void:
	_pad = Gamepad.device()
	if _pad < 0:
		_show_no_pad()
		return
	_recorded = {"buttons": {}}
	_steps = _step_defs()
	_step_index = 0
	_begin_step()


func _retry() -> void:
	_start_wizard()


func _close() -> void:
	queue_free()


func _skip_step() -> void:
	if _phase != Phase.PRESS and _phase != Phase.RELEASE:
		return
	_finish_step()


# --- wizard state machine ------------------------------------------------------------------------------------------

func _begin_step() -> void:
	if _step_index >= _steps.size():
		_finish()
		return
	_phase = Phase.PRESS
	_hold_button = -1
	_lt_button_candidate = -1
	_rt_button_candidate = -1
	_baseline = _read_axes()
	_peak = _baseline.duplicate()
	_refresh_ui()


func _finish_step() -> void:
	_step_index += 1
	if _step_index >= _steps.size():
		_finish()
	else:
		_begin_step()


func _finish() -> void:
	if _pad < 0 or not Input.get_connected_joypads().has(_pad):
		_show_no_pad()
		return
	var pad_name := Input.get_joy_name(_pad)
	_recorded["name"] = pad_name
	var profile := build_profile(_recorded)
	Gamepad.apply_calibration(profile, Input.get_joy_guid(_pad), pad_name)
	_summary = summary_text(profile)
	_phase = Phase.SUMMARY
	_refresh_ui()


func _process(_delta: float) -> void:
	match _phase:
		Phase.READY:
			if _pad < 0 or not Input.get_connected_joypads().has(_pad):
				_show_no_pad()
		Phase.PRESS, Phase.RELEASE:
			if _pad < 0 or not Input.get_connected_joypads().has(_pad):
				_show_no_pad()
				return
			_pump()
			if _phase == Phase.PRESS or _phase == Phase.RELEASE:
				_update_live()
		_:
			pass


func _input(event: InputEvent) -> void:
	# Escape aborts from every state. Key presses are otherwise left to the UI, so the Cancel/Done buttons work.
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and (key.keycode == KEY_ESCAPE or key.physical_keycode == KEY_ESCAPE):
			get_viewport().set_input_as_handled()
			_close()
		return
	if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return # mouse (and non-Escape keys) reach the buttons
	# Modal for the pad: consume every joypad event before the GUI can hand it to a focused button underneath.
	# A is both the brake and ui_accept, so a Resume/Start button left focused would otherwise fire mid-wizard.
	Gamepad.note_event(event)
	get_viewport().set_input_as_handled()
	# Follow Gamepad.device()'s own rule: the pad that actually sends an event is the active one. A duplicated entry
	# (XInput + HID, or BLE + classic) can be the one device() picked before any input arrived, and that entry may
	# answer with all zeros forever; without this the wizard would sit waiting on the dead entry while the real
	# controller's presses are ignored.
	var event_pad := int(event.device)
	if event_pad >= 0 and event_pad != _pad and Input.get_connected_joypads().has(event_pad):
		_adopt_pad(event_pad)
	if event is InputEventJoypadButton:
		var button := event as InputEventJoypadButton
		# The Start/Done buttons are mouse-only (no control keeps focus over the wizard), so any pad button starts the
		# READY screen and closes the SUMMARY. During the steps every button press is a reading, not a command.
		if button.pressed and _phase == Phase.READY:
			_start_wizard()
		elif button.pressed and _phase == Phase.SUMMARY:
			_close()
		elif button.pressed and _phase == Phase.PRESS:
			_on_button_pressed(int(button.button_index))
		else:
			_pump()
		return
	if _pad < 0:
		return
	var motion := event as InputEventJoypadMotion
	if _phase == Phase.PRESS or _phase == Phase.RELEASE:
		_note_motion(motion)
		_pump()


# Switches to the pad that just produced input. Adoption normally happens during the first button steps, which do
# not read a baseline, so the trigger and stick steps already record from the live pad by the time they start.
func _adopt_pad(new_pad: int) -> void:
	if new_pad == _pad or new_pad < 0:
		return
	_pad = new_pad
	if _phase == Phase.READY or _phase == Phase.NO_PAD:
		_show_ready() # refresh the connected name, or leave the no-pad screen once a pad starts sending input


func _pump() -> void:
	if _phase == Phase.PRESS:
		_sample_press()
	elif _phase == Phase.RELEASE:
		_check_release()


func _on_button_pressed(button: int) -> void:
	if _phase != Phase.PRESS or button < 0:
		return
	var step := _current_step()
	if step.is_empty():
		return
	match String(step["kind"]):
		"button":
			if not _recorded.has("buttons"):
				_recorded["buttons"] = {}
			(_recorded["buttons"] as Dictionary)[String(step["key"])] = button
			_hold_button = button
			_phase = Phase.RELEASE
			_refresh_ui()
		"trigger":
			# Either trigger may report only as a button; remember the press and see whether an axis moves too.
			if String(step["which"]) == "left":
				if _lt_button_candidate < 0:
					_lt_button_candidate = button
					_refresh_ui()
			elif _rt_button_candidate < 0:
				_rt_button_candidate = button
				_refresh_ui()
		_:
			pass


# Waiting for the press of the current step. Triggers and sticks poll the axes (and every motion event feeds the
# same peak tracker), so a press that starts and ends between two frames is still recorded.
func _sample_press() -> void:
	var step := _current_step()
	if step.is_empty():
		return
	match String(step["kind"]):
		"trigger":
			_track_axes(_read_axes())
			if pick_moved_axis(_baseline, _peak, TIE_PREFERENCE, TRIGGER_PRESS) >= 0:
				# An axis moved: this is an analog trigger, even if the pad also sent a button event.
				_lt_button_candidate = -1
				_rt_button_candidate = -1
				_phase = Phase.RELEASE
				_refresh_ui()
			else:
				var which := String(step["which"])
				var candidate := _lt_button_candidate if which == "left" else _rt_button_candidate
				if candidate >= 0 and not Input.is_joy_button_pressed(_pad, candidate):
					# Button pressed and released, no axis moved: this trigger only reports as a button.
					_recorded["left_trigger" if which == "left" else "right_trigger"] = {
						"axis": -1, "rest": 0.0, "peak": 1.0, "moved": [], "button": candidate}
					_finish_step()
		"stick":
			_track_axes(_read_axes())
			_sample_stick(step)
		_:
			pass


func _sample_stick(step: Dictionary) -> void:
	var axis := pick_moved_axis(_baseline, _peak, int(step["prefer"]), STICK_PRESS)
	if axis < 0:
		return
	var excursion := float(_peak[axis]) - float(_baseline[axis])
	if absf(excursion) < 0.0001:
		return
	var inverted := signf(excursion) != float(step["expected"])
	var key := String(step["key"])
	if not _recorded.has(key):
		_recorded[key] = {}
	(_recorded[key] as Dictionary)[String(step["part"])] = {
		"axis": axis, "rest": float(_baseline[axis]), "inverted": inverted}
	_phase = Phase.RELEASE
	_refresh_ui()


# Waiting for the current control to return to rest before the next step starts.
func _check_release() -> void:
	var step := _current_step()
	if step.is_empty():
		return
	match String(step["kind"]):
		"button":
			if _hold_button >= 0 and not Input.is_joy_button_pressed(_pad, _hold_button):
				_finish_step()
		"trigger":
			var current := _read_axes()
			_track_axes(current) # the player may still be squeezing further while the trigger winds down
			if _max_current_delta(current) <= TRIGGER_RELEASE:
				_finish_trigger(step)
		"stick":
			if _max_current_delta(_read_axes()) <= STICK_RELEASE:
				_finish_step()


func _finish_trigger(step: Dictionary) -> void:
	var axis := pick_moved_axis(_baseline, _peak, TIE_PREFERENCE, TRIGGER_PRESS)
	if axis < 0:
		_finish_step()
		return
	var moved: Array = []
	for a in AXIS_COUNT:
		if absf(float(_peak[a]) - float(_baseline[a])) > TRIGGER_MOVED:
			moved.append(a)
	var key := "right_trigger" if String(step["which"]) == "right" else "left_trigger"
	_recorded[key] = {"axis": axis, "rest": float(_baseline[axis]), "peak": float(_peak[axis]), "moved": moved}
	_finish_step()


# --- axis sampling -------------------------------------------------------------------------------------------------

func _read_axes() -> Array:
	var values: Array = []
	values.resize(AXIS_COUNT)
	for a in AXIS_COUNT:
		values[a] = Input.get_joy_axis(_pad, a) if _pad >= 0 else 0.0
	return values


# Keeps the farthest excursion seen on each axis since the step began. A motion event's own value is fed in as well,
# because it is the value at the instant of the event even if a later poll has already seen the release.
func _note_motion(event: InputEventJoypadMotion) -> void:
	if _baseline.size() != AXIS_COUNT or _peak.size() != AXIS_COUNT:
		return
	_track_axis(int(event.axis), float(event.axis_value))


func _track_axes(values: Array) -> void:
	if _baseline.size() != AXIS_COUNT or _peak.size() != AXIS_COUNT:
		return
	for a in mini(AXIS_COUNT, values.size()):
		_track_axis(a, float(values[a]))


func _track_axis(axis: int, value: float) -> void:
	if axis < 0 or axis >= AXIS_COUNT:
		return
	var delta := absf(value - float(_baseline[axis]))
	if delta > absf(float(_peak[axis]) - float(_baseline[axis])):
		_peak[axis] = value


func _max_current_delta(values: Array) -> float:
	var worst := 0.0
	for a in mini(AXIS_COUNT, values.size()):
		worst = maxf(worst, absf(float(values[a]) - float(_baseline[a])))
	return worst


# --- steps and prompts ---------------------------------------------------------------------------------------------

static func _step_defs() -> Array:
	var steps: Array = []
	for entry in BUTTON_STEPS:
		steps.append({"kind": "button", "key": entry[0], "label": entry[1]})
	steps.append({"kind": "trigger", "which": "right", "key": "right_trigger", "label": "right trigger"})
	steps.append({"kind": "trigger", "which": "left", "key": "left_trigger", "label": "left trigger"})
	for stick in STICK_STEPS:
		steps.append(stick.duplicate())
	return steps


func _current_step() -> Dictionary:
	if _step_index < 0 or _step_index >= _steps.size():
		return {}
	return _steps[_step_index]


func _prompt_for(step: Dictionary) -> String:
	if step.is_empty():
		return ""
	var kind := String(step["kind"])
	if _phase == Phase.RELEASE:
		match kind:
			"button":
				return "Release %s" % String(step["label"])
			"trigger":
				return "Release the %s" % String(step["label"])
			"stick":
				return "Let the %s go" % String(step["label"])
	if kind == "button":
		return "Press %s" % String(step["label"])
	if kind == "trigger":
		if String(step["which"]) == "left":
			if _lt_button_candidate >= 0:
				return "Release the left trigger"
			return "Squeeze the left trigger all the way in (or press its button)"
		if _rt_button_candidate >= 0:
			return "Release the right trigger"
		return "Squeeze the right trigger all the way in (or press its button)"
	return String(step.get("prompt", ""))


func _hint_for(step: Dictionary) -> String:
	var kind := String(step["kind"])
	if kind == "button":
		return "It is recorded when pressed; the next step starts once it is released.\nEsc or Cancel stops without saving."
	if kind == "trigger":
		if String(step["which"]) == "left":
			return "Squeeze it all the way in and let it go. If your left trigger only reports as a button, press and release that button instead.\nEsc or Cancel stops without saving."
		return "Squeeze it all the way in and let it go, so the full travel is recorded. If your right trigger only reports as a button, press and release that button instead. An analog trigger in Hair Trigger mode acts like a button: turn that mode off (GameSir G8+: hold M + LT/RT for 2 s) and calibrate again for analog travel.\nEsc or Cancel stops without saving."
	return "Push it to the stop and let it go, so the direction is recorded.\nEsc or Cancel stops without saving."


func _pad_name() -> String:
	if _pad < 0:
		return "no controller"
	var name := Input.get_joy_name(_pad)
	return name if name != "" else "controller"


# --- UI ------------------------------------------------------------------------------------------------------------

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = UiTheme.SCRIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	# A scroll container keeps the summary and the long hints reachable on a short phone screen; on a desktop it
	# simply centres the plate, like the pause menu.
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.theme = UiTheme.build()
	add_child(scroll)

	var centre := CenterContainer.new()
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(centre)

	_panel = PanelContainer.new()
	_panel.theme_type_variation = "PlateBox"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_fit_panel()
	get_viewport().size_changed.connect(_fit_panel) # a rotated phone or a resized window
	centre.add_child(_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTheme.SP_3)
	_panel.add_child(box)

	_title_label = Label.new()
	_title_label.theme_type_variation = "Heading"
	box.add_child(_title_label)

	_prompt_label = Label.new()
	_prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt_label.add_theme_font_override("font", UiTheme.font(UiTheme.Face.UI, 600))
	_prompt_label.add_theme_font_size_override("font_size", 22)
	box.add_child(_prompt_label)

	_hint_label = Label.new()
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.theme_type_variation = "Muted"
	box.add_child(_hint_label)

	_progress_label = Label.new()
	_progress_label.theme_type_variation = "Muted"
	_progress_label.add_theme_font_size_override("font_size", UiTheme.FONT_SMALL)
	box.add_child(_progress_label)

	_live_label = Label.new()
	_live_label.theme_type_variation = "Mono"
	_live_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_live_label.add_theme_font_size_override("font_size", UiTheme.FONT_SMALL)
	_live_label.custom_minimum_size.y = 20
	box.add_child(_live_label)

	_summary_label = Label.new()
	_summary_label.theme_type_variation = "Mono"
	_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_label.add_theme_font_size_override("font_size", UiTheme.FONT_SMALL)
	box.add_child(_summary_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.SP_2)
	box.add_child(row)
	_start_button = _action_button("Start", true)
	_start_button.pressed.connect(_start_wizard)
	row.add_child(_start_button)
	_skip_button = _action_button("Skip", false)
	_skip_button.pressed.connect(_skip_step)
	row.add_child(_skip_button)
	_retry_button = _action_button("Retry", true)
	_retry_button.pressed.connect(_retry)
	row.add_child(_retry_button)
	_cancel_button = _action_button("Cancel", false)
	_cancel_button.pressed.connect(_close)
	row.add_child(_cancel_button)
	_done_button = _action_button("Done", true)
	_done_button.pressed.connect(_close)
	row.add_child(_done_button)


func _fit_panel() -> void:
	if _panel == null or not is_inside_tree():
		return
	var width := get_viewport().get_visible_rect().size.x
	_panel.custom_minimum_size = Vector2(clampf(minf(560.0, width - 32.0), 280.0, 560.0), 0)


# A button that is a mouse target before it is a label. Focus is disabled: the wizard must never leave a focused
# button of its own that a raw pad press could trigger (the underlying menu's focus is protected by _input instead).
func _action_button(text: String, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, UiTheme.TOUCH_MIN)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if primary:
		b.theme_type_variation = "PrimaryButton"
	return b


func _refresh_ui() -> void:
	if _title_label == null:
		return
	var step := _current_step()
	var in_wizard := _phase == Phase.PRESS or _phase == Phase.RELEASE
	_start_button.visible = _phase == Phase.READY
	_skip_button.visible = in_wizard
	_retry_button.visible = _phase == Phase.NO_PAD
	_cancel_button.visible = _phase == Phase.READY or _phase == Phase.NO_PAD or in_wizard
	_done_button.visible = _phase == Phase.SUMMARY
	_progress_label.visible = in_wizard
	_live_label.visible = in_wizard
	_summary_label.visible = _phase == Phase.SUMMARY
	_title_label.text = "Controller calibration"
	match _phase:
		Phase.READY:
			_prompt_label.text = "Ready to calibrate"
			_hint_label.text = "Connected: %s\n\nYou will press each button once, then squeeze both triggers and push both sticks in four directions. The result is saved for this controller.\n\nIf the triggers act like switches, turn off the controller's Hair Trigger mode first (GameSir G8+: hold M + LT/RT for 2 s), so they report analog travel.\n\nEsc or Cancel closes without saving." % _pad_name()
			_progress_label.text = ""
			_live_label.text = ""
			_summary_label.text = ""
		Phase.NO_PAD:
			_prompt_label.text = "No controller connected"
			_hint_label.text = "Plug in a controller (USB or Bluetooth), then choose Retry.\n\nEsc or Cancel closes."
			_progress_label.text = ""
			_live_label.text = ""
			_summary_label.text = ""
		Phase.PRESS, Phase.RELEASE:
			_prompt_label.text = _prompt_for(step)
			_hint_label.text = _hint_for(step)
			_progress_label.text = "Step %d of %d" % [_step_index + 1, _steps.size()]
			_summary_label.text = ""
		Phase.SUMMARY:
			_title_label.text = "Calibration saved"
			_prompt_label.text = "Controller mapped"
			_hint_label.text = "Saved for %s. The new mapping is live in the game and in menus." % _pad_name()
			_progress_label.text = ""
			_live_label.text = ""
			_summary_label.text = _summary


func _update_live() -> void:
	var step := _current_step()
	if step.is_empty():
		return
	var kind := String(step["kind"])
	if kind == "button":
		if _phase == Phase.RELEASE:
			_live_label.text = "Recorded button %d - release it" % _hold_button
		else:
			_live_label.text = "Waiting for a button press..."
		return
	if kind == "trigger" and String(step["which"]) == "left" and _lt_button_candidate >= 0:
		_live_label.text = "Button %d - release it if that is the left trigger" % _lt_button_candidate
		return
	if kind == "trigger" and String(step["which"]) == "right" and _rt_button_candidate >= 0:
		_live_label.text = "Button %d - release it if that is the right trigger" % _rt_button_candidate
		return
	var current := _read_axes()
	var parts := PackedStringArray()
	for a in AXIS_COUNT:
		if absf(float(current[a]) - float(_baseline[a])) > 0.05:
			parts.append("axis %d: %.2f" % [a, float(current[a])])
	if parts.is_empty():
		if kind == "trigger":
			_live_label.text = "Trigger at rest. Squeeze it all the way in."
		else:
			_live_label.text = "Stick centred. Push it to the stop."
	else:
		_live_label.text = "Reading: " + "   ".join(parts)
