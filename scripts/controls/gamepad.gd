class_name Gamepad
extends RefCounted

# Gamepad input, laid out like a motorcycle's controls rather than a car's:
#
#   right trigger   throttle   analog, the finger's position is the opening
#   left trigger    clutch     analog, 0 = engaged, 1 = pulled in
#   A               brake      (the sim's brake is on/off)
#   RB              upshift
#   LB              downshift
#   Y               starter    hold to crank
#   X               quickshifter on/off
#   B               launch control on/off (or digital clutch if the triggers share an axis)
#   R3              reset bike
#   L3              tap = next dash page, hold = slow motion
#   D-pad           left/right rider aids, up/down camera views
#   Start           pause / open the game menu
#   Back            kill switch, or resume while paused
#
# The triggers are the reason a pad is worth supporting at all: a key can only ramp, a trigger reports where your
# finger actually is. Every function takes the device id, so one pad is polled per frame.
#
# A pad can be calibrated from Settings (main menu or pause menu). Calibration records the raw button indices and
# trigger/stick axes for the actual controller, so pads Godot/SDL has no mapping for still work. The legacy [pad]
# section keeps the auto-learned trigger axes; each controller gets its own [profile:<guid>] section.

const TRIGGER_DEADZONE := 0.06 # below this a released trigger reads 0: they rest slightly open and drift
# Trigger travel at which the plates are fully apart, for the starter interlock only. It is deliberately just past the
# end of the friction zone: the sim's clutch_held flag FORCES the clutch open, so taking it any earlier would throw away
# the rest of the analog zone above it (it used to fire at 0.55, which is why the bite only appeared in the last 30 %).
const CLUTCH_FULL := 0.65
# The sim maps lever pull to grip linearly across its whole range (grip is 1.0 until pull 0.5), so feeding it the raw
# trigger would waste the first half of the travel and squeeze the friction zone into the remaining 40 %. These two
# constants put the sim's bite window where a real lever has it: 8 % of travel is free play, the plates slip from there
# to 62 %, and past 62 % they are fully apart. Half a trigger is already most of the way disengaged (22 % grip), because
# on a bike you do not have to bury the lever to cut drive.
const CLUTCH_TRAVEL_BITE_START := 0.08
const CLUTCH_TRAVEL_BITE_END := 0.62
const LEVER_BITE_START := 0.5 # EngineSim.CLUTCH_BITE_START, duplicated here so the mapping reads on its own
const LEVER_BITE_END := 0.9 # EngineSim.CLUTCH_BITE_END
const STICK_DEADZONE := 0.2 # stick resting noise, so the camera is still when the thumb leaves it

# --- button bindings ---------------------------------------------------------------------------------------------
# These are raw Godot joy-button indices. On an SDL-mapped pad they are the standard JOY_BUTTON_* values; calibration
# changes them to what the controller actually reports. They are deliberately variables rather than constants.
static var BRAKE_BUTTON := JOY_BUTTON_A
static var UPSHIFT_BUTTON := JOY_BUTTON_RIGHT_SHOULDER
static var DOWNSHIFT_BUTTON := JOY_BUTTON_LEFT_SHOULDER
static var STARTER_BUTTON := JOY_BUTTON_Y
static var PAUSE_BUTTON := JOY_BUTTON_START
static var KILL_BUTTON := JOY_BUTTON_BACK
static var QUICKSHIFTER_BUTTON := JOY_BUTTON_X
static var LAUNCH_BUTTON := JOY_BUTTON_B
static var RESET_BUTTON := JOY_BUTTON_RIGHT_STICK
static var DASH_BUTTON := JOY_BUTTON_LEFT_STICK # tap = dash page, hold = slow motion
static var DPAD_LEFT_BUTTON := JOY_BUTTON_DPAD_LEFT
static var DPAD_RIGHT_BUTTON := JOY_BUTTON_DPAD_RIGHT
static var DPAD_UP_BUTTON := JOY_BUTTON_DPAD_UP
static var DPAD_DOWN_BUTTON := JOY_BUTTON_DPAD_DOWN
# Menus use these through the InputMap (refresh_ui_mapping). Kept here so calibration updates menus too.
static var UI_ACCEPT_BUTTON := JOY_BUTTON_A
static var UI_CANCEL_BUTTON := JOY_BUTTON_B
# -1 = use the analog clutch trigger. Set to a button index when the controller reports both triggers on one axis (the
# calibration does this automatically): the clutch then becomes a hold-button, exactly like the keyboard's Shift.
static var CLUTCH_BUTTON := -1
static var CLUTCH_BUTTON_LABEL := "" # "B" when the fallback above is in use, for the on-screen hint
# -1 = use the analog throttle trigger. Set by calibration when the right trigger only reports as a button: throttle is
# then ramped on its hold exactly like the keyboard's W (main.gd's digital-throttle path).
static var THROTTLE_BUTTON := -1
static var THROTTLE_BUTTON_LABEL := "" # "RT" when the fallback above is in use

