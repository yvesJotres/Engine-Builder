extends SceneTree

# t_4cb693e2: the tutorial on the phone. With _touch=true every string the tutorial can draw on screen — step cards, hints, stall notes,
# spoken subtitles and cue chips — names only the pads and levers that exist (STARTER pad, THROTTLE lever, CLUTCH lever, SHIFT + / SHIFT -,
# BRAKE pad, PAUSE pad, the panel IGNITION and HOLD TO START buttons): no keyboard key, no mouse button, no wheel, and no step asks for an
# input the phone cannot produce (the three mouse-only "Looking around" steps leave the intro; the panel still auto-opens for panel steps).
# Desktop (the real flag false on any PC) must draw the PRE-CHANGE strings byte-identical: the frozen baseline below was captured from
# tutorial.gd before the touch copy landed (A1-A4). The A3 probe shows touch copy reading as subtitles with no audio and the same lines
# still playing their .wav on desktop; the A4 probe shows a screen touch resetting the idle clock and pads at work suppressing nudges.
# No engine work is done and no user file is changed; only the desktop baseline digest proves A2.
# Run: godot --headless --path . -s tests/integration/game/tutorial_touch_copy_test.gd (exit code 1 on failure)

const Tutorial := preload("res://scripts/tutorial/tutorial.gd")

# The frozen desktop baseline, captured pre-change: "lesson|index|step_id|text|hint" (<> = no hint). 102/8321b8673361319f5e045cf6105aec30340521f9a6278d8f21977d0e318b4c57: the
# whole VOICE_TEXT table's digest, so a drifted spoken line fails too.
const BASELINE := [
"intro|0|welcome||<>",
"intro|1|ignition|The ignition is off. Click the IGNITION button at the top of the panel (or press K).|The red IGNITION: OFF button turns green: RUN.",
"intro|2|start|Now click and hold HOLD TO START (or hold J) until the engine fires and idles.|Keep the button held until the engine runs.",
"intro|3|throttle|Task: hold W until the rpm reaches the rev limiter (the red zone), then let go.|Keep W held: the engine needs a few seconds to wind up.",
"intro|4|orbit|Task: go all the way round the bike. Drag with the left mouse button on the bike.|Point at the bike, hold the left button and move the mouse sideways.",
"intro|5|zoom|Task: scroll the mouse wheel over the bike: zoom in on the engine, then out until the whole bike fits.|Scroll up to come closer, down to go back.",
"intro|6|pan|Task: drag with the right mouse button until the rear wheel is in the middle of the screen.|Point at the bike, hold the right button and drag the wheel towards the centre.",
"intro|7|cylinders|Task: hear three cylinder counts. Click + or - on Cylinders, and hold W above 3710 rpm for each.|Change the count, then hold W until the rpm passes the mark: the engine keeps running while it rebuilds.",
"intro|8|bigger|Task: make the engine at least 25% bigger. Raise Bore or Stroke.|Pick Bore or Stroke on the Engine page and raise it.",
"intro|9|first|Task: hold Shift (the clutch) and press Q once to find first gear.|Neutral sits one click below first, so one press of Q from neutral gives first. Keep Shift held.",
"intro|10|pull|Task: hold W, then release Shift to let the clutch out (the game keeps her from stalling). Reach 20 km/h.|Keep W held while you release Shift. On touch, ease the clutch lever out slowly.",
"intro|11|climb|Task: shift up to third gear and reach 60 km/h. Near the red zone: clutch in (Shift), tap E, clutch out.|Keep W held, shift when the rpm is high: clutch in, tap E, clutch out.",
"intro|12|stop|Task: stop. Let go of W and brake with Space. Pull the clutch in (Shift) before the bike stops, and keep it in.|Brake, clutch in before the bike stops, and hold it in until it has stopped.",
"intro|13|neutral|Task: keep Shift held and bring the gear to N. From third that is three presses: Q to second, Q to first, and Q once more clicks into the neutral detent below first.|Neutral sits one click below first: keep Shift held and press Q until the gear in the cue reads N. From first, Q finds it; nothing is below N.",
"intro|14|save|You built it and rode it. Click Builds, type a name, then click Save.|Open Builds, type a name in the box, then click Save. If it asks to replace an older build, answer Yes.",
"intro|15|closing|Your goal: an engine that sounds like the real bike. Pick a real bike such as the Kawasaki Ninja 300 from the engine list, ride it, and compare it with your build. Saved builds are under Builds. And when you want more: open the menu (Esc) and pick a lesson from the Lessons list.|<>",
"firing|0|welcome||<>",
"firing|1|twin|Task: a firing interval needs two cylinders sharing one crank. Set Cylinders to 2 and Layout to inline: the Crank pin row only appears on a twin like that.|Plus and minus beside Cylinders, and Layout a few rows below. On a V engine, put Layout back to inline.",
"firing|2|idle|Task: have her idling. The ignition is K; then click and hold HOLD TO START (or hold J) until the engine runs on its own.|Keep it held until the engine runs by itself, then let go and wait for the idle to settle.",
"firing|3|three|Task: hear three crank-pin angles. Pick 180 on Crank pin and hold W above 3710 rpm, then do the same with 270 and with 360.|Change the angle, then hold W until the rpm passes the mark and let go: the engine keeps running while it rebuilds.",
"firing|4|back|Task: put the Crank pin back to 360 degrees, the angle this bike came with, then rev her once more and let go.|Pick the angle on the Crank pin row, hold W until the rpm passes the mark, then let go and leave it there.",
"firing|5|why|A four-stroke cylinder fires once every two turns of the crank, so a twin has two bangs to place in those 720 degrees, and the Crank pin row is what places them. At 360 they fall one per revolution, evenly, with both pistons rising together. At 180 they come 180 degrees apart and then a gap of 540. At 270 it is 270 and then 450, and that uneven beat is the one the modern parallel twin is known for. Every setting made the same number of explosions: only their spacing changed, and the ear hears spacing as rhythm. This lesson changed your engine: put the angle back yourself, or pick a real bike from the engine list and hear the crank it came with.|<>",
]
const BASELINE_CHIPS := {"throttle": "W", "clutch": "Shift", "gear": "Q: down", "brake": "Space"}
const BASELINE_VOICE_COUNT := 102
const BASELINE_VOICE_SHA := "8321b8673361319f5e045cf6105aec30340521f9a6278d8f21977d0e318b4c57"