# --- axis bindings -----------------------------------------------------------------------------------------------
# Which axis the triggers actually live on. The SDL mapping puts them on 4 and 5, and that is what most pads do - but a
# pad that reports its triggers elsewhere (or as a combined Z axis) leaves the throttle dead with no error, which is
# exactly the failure that looks like "the clutch works but the throttle does not". The throttle axis therefore learns
# itself: the first time any axis other than the clutch one is squeezed hard, that axis becomes the throttle.
static var throttle_axis := JOY_AXIS_TRIGGER_RIGHT
static var clutch_axis := JOY_AXIS_TRIGGER_LEFT
static var left_x_axis := JOY_AXIS_LEFT_X
static var left_y_axis := JOY_AXIS_LEFT_Y
static var right_x_axis := JOY_AXIS_RIGHT_X
static var right_y_axis := JOY_AXIS_RIGHT_Y
static var left_x_rest := 0.0
static var left_y_rest := 0.0
static var right_x_rest := 0.0
static var right_y_rest := 0.0
static var left_x_inverted := false
static var left_y_inverted := false
static var right_x_inverted := false
static var right_y_inverted := false

const CONFIG_PATH := "user://pad_axes.cfg"
const PROFILE_SECTION := "profile:"

# The axes a trigger can plausibly sit on: SDL puts them on 4 and 5, some pads report a combined or shifted axis after
# them. Sticks are 0-3 and are deliberately not candidates, so pushing a stick can never be learned as a throttle.
const TRIGGER_AXES := [4, 5, 6, 7]

# The first connected gamepad, or -1 when none is attached. Asked every frame, because pads come and go.
#
# A duplicated entry is common on Windows: one device shows up once per transport (XInput + HID, or BLE + classic), and
# one of those entries answers with all zeros forever. Taking pads[0] blindly then means no input at all, which looks
# exactly like a dead controller. The device that produced the most recent input event therefore wins; the choice is
# remembered between events.
static var _last_active := -1
static var _last_event_device := -1
static var _applied_guid := ""
static var _profiles: Dictionary = {} # guid -> profile dictionary
static var _calibrated := false # a calibrated profile is active: do not run the old auto-learn


# Called by every scene root that can be on screen before the game: reads the saved profiles, applies the profile of
# the pad that is connected and teaches the InputMap the calibrated menu buttons.
static func boot() -> void:
	load_config()
	apply_for_current_pad()


static func has_pad() -> bool:
	return not Input.get_connected_joypads().is_empty()


static func is_calibrated() -> bool:
	return _calibrated


static func note_event(event: InputEvent) -> void:
	# Input events carry the real device index, unlike the duplicate-prone Input.get_connected_joypads order.
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if event.device >= 0:
			_last_event_device = event.device


static func device() -> int:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		_last_active = -1
		return -1
	# A duplicated entry is common on Windows: one device shows up once per transport, and one of those entries can
	# answer with all zeros forever. A pressed button is the strongest signal: take that pad at once, so holding the
	# starter is never read from the other duplicate. With no button down, take the pad whose axis is furthest from
	# centre (resting noise stays small); keep the last choice when both are quiet. Do NOT switch on every
	# InputEventJoypadMotion: a duplicate that only echoes axis noise would steal the poll between press and read.
	for p in pads:
		if _pad_has_button(p):
			_last_active = p
			_apply_profile_for(p)
			return p
	var best := -1
	var best_axis := 0.0
	for p in pads:
		var strength := _pad_axis_signal(p)
		if strength > best_axis:
			best_axis = strength
			best = p
	if best >= 0:
		_last_active = best
	elif _last_active in pads:
		best = _last_active
	else:
		best = pads[0]
	_last_active = best
	_apply_profile_for(best)
	return best


static func _pad_has_button(pad: int) -> bool:
	for b in 32:
		if Input.is_joy_button_pressed(pad, b):
			return true
	return false


static func _pad_axis_signal(pad: int) -> float:
	var strongest := 0.0
	for a in 10:
		strongest = maxf(strongest, absf(Input.get_joy_axis(pad, a)))
	return strongest


# One trigger axis with its resting noise dropped and the remaining travel spread over the full 0..1 range, so
# 0.06 reads 0 and 1.0 still reads 1.0 - a bare threshold would leave a small step at the bottom and cost range.
static func shape_trigger(raw: float) -> float:
	if raw <= TRIGGER_DEADZONE:
		return 0.0
	return clampf((raw - TRIGGER_DEADZONE) / (1.0 - TRIGGER_DEADZONE), 0.0, 1.0)


static func trigger(pad: int, which: int) -> float:
	if pad < 0:
		return 0.0
	var raw := Input.get_joy_axis(pad, which)
	return shape_trigger(normalize_axis(which, raw))


static func raw_axis(pad: int, axis: int) -> float:
	return 0.0 if pad < 0 else Input.get_joy_axis(pad, axis)


static func is_pressed(pad: int, button: int) -> bool:
	return pad >= 0 and button >= 0 and Input.is_joy_button_pressed(pad, button)


# The axis that moved the most between two samples, or -1 when nothing moved enough. Used by the calibration wizard.
static func moved_axis(before: Array, after: Array, exclude := -1, min_delta := 0.25) -> int:
	var best := -1
	var best_delta := min_delta
	for i in mini(before.size(), after.size()):
		if i == exclude:
			continue
		var delta := absf(float(after[i]) - float(before[i]))
		if delta > best_delta:
			best_delta = delta
			best = i
	return best


# Adopts the first trigger axis that is squeezed while the configured one sits at rest. Both triggers use the same
# rule, so a pad that reports either of them off-axis fixes itself. The one thing a passive rule cannot know is *which*
# trigger you are squeezing when neither axis is mapped yet - two unknown triggers are indistinguishable without a
# label - so the first one squeezed is taken as the throttle, and the other as the clutch. On a pad where both are
# unknown, squeeze the throttle first.
static func pick_axis(values: Array, configured: int, exclude: int) -> int:
	if configured >= 0 and configured < values.size() and values[configured] > 0.5:
		return -1 # the axis in use is already the right one
	for a in TRIGGER_AXES:
		if a == exclude or a == configured or a >= values.size():
			continue
		if values[a] > 0.5:
			return a
	return -1


# Runs the rule above for both triggers against the live pad. Returns "throttle", "clutch" or "" for no change.
static func learn_axes(pad: int) -> String:
	if pad < 0:
		return ""
	var values := []
	values.resize(8)
	for a in 8:
		values[a] = raw_axis(pad, a)
		note_axis(a, values[a]) # digital-trigger detection still needs the running values
	if _calibrated:
		return "" # a calibrated profile's axes are authoritative; do not let the old auto-learn move them
	var axis := pick_axis(values, throttle_axis, clutch_axis)
	if axis >= 0:
		throttle_axis = axis
		save_config()
		return "throttle"
	axis = pick_axis(values, clutch_axis, throttle_axis)
	if axis >= 0:
		clutch_axis = axis
		save_config()
		return "clutch"
	return ""


# --- trigger resolution --------------------------------------------------------------------------------------------
# A trigger reported only as 0 or 1 is a switch, not an analog input: no curve can put back travel the pad never sent.
# Every axis read is therefore watched for intermediate values, and once one has been seen fully pressed with none, it
# is treated as digital and the throttle ramps on its hold the way the W key does, instead of slamming to 100 %.
static var _axis_mid: Dictionary = {} # axis -> true once a value between TRIGGER_DEADZONE and 0.6 was seen
static var _axis_peak: Dictionary = {} # axis -> highest value seen
static var _axis_rest: Dictionary = {} # axis -> lowest value seen, i.e. where the control rests
# Values from the calibration wizard: they beat the running min/max because the wizard actually measured the full
# travel, including the negative half of a bipolar (DirectInput/HID) trigger.
static var _calibrated_rest: Dictionary = {}
static var _calibrated_peak: Dictionary = {}


static func note_axis(axis: int, value: float) -> void:
	if value > TRIGGER_DEADZONE and value < 0.6:
		_axis_mid[axis] = true
	_axis_peak[axis] = maxf(float(_axis_peak.get(axis, value)), value)
	_axis_rest[axis] = minf(float(_axis_rest.get(axis, value)), value)


static func reset_axis_tracking() -> void:
	_axis_mid.clear()
	_axis_peak.clear()
	_axis_rest.clear()