# What may never appear in phone-drawn copy: key tokens as whole words, case-sensitive the way key copy writes them (SHIFT ± and the
# rear/front wheel of the bike are the pads and parts, not keys), and the mouse words. A bare "wheel" is the mouse wheel; a bike's wheel
# is always named rear/front wheel.
const BANNED_PHRASES := ["mouse", "scroll", "left button", "right button"]
const BANNED_WORD := "\\b(?:K|J|W|Q|E|Shift|Space|Esc)\\b"

# The camera lines that only exist on desktop: the steps _make_steps drops when _touch, so their voice lines never queue on the phone.
const CAMERA_LINES := ["rotate_view", "zoom_info_1", "pan_info_1", "nudge_orbit_1", "nudge_zoom_1", "nudge_zoom_out_1", "nudge_pan_1", "nudge_pan_2"]

var _fails := 0
var _main: Node


func check(ok: bool, msg: String) -> void:
	print(("ok   " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1


func _banned(text: String) -> Array[String]:
	var hits: Array[String] = []
	var words := RegEx.create_from_string(BANNED_WORD)
	for m in words.search_all(text):
		hits.append(m.get_string())
	var lowered := text.to_lower()
	for phrase in BANNED_PHRASES:
		if lowered.find(phrase) >= 0:
			hits.append(phrase)
	if RegEx.create_from_string("\\bwheel\\b").search(text.replacen("rear wheel", ".").replacen("front wheel", ".")) != null:
		hits.append("wheel")
	return hits


func _clean(text: String, where: String) -> void:
	var hits := _banned(text)
	check(hits.is_empty(), "%s has no key or mouse words %s" % [where, str(hits)])


# The lines a phone run can actually queue on this step: its cards, its cue reactions, its two nudges, plus the praise and idle pool.
func _queueable(steps: Array) -> Array:
	var ids: Array = []
	for s in steps:
		for line in (s.get("voice", []) as Array):
			ids.append(String(line))
		for cue in (s.get("cues", []) as Array):
			for line in (cue["say"] as Array):
				ids.append(String(line))
		var nid := String((s["nudge_id"] as Callable).call()) if s.has("nudge_id") else String(s["id"])
		ids.append("nudge_%s_1" % nid)
		ids.append("nudge_%s_2" % nid)
	for i in Tutorial.PRAISE_LINES:
		ids.append("praise_%d" % [i + 1])
	for i in Tutorial.IDLE_LINES:
		ids.append("idle_%d" % [i + 1])
	return ids


# The words _play_next_voice would show for a line on this machine, without playing audio for it.
func _spoken(tut: Node, line: String) -> String:
	var touch_copy := bool(tut._touch) and Tutorial.TOUCH_VOICE_TEXT.has(line)
	return String(Tutorial.TOUCH_VOICE_TEXT[line]) if touch_copy else String(Tutorial.VOICE_TEXT.get(line, ""))


func _voice_node(tut: Node) -> void:
	tut._voice = AudioStreamPlayer.new()
	tut.add_child(tut._voice)


# Boots main on the blank engine so every built string (the %d rpm figures, the crank-pin branch of the firing card) is deterministic.
func _boot() -> Node:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 30: # the preset library lands a frame or two after startup
		await process_frame
	var index: int = main._panel._preset_ids.find("new_engine")
	if index >= 0:
		PanelPresets.select_preset(main._panel, index)
	main.flush_rebuild()
	await process_frame
	return main


func _init() -> void:
	Tutorial.FLAG_PATH = "user://tutorial_touch_copy_test.cfg" # nothing in this test starts the tutorial itself, so the real flag is never spent
	_main = await _boot()

	# ---------- the phone ----------
	var ptut: Node = Tutorial.new()
	ptut._main = _main
	ptut._touch = true
	root.add_child(ptut)
	ptut._build_ui() # the cue is built from the touch labels here
	_voice_node(ptut)
	var intro: Array = ptut._make_steps()
	var firing: Array = ptut._make_firing_steps()
	var ids: Array = intro.map(func(s: Dictionary) -> String: return String(s["id"]))
	check(intro.size() == 13, "A1 the phone intro is %d steps (17 desktop minus the 3 mouse-only camera steps)" % intro.size())
	check(firing.size() == 6, "A1 the firing lesson is 6 steps on the phone too")
	for dropped in ["orbit", "zoom", "pan"]:
		check(not ids.has(dropped), "A1 the phone intro drops the uncompletable %s step" % dropped)
	for s in intro + firing:
		_clean(ptut._step_text(s), "A1 card text of %s" % String(s["id"]))
		if s.has("hint"):
			_clean(ptut._step_hint(s), "A1 hint of %s" % String(s["id"]))
	_clean(ptut._stall_restart_note(), "A1 stall note (restart)")
	_clean(ptut._stall_stop_note(), "A1 stall note (stop)")
	_clean(ptut._stopped_note(), "A1 needs_engine note")
	for key in ptut._cue_chips:
		_clean((ptut._cue_chips[key] as Label).text, "A1 cue chip %s" % String(key))
	for line in _queueable(intro + firing):
		if String(_spoken(ptut, line)) == "":
			continue
		_clean(_spoken(ptut, line), "A1 subtitle of %s" % String(line))
	# A1 sweep for anything missed: every VOICE_TEXT line that names a key or the mouse must be either overridden for touch or belong
	# to the omitted camera steps. A new keyboard line with neither treatment fails here.
	for line in Tutorial.VOICE_TEXT.keys():
		if not _banned(String(Tutorial.VOICE_TEXT[line])).is_empty():
			var covered := Tutorial.TOUCH_VOICE_TEXT.has(line) or CAMERA_LINES.has(line)
			check(covered, "A1 spoken line %s naming a key/mouse has a touch override or an omitted step" % String(line))

	# A3 probe: the overridden lines read as subtitles with no audio on the phone...
	for line in Tutorial.TOUCH_VOICE_TEXT.keys():
		ptut._voice_done = false
		ptut._voice_queue = [String(line)]
		ptut._play_next_voice()
		check(not bool(ptut._sub_audio), "A3 touch reads %s with _sub_audio=false" % String(line))
		check(ptut._sub_label.text == String(Tutorial.TOUCH_VOICE_TEXT[line]), "A3 touch subtitle of %s is the touch copy" % String(line))
		print("PROBE A3 touch %s sub_audio=%s text=%s" % [String(line), str(ptut._sub_audio), JSON.stringify(String(ptut._sub_label.text))])
	# ...and the key-free recorded lines still play their .wav on the phone (decision 4: no new recordings anywhere).
	for line in ["hold_starter", "ignition_info_1", "ignition_info_2", "line_1_1", "line_1_2"]:
		ptut._voice_done = false
		ptut._voice_queue = [String(line)]
		ptut._play_next_voice()
		check(bool(ptut._sub_audio), "A3 touch still plays the recording of %s" % String(line))

	# A4 probe: a screen touch counts as work; pads held open count as work too.
	ptut._idle_s = 5.0
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	ptut._input(tap)
	check(ptut._idle_s == 0.0, "A4 InputEventScreenTouch pressed resets _idle_s")
	ptut._idle_s = 5.0
	var lift := InputEventScreenTouch.new()
	lift.pressed = false
	ptut._input(lift)
	check(ptut._idle_s == 5.0, "A4 a lifted finger alone does not claim work")
	for which in ["_touch_throttle", "_touch_clutch"]:
		_main.set(which, 0.5)
		check(ptut._touch_at_work(), "A4 an active %s counts as work" % which)
		_main.set(which, 0.0)
	_main._touch_brake = true
	check(ptut._touch_at_work(), "A4 a held BRAKE pad counts as work")
	_main._touch_brake = false
	_main._touch_starter = true
	check(ptut._touch_at_work(), "A4 a held STARTER pad counts as work")
	_main._touch_starter = false
	check(not ptut._touch_at_work(), "A4 no pad held is not work")
	# a nudge must not fire while the throttle lever is open at work, and must fire on the same step once no pad is held
	ptut._voice_done = true
	ptut._idle_s = 0.0
	ptut._nudges = 0
	ptut._last_goal = ""
	_main._touch_throttle = 1.0
	var st: Dictionary = intro[3] # throttle step
	for i in 80:
		ptut._nudge_if_idle(st, 0.5) # 40 simulated seconds, longer than any nudge timer on this card
	check(int(ptut._nudges) == 0 and ptut._idle_s < 1.0, "A4 open pads hold off the idle nudge (nudges=%d, idle_s=%f)" % [int(ptut._nudges), ptut._idle_s])
	print("PROBE A4 pads held: nudges=%d idle_s=%f queue=%s" % [int(ptut._nudges), ptut._idle_s, str(ptut._voice_queue)])
	_main._touch_throttle = 0.0
	for i in 80:
		ptut._nudge_if_idle(st, 0.5)
	check(int(ptut._nudges) > 0, "A4 with nothing held the nudge still comes (nudges=%d)" % int(ptut._nudges))
	check(str(ptut._voice_queue) == "[]" and not bool(ptut._sub_audio) and ptut._sub_label.text == String(Tutorial.TOUCH_VOICE_TEXT["nudge_throttle_1"]),
		"A3+A4 the fired phone nudge is read as a touch subtitle, not played")
	print("PROBE A4 idle nudging: nudges=%d subtitle=%s sub_audio=%s" % [int(ptut._nudges), JSON.stringify(String(ptut._sub_label.text)), str(ptut._sub_audio)])

	# ---------- the desktop ----------
	var dtut: Node = Tutorial.new()
	dtut._main = _main
	dtut._touch = false # what DisplayServer.is_touchscreen_available() and OS.has_feature("android") give on any PC
	root.add_child(dtut)
	dtut._build_ui()
	_voice_node(dtut)
	var dtext := ""
	var dnames := Tutorial.VOICE_TEXT.keys()
	dnames.sort()
	for name in dnames:
		dtext += "%s=%s\n" % [String(name), String(dtut.VOICE_TEXT[name])]
	var sha := HashingContext.new()
	sha.start(HashingContext.HASH_SHA256)
	sha.update(dtext.to_utf8_buffer())
	check(dnames.size() == BASELINE_VOICE_COUNT, "A2 VOICE_TEXT still holds %d lines" % BASELINE_VOICE_COUNT)
	check(sha.finish().hex_encode() == BASELINE_VOICE_SHA, "A2 the whole spoken script hashes unchanged (%s)" % BASELINE_VOICE_SHA.substr(0, 12))
	var dintro: Array = dtut._make_steps()
	var dfiring: Array = dtut._make_firing_steps()
	for entry in BASELINE:
		var parts := String(entry).split("|", true, 4)
		var lesson: Array = dintro if parts[0] == "intro" else dfiring
		var i := int(parts[1])
		var s: Dictionary = lesson[i]
		var want_hint := String(parts[4])
		check(String(s["id"]) == parts[2], "A2 %s step %d is still %s" % [parts[0], i, parts[2]])
		check(dtut._step_text(s) == parts[3], "A2 %s card text of %s is byte-identical" % [parts[0], parts[2]])
		var got_hint := String(s["hint"]) if s.has("hint") else "<>"
		check(got_hint == want_hint, "A2 %s hint of %s is byte-identical" % [parts[0], parts[2]])
	check(dintro.size() == 16, "A2 the desktop intro keeps its 16 steps, the camera steps included (%d)" % dintro.size())
	check(dfiring.size() == 6, "A2 the desktop firing lesson keeps its 6 steps")
	for key in BASELINE_CHIPS:
		check((dtut._cue_chips[key] as Label).text == String(BASELINE_CHIPS[key]), "A2 desktop cue chip %s still reads %s" % [String(key), String(BASELINE_CHIPS[key])])
	# A3 desktop half: every overridden line still loads and plays its .wav here
	for line in Tutorial.TOUCH_VOICE_TEXT.keys():
		dtut._voice_done = false
		dtut._voice_queue = [String(line)]
		dtut._play_next_voice()
		check(bool(dtut._sub_audio), "A3 desktop still plays the recording of %s" % String(line))
		check(dtut._sub_label.text == String(Tutorial.VOICE_TEXT[line]), "A3 desktop subtitle of %s is the recorded script" % String(line))
		print("PROBE A3 desktop %s sub_audio=%s text=%s" % [String(line), str(dtut._sub_audio), JSON.stringify(String(dtut._sub_label.text))])
	# the desktop note strings are the frozen pre-change ones (they are not in BASELINE: they are code strings)
	check(dtut._stall_restart_note() == "It stalled. Pull the clutch in (Shift), hold J to restart, then hold W and ease the clutch out.", "A2 desktop stall note unchanged")
	check(dtut._stall_stop_note() == "It stalled: pull the clutch in before the bike stops. Hold J to start again and carry on.", "A2 desktop stop note unchanged")
	check(dtut._stopped_note() == "The engine has stopped. Turn the ignition on (K), then hold J to start it.", "A2 desktop needs_engine note unchanged")

	print("RESULT tutorial_touch_copy: %d checks failed" % _fails)
	quit(1 if _fails > 0 else 0)