# Maps an axis reading onto 0..1 using the range the axis has actually shown, because trigger conventions differ:
# XInput pads rest at 0 and rise to 1, while a DirectInput/HID pad can rest at -1 and rise to +1 (or anywhere in
# between). Assuming "rest is 0" on a pad that rests at -1 makes the trigger look stuck shut for the first half of its
# travel - which is indistinguishable from a broken trigger.
static func normalize_axis(axis: int, value: float) -> float:
	var rest := float(_calibrated_rest.get(axis, _axis_rest.get(axis, 0.0)))
	var peak := 1.0
	if _calibrated_peak.has(axis):
		peak = float(_calibrated_peak[axis])
	else:
		# The running maximum is only a full-scale reference once it really reaches the top of the travel. Using a
		# partial earlier squeeze as the peak makes the next, slightly deeper squeeze read as 100 %: a trigger that
		# jumped 0.063 -> 1.000 on the GameSir (raw 0.119 -> 0.238) was exactly this. Until a near-full pull has
		# been seen, use the axis's real ceiling (1.0) and let the raw travel speak.
		var dynamic_peak := float(_axis_peak.get(axis, 1.0))
		peak = dynamic_peak if dynamic_peak > 0.9 else 1.0
	if peak - rest < 0.2:
		return maxf(value, 0.0) # not enough evidence yet: fall back to the plain 0..1 reading
	return clampf((value - rest) / (peak - rest), 0.0, 1.0)


# True once the axis has been pressed fully and has never shown a value in between: a 0/1 switch.
static func axis_is_digital(axis: int) -> bool:
	return float(_axis_peak.get(axis, 0.0)) > 0.9 and not bool(_axis_mid.get(axis, false))


static func throttle_is_digital() -> bool:
	return THROTTLE_BUTTON >= 0 or axis_is_digital(throttle_axis)


# 0 = throttle shut, 1 = wide open, tracking the finger in both directions. A right trigger that only reports as a
# button reads 1 while held; main.gd ramps it like W because throttle_is_digital() is then true.
static func throttle(pad: int) -> float:
	if pad < 0:
		return 0.0
	if THROTTLE_BUTTON >= 0:
		return 1.0 if Input.is_joy_button_pressed(pad, THROTTLE_BUTTON) else 0.0
	if throttle_axis < 0:
		return 0.0
	return shape_trigger(normalize_axis(throttle_axis, raw_axis(pad, throttle_axis)))


# How far the clutch trigger itself is pulled, 0 released to 1 all the way in. A digital fallback button reads 1
# while held, which is the same full pull the keyboard's Shift gives.
static func clutch_travel(pad: int) -> float:
	if pad < 0:
		return 0.0
	if CLUTCH_BUTTON >= 0:
		return 1.0 if Input.is_joy_button_pressed(pad, CLUTCH_BUTTON) else 0.0
	if clutch_axis < 0:
		return 0.0
	return shape_trigger(normalize_axis(clutch_axis, raw_axis(pad, clutch_axis)))


# The trigger's travel turned into the lever pull the sim expects, with its bite window stretched over the travel.
# 0 -> 0 (fully engaged), 1 -> 1 (fully apart), and grip goes from 1 to 0 across CLUTCH_TRAVEL_BITE_START..END.
static func lever_from_travel(travel: float) -> float:
	if travel <= CLUTCH_TRAVEL_BITE_START:
		return 0.0 # lever all the way out: the plates are clamped, and the sim's grip stays 1.0 up to pull 0.5
	var t := clampf((travel - CLUTCH_TRAVEL_BITE_START) / (CLUTCH_TRAVEL_BITE_END - CLUTCH_TRAVEL_BITE_START), 0.0, 1.0)
	return lerpf(LEVER_BITE_START, LEVER_BITE_END, t)


# 0 = clutch engaged, 1 = lever fully in, in sim units: clutch_pull, so it slips by the amount shown.
static func clutch(pad: int) -> float:
	return lever_from_travel(clutch_travel(pad))


# True once the trigger is at the top of its travel, where the plates are apart. For the starter interlock, never for
# driving the sim: the analog pull above is what slips the clutch.
static func clutch_full(pad: int) -> bool:
	return clutch_travel(pad) >= CLUTCH_FULL


static func braking(pad: int) -> bool:
	return is_pressed(pad, BRAKE_BUTTON)


# -1 for a downshift (LB), 1 for an upshift (RB), 0 for nothing.
static func shift_force(pad: int) -> float:
	if pad < 0:
		return 0.0
	if is_pressed(pad, UPSHIFT_BUTTON):
		return 1.0
	if is_pressed(pad, DOWNSHIFT_BUTTON):
		return -1.0
	return 0.0


# Y held: the starter turns while it is down, the same as the on-screen button.
static func starter(pad: int) -> bool:
	return is_pressed(pad, STARTER_BUTTON)


# A raw stick value mapped around its calibrated rest to -1..1, with a deadzone and optional inversion. Used by the
# camera so a drifting/noisy stick does not slowly spin the view.
static func shape_stick(raw: float, rest: float, inverted := false, deadzone := STICK_DEADZONE) -> float:
	var v := clampf((raw - rest) / maxf(1.0 - absf(rest), 0.2), -1.0, 1.0)
	if inverted:
		v = -v
	if absf(v) <= deadzone:
		return 0.0
	return signf(v) * (absf(v) - deadzone) / (1.0 - deadzone)


static func stick_axis(pad: int, axis: int, rest: float, inverted := false) -> float:
	if pad < 0:
		return 0.0
	return shape_stick(raw_axis(pad, axis), rest, inverted)


# Shown once when a pad is plugged in, so the rider is not guessing which shoulder does what.
static func mapping_hint() -> String:
	var throttle := "RT THROTTLE"
	if THROTTLE_BUTTON >= 0:
		throttle = "%s THROTTLE" % (THROTTLE_BUTTON_LABEL if THROTTLE_BUTTON_LABEL != "" else "BTN")
	var clutch := "LT CLUTCH"
	if CLUTCH_BUTTON >= 0:
		clutch = "%s CLUTCH" % (CLUTCH_BUTTON_LABEL if CLUTCH_BUTTON_LABEL != "" else "BTN")
	var launch := "B LAUNCH" if LAUNCH_BUTTON >= 0 else "LAUNCH IN SETUP"
	return "GAMEPAD: %s   %s   A BRAKE   RB UPSHIFT   LB DOWNSHIFT   Y START   X QUICKSHIFT   %s   R3 RESET   L3 DASH (HOLD SLOW-MO)   START PAUSE   BACK KILL" % [throttle, clutch, launch]


# One line with everything the pad is reporting, for the F9 readout. It names the axis each trigger is being read from,
# so a wrong axis is visible at a glance instead of looking like a dead trigger.
static func describe(pad: int) -> String:
	if pad < 0:
		return "PAD: none connected"
	var axes := PackedStringArray()
	for a in 10:
		var v := raw_axis(pad, a)
		if absf(v) > 0.02:
			axes.append("%d=%.2f" % [a, v])
	var buttons := PackedStringArray()
	for b in 32:
		if Input.is_joy_button_pressed(pad, b):
			buttons.append(str(b))
	var throttle_desc := ("btn%d" % THROTTLE_BUTTON) if THROTTLE_BUTTON >= 0 else ("ax%d %.2f%s" % [throttle_axis, throttle(pad), " DIGITAL" if throttle_is_digital() else ""])
	return "PAD %s  thr=%s  clut=%s  axes[%s] btn[%s]" % [
		Input.get_joy_name(pad), throttle_desc,
		("btn%d" % CLUTCH_BUTTON) if CLUTCH_BUTTON >= 0 else ("ax%d %.2f" % [clutch_axis, clutch_travel(pad)]),
		", ".join(axes), ",".join(buttons)]


# --- persistence --------------------------------------------------------------------------------------------------

static func save_config() -> void:
	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH) # preserve the per-controller profile sections
	cfg.set_value("pad", "throttle_axis", throttle_axis)
	cfg.set_value("pad", "clutch_axis", clutch_axis)
	cfg.save(CONFIG_PATH)
	_legacy_throttle_axis = throttle_axis
	_legacy_clutch_axis = clutch_axis


static func load_config() -> void:
	_reset_bindings()
	_profiles.clear()
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return
	_legacy_throttle_axis = int(cfg.get_value("pad", "throttle_axis", _legacy_throttle_axis))
	_legacy_clutch_axis = int(cfg.get_value("pad", "clutch_axis", _legacy_clutch_axis))
	_reset_bindings()
	var defaults := _current_profile()
	for section in cfg.get_sections():
		if not section.begins_with(PROFILE_SECTION):
			continue
		var guid := section.substr(PROFILE_SECTION.length())
		var profile := {"name": str(cfg.get_value(section, "name", ""))}
		for key in defaults:
			profile[key] = cfg.get_value(section, key, defaults[key])
		_profiles[guid] = profile


# The active pad's calibration. Also writes user://pad_axes.cfg and updates the menu InputMap immediately.
static func apply_calibration(profile: Dictionary, guid: String, pad_name := "") -> void:
	if guid == "":
		guid = "default"
	_reset_bindings()
	_apply_dict(profile)
	_calibrated = true
	_applied_guid = guid
	_profiles[guid] = profile.duplicate(true)
	_profiles[guid]["name"] = pad_name
	_write_profile(guid, pad_name)
	refresh_ui_mapping()


static func apply_for_current_pad() -> void:
	device() # selects and applies the connected pad's profile through the same duplicate-safe path gameplay uses
	refresh_ui_mapping()


static func refresh_ui_mapping() -> void:
	# Godot's default UI actions assume SDL's button/axis indices. Replace only the joypad half so keyboard/mouse
	# navigation stays intact and a calibrated pad can drive every menu too.
	_set_ui_buttons("ui_accept", [UI_ACCEPT_BUTTON] if UI_ACCEPT_BUTTON >= 0 else [])
	_set_ui_buttons("ui_cancel", [UI_CANCEL_BUTTON] if UI_CANCEL_BUTTON >= 0 else [])
	_set_ui_direction("ui_left", DPAD_LEFT_BUTTON, left_x_axis, left_x_rest, left_x_inverted, -1.0)
	_set_ui_direction("ui_right", DPAD_RIGHT_BUTTON, left_x_axis, left_x_rest, left_x_inverted, 1.0)
	_set_ui_direction("ui_up", DPAD_UP_BUTTON, left_y_axis, left_y_rest, left_y_inverted, -1.0)
	_set_ui_direction("ui_down", DPAD_DOWN_BUTTON, left_y_axis, left_y_rest, left_y_inverted, 1.0)


static func _set_ui_buttons(action: String, buttons: Array) -> void:
	if not InputMap.has_action(action):
		return
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton:
			InputMap.action_erase_event(action, event)
	for button in buttons:
		var event := InputEventJoypadButton.new()
		event.button_index = int(button)
		InputMap.action_add_event(action, event)


static func _set_ui_direction(action: String, dpad: int, axis: int, rest: float, inverted: bool, sign_value: float) -> void:
	if not InputMap.has_action(action):
		return
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			InputMap.action_erase_event(action, event)
	if dpad >= 0:
		var button := InputEventJoypadButton.new()
		button.button_index = dpad
		InputMap.action_add_event(action, button)
	if axis >= 0:
		var motion := InputEventJoypadMotion.new()
		motion.axis = axis
		# The event value is compared with the raw reading. Compensate for a stick whose direction was calibrated
		# inverted so "left" is still left.
		motion.axis_value = sign_value * (-1.0 if inverted else 1.0)
		InputMap.action_add_event(action, motion)


static func _reset_bindings() -> void:
	BRAKE_BUTTON = JOY_BUTTON_A
	UPSHIFT_BUTTON = JOY_BUTTON_RIGHT_SHOULDER
	DOWNSHIFT_BUTTON = JOY_BUTTON_LEFT_SHOULDER
	STARTER_BUTTON = JOY_BUTTON_Y
	PAUSE_BUTTON = JOY_BUTTON_START
	KILL_BUTTON = JOY_BUTTON_BACK
	QUICKSHIFTER_BUTTON = JOY_BUTTON_X
	LAUNCH_BUTTON = JOY_BUTTON_B
	RESET_BUTTON = JOY_BUTTON_RIGHT_STICK
	DASH_BUTTON = JOY_BUTTON_LEFT_STICK
	DPAD_LEFT_BUTTON = JOY_BUTTON_DPAD_LEFT
	DPAD_RIGHT_BUTTON = JOY_BUTTON_DPAD_RIGHT
	DPAD_UP_BUTTON = JOY_BUTTON_DPAD_UP
	DPAD_DOWN_BUTTON = JOY_BUTTON_DPAD_DOWN
	UI_ACCEPT_BUTTON = JOY_BUTTON_A
	UI_CANCEL_BUTTON = JOY_BUTTON_B
	CLUTCH_BUTTON = -1
	CLUTCH_BUTTON_LABEL = ""
	THROTTLE_BUTTON = -1
	THROTTLE_BUTTON_LABEL = ""
	throttle_axis = _legacy_throttle_axis
	clutch_axis = _legacy_clutch_axis
	left_x_axis = JOY_AXIS_LEFT_X
	left_y_axis = JOY_AXIS_LEFT_Y
	right_x_axis = JOY_AXIS_RIGHT_X
	right_y_axis = JOY_AXIS_RIGHT_Y
	left_x_rest = 0.0
	left_y_rest = 0.0
	right_x_rest = 0.0
	right_y_rest = 0.0
	left_x_inverted = false
	left_y_inverted = false
	right_x_inverted = false
	right_y_inverted = false
	_calibrated = false
	_applied_guid = ""
	_calibrated_rest.clear()
	_calibrated_peak.clear()


static func _current_profile() -> Dictionary:
	return {
		"name": "",
		"brake_button": BRAKE_BUTTON, "upshift_button": UPSHIFT_BUTTON, "downshift_button": DOWNSHIFT_BUTTON,
		"starter_button": STARTER_BUTTON, "pause_button": PAUSE_BUTTON, "kill_button": KILL_BUTTON,
		"quickshifter_button": QUICKSHIFTER_BUTTON, "launch_button": LAUNCH_BUTTON, "reset_button": RESET_BUTTON,
		"dash_button": DASH_BUTTON, "dpad_left_button": DPAD_LEFT_BUTTON, "dpad_right_button": DPAD_RIGHT_BUTTON,
		"dpad_up_button": DPAD_UP_BUTTON, "dpad_down_button": DPAD_DOWN_BUTTON,
		"ui_accept_button": UI_ACCEPT_BUTTON, "ui_cancel_button": UI_CANCEL_BUTTON,
		"throttle_axis": throttle_axis, "clutch_axis": clutch_axis,
		"clutch_button": CLUTCH_BUTTON, "clutch_button_label": CLUTCH_BUTTON_LABEL,
		"throttle_button": THROTTLE_BUTTON, "throttle_button_label": THROTTLE_BUTTON_LABEL,
		"left_x_axis": left_x_axis, "left_y_axis": left_y_axis, "right_x_axis": right_x_axis, "right_y_axis": right_y_axis,
		"left_x_rest": left_x_rest, "left_y_rest": left_y_rest, "right_x_rest": right_x_rest, "right_y_rest": right_y_rest,
		"left_x_inverted": left_x_inverted, "left_y_inverted": left_y_inverted,
		"right_x_inverted": right_x_inverted, "right_y_inverted": right_y_inverted,
		"throttle_rest": float(_calibrated_rest.get(throttle_axis, 0.0)),
		"throttle_peak": float(_calibrated_peak.get(throttle_axis, 1.0)),
		"clutch_rest": float(_calibrated_rest.get(clutch_axis, 0.0)),
		"clutch_peak": float(_calibrated_peak.get(clutch_axis, 1.0)),
	}


# On an unmapped raw pad Godot synthesises the D-pad as JOY_BUTTON_DPAD_* indices 11..14, while the device's own raw
# buttons can also use 11..14 (Start, L3, R3 on the GameSir G8+). If a D-pad direction claims an index another action
# already owns, keep the real button (Start/L3/R3/...) and disable that D-pad direction: pressing Start must not also
# move the camera or toggle an aid. D-pad down (12) survives when nothing else uses it.
static func sanitize_profile(profile: Dictionary) -> void:
	var claimed := {}
	for key in ["brake_button", "upshift_button", "downshift_button", "starter_button", "pause_button", "kill_button",
			"quickshifter_button", "launch_button", "reset_button", "dash_button", "throttle_button", "clutch_button"]:
		var button := int(profile.get(key, -1))
		if button >= 0:
			claimed[button] = key
	for key in ["dpad_left_button", "dpad_right_button", "dpad_up_button", "dpad_down_button"]:
		var button := int(profile.get(key, -1))
		if button >= 0 and claimed.has(button):
			profile[key] = -1
		elif button >= 0:
			claimed[button] = key


static func _apply_dict(profile: Dictionary) -> void:
	sanitize_profile(profile)
	BRAKE_BUTTON = int(profile.get("brake_button", BRAKE_BUTTON))
	UPSHIFT_BUTTON = int(profile.get("upshift_button", UPSHIFT_BUTTON))
	DOWNSHIFT_BUTTON = int(profile.get("downshift_button", DOWNSHIFT_BUTTON))
	STARTER_BUTTON = int(profile.get("starter_button", STARTER_BUTTON))
	PAUSE_BUTTON = int(profile.get("pause_button", PAUSE_BUTTON))
	KILL_BUTTON = int(profile.get("kill_button", KILL_BUTTON))
	QUICKSHIFTER_BUTTON = int(profile.get("quickshifter_button", QUICKSHIFTER_BUTTON))
	LAUNCH_BUTTON = int(profile.get("launch_button", LAUNCH_BUTTON))
	RESET_BUTTON = int(profile.get("reset_button", RESET_BUTTON))
	DASH_BUTTON = int(profile.get("dash_button", DASH_BUTTON))
	DPAD_LEFT_BUTTON = int(profile.get("dpad_left_button", DPAD_LEFT_BUTTON))
	DPAD_RIGHT_BUTTON = int(profile.get("dpad_right_button", DPAD_RIGHT_BUTTON))
	DPAD_UP_BUTTON = int(profile.get("dpad_up_button", DPAD_UP_BUTTON))
	DPAD_DOWN_BUTTON = int(profile.get("dpad_down_button", DPAD_DOWN_BUTTON))
	UI_ACCEPT_BUTTON = int(profile.get("ui_accept_button", UI_ACCEPT_BUTTON))
	UI_CANCEL_BUTTON = int(profile.get("ui_cancel_button", UI_CANCEL_BUTTON))
	throttle_axis = int(profile.get("throttle_axis", throttle_axis))
	clutch_axis = int(profile.get("clutch_axis", clutch_axis))
	CLUTCH_BUTTON = int(profile.get("clutch_button", CLUTCH_BUTTON))
	CLUTCH_BUTTON_LABEL = str(profile.get("clutch_button_label", CLUTCH_BUTTON_LABEL))
	THROTTLE_BUTTON = int(profile.get("throttle_button", THROTTLE_BUTTON))
	THROTTLE_BUTTON_LABEL = str(profile.get("throttle_button_label", THROTTLE_BUTTON_LABEL))
	left_x_axis = int(profile.get("left_x_axis", left_x_axis))
	left_y_axis = int(profile.get("left_y_axis", left_y_axis))
	right_x_axis = int(profile.get("right_x_axis", right_x_axis))
	right_y_axis = int(profile.get("right_y_axis", right_y_axis))
	left_x_rest = float(profile.get("left_x_rest", left_x_rest))
	left_y_rest = float(profile.get("left_y_rest", left_y_rest))
	right_x_rest = float(profile.get("right_x_rest", right_x_rest))
	right_y_rest = float(profile.get("right_y_rest", right_y_rest))
	left_x_inverted = bool(profile.get("left_x_inverted", left_x_inverted))
	left_y_inverted = bool(profile.get("left_y_inverted", left_y_inverted))
	right_x_inverted = bool(profile.get("right_x_inverted", right_x_inverted))
	right_y_inverted = bool(profile.get("right_y_inverted", right_y_inverted))
	if throttle_axis >= 0:
		_calibrated_rest[throttle_axis] = float(profile.get("throttle_rest", 0.0))
		_calibrated_peak[throttle_axis] = float(profile.get("throttle_peak", 1.0))
	if clutch_axis >= 0:
		_calibrated_rest[clutch_axis] = float(profile.get("clutch_rest", 0.0))
		_calibrated_peak[clutch_axis] = float(profile.get("clutch_peak", 1.0))


static func _apply_profile_for(pad: int) -> void:
	var guid := Input.get_joy_guid(pad)
	if guid == "":
		guid = "default"
	if guid == _applied_guid:
		return
	_reset_bindings()
	_applied_guid = guid
	if _profiles.has(guid):
		_apply_dict(_profiles[guid])
		_calibrated = true


static func _write_profile(guid: String, pad_name: String) -> void:
	if guid == "":
		guid = "default"
	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH)
	var section := PROFILE_SECTION + guid
	if cfg.has_section(section):
		cfg.erase_section(section)
	var profile := _current_profile()
	for key in profile:
		cfg.set_value(section, key, profile[key])
	cfg.set_value(section, "name", pad_name)
	cfg.set_value("pad", "throttle_axis", throttle_axis)
	cfg.set_value("pad", "clutch_axis", clutch_axis)
	cfg.save(CONFIG_PATH)
	_legacy_throttle_axis = throttle_axis
	_legacy_clutch_axis = clutch_axis


# Kept for the places that only want the saved legacy axes; load_config also updates the legacy defaults the next
# profile reset falls back to.
static var _legacy_throttle_axis := JOY_AXIS_TRIGGER_RIGHT
static var _legacy_clutch_axis := JOY_AXIS_TRIGGER_LEFT
