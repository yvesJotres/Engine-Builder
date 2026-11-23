extends SceneTree

# Plays the first-run tutorial through the real main scene, the way a player would: orbit, zoom and slide the camera, crank, blip, raise the cylinders live, make the
# engine bigger, ride away in first gear, save a build, finish. Each step must advance on what the engine does, not before, and the engine must
# keep running through the live cylinder changes. The flag file and the remembered engine are put back afterwards.
# Run: godot --headless --path . -s tests/integration/game/tutorial_flow_test.gd (exit code 1 on failure)
#
# t_34481bf0: main is IN the tree (input, layout, _ready all need it), which used to let Godot's
# idle loop call _main._process(real_delta) on every `await process_frame` ON TOP of the manual
# 1/60 calls in _run — two clocks driving one sim. The real-delta ticks land on whatever the
# wall clock took (measured 2x-frame deltas on quiet awaits, unbounded after heavy sync frames
# like flush_rebuild) and hit hardest right at the N->first engagement transient, where the
# physics team's capped exhaust bin walk saw its absurd-dphi input (reports/tutorial_freeze_diag/
# HANDOFF.md, double_step_probe verdict). set_process(false) kills ONLY the automatic callback;
# the explicit _main._process(1/60) calls in _run still run, so the sim advances on exactly one
# clean clock. Same for the tutorial node: its subtitles are driven by _run, not the wall clock.

const Tutorial := preload("res://scripts/tutorial/tutorial.gd")
const LAST := "user://last_engine.cfg"

var _fails := 0
var _main: Node
var _tut: Node


func check(ok: bool, msg: String) -> void:
	print(("ok   " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1


func _run(frames: int) -> void:
	# t_34481bf0 guard: if the idle loop drives main or the tutorial again, two clocks feed one sim
	if _main.is_processing() or (is_instance_valid(_tut) and _tut.is_processing()):
		check(false, "the idle loop is driving main or the tutorial: _run must be the only clock")
		return
	for i in frames:
		_main._process(1.0 / 60.0)
		if is_instance_valid(_tut):
			_tut._process(1.0 / 60.0)


func _id() -> String:
	return _tut.step_id() if is_instance_valid(_tut) else "gone"


# Holds the throttle open until the rpm gets there (or 1500 frames pass).
func _rev_until(rpm: float) -> void:
	_main._touch_throttle = 1.0
	var frames := 0
	while _main._sim.rpm < rpm and frames < 1500:
		_run(5)
		frames += 5


func _step() -> int:
	return _tut.step_index() if is_instance_valid(_tut) else 99


func _pick_up(key: String, delta: float) -> void:
	var box: SpinBox = _main._panel._controls[key]
	box.value = box.value + delta
	await process_frame
	await process_frame
	_main.flush_rebuild()


func _init() -> void:
	var had_last := FileAccess.file_exists(LAST)
	var saved_last := FileAccess.get_file_as_string(LAST) if had_last else ""
	var had_builds := FileAccess.file_exists("user://engine_builds.cfg")
	Tutorial.FLAG_PATH = "user://tutorial_done_test.cfg"
	Tutorial.VOICE_ENABLED = OS.get_environment("VOICE") != "" # off: the subtitles keep the time, so the test does not wait for a recording to play
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.FLAG_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tutorial_test_builds.cfg"))
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await process_frame
	await process_frame
	# t_34481bf0: _run below is the only clock, so stop the idle-loop double-step. It must come AFTER these
	# frames: main enables its own _process one frame after add_child (probe: is_processing() is false right
	# after add_child and true one frame later), so an earlier set_process(false) is a silent no-op.
	_main.set_process(false)
	_main._panel.builds_path = "user://tutorial_test_builds.cfg" # the owner's saved builds are not touched
	check(not Tutorial.is_done(), "a fresh player has not finished the tutorial")
	check(get_root().get_tree().current_scene != _main, "a test that adds main to the tree does not auto-start the tutorial")
	_main.start_tutorial()
	# t_34481bf0: the tutorial node is created here, so its automatic callback is switched off at
	# once — a later fetch-time disable would leave the create->fetch await window running it on
	# the wall clock while _run drives it at 1/60 (the harness double-step, see header).
	if is_instance_valid(_main._tutorial):
		_main._tutorial.set_process(false)
	for i in 12:
		await process_frame
	_tut = _main._tutorial
	check(not _main.is_processing(), "one clock: the idle loop does not drive main")
	check(is_instance_valid(_tut) and not _tut.is_processing(), "one clock: the idle loop does not drive the tutorial")
	check(is_instance_valid(_tut) and _id() == "welcome", "the tutorial starts on the welcome card")
	check(_main.spec.cylinders == 1, "it loaded the blank engine (one cylinder): %d cylinders" % _main.spec.cylinders)
	check(not _main._sim.running, "the bike starts with the engine off")
	var has_voice := ResourceLoader.exists(Tutorial.VOICE_DIR + "line_1.wav")
	check(not has_voice or not Tutorial.VOICE_ENABLED or _tut._voice.stream != null, "when the draft voice lines are present, step 1 starts speaking (present: %s)" % has_voice)

	check(_id() == "welcome" and not _tut._card.visible, "the welcome is the narrator alone: there is no card")
	check(_tut._sub_panel.visible and _tut._sub_label.text.contains("Welcome to Engine Builder"), "his words are shown as subtitles (%s)" % _tut._sub_label.text)
	_run(100)
	check(_id() == "welcome", "the welcome lasts while he speaks")
	_run(400)
	check(_id() == "ignition" and _tut._card.visible, "and the ignition task comes by itself when he is done (%s)" % _id())
	_run(60)
	check(_tut._sub_panel.visible and (_tut._sub_label.text.contains("ignition") or _tut._sub_label.text.contains("red button")), "each lesson's narration is shown as subtitles too, with or without the recording (%s)" % _tut._sub_label.text.left(40))

	# ---- start ----
	check(not _main._ignition, "the ignition starts switched off")
	check(_tut._target == _main._panel._kill_button, "the IGNITION button is the outlined target")
	_run(60)
	check(_id() == "ignition", "the ignition step waits for the player")
	_main._panel._kill_button.button_pressed = false # click IGNITION
	_run(90)
	check(_id() == "start" and _main._ignition and _tut._target == _main._panel._starter_button, "switching the ignition on advances to the starter button (%s)" % _id())
	check(_tut._text.text.contains("HOLD TO START") and _tut._text.text.contains("J"), "the starter card names the button and the key")
	_run(120)
	check(_id() == "start", "starting does not advance before the engine runs")
	check(not _tut._note.visible, "no stuck hint in the first seconds")
	_main._touch_starter = true
	var cranked := 0
	while _id() == "start" and cranked < 2500:
		_run(1)
		cranked += 1
		if cranked == 700:
			_main._touch_starter = false # let go: it keeps running, and idles
	_main._touch_starter = false
	check(_id() == "throttle", "cranking and idling advances to the throttle task (%s, %.0f rpm)" % [_id(), _main._sim.rpm])
	check(_tut._sub_label.text in ["Well played.", "A fine move.", "Very good.", "Just so."], "starting the engine, a hard step, is answered with a line of praise (%s)" % _tut._sub_label.text)
	check(_tut._cue.visible and _tut._cue_cols["throttle"].visible and not _tut._cue_cols["clutch"].visible, "the throttle cue shows, the clutch does not")
	check(_tut._target == _tut._cue_cols["throttle"], "the throttle cue is the pulsing target")

	# ---- throttle: the rev limiter ----
	var redline: float = _main.spec.redline_rpm
	_run(240)
	check(_id() == "throttle", "the throttle task waits")
	_main._touch_throttle = 0.2
	_run(30)
	check(_tut._cue_bars["throttle"].value > 0.1, "the cue's throttle bar follows the throttle (%.2f)" % _tut._cue_bars["throttle"].value)
	_run(60)
	check(_id() == "throttle", "the throttle task waits for the limiter")
	_rev_until(0.94 * redline)
	_main._touch_throttle = 0.0
	_run(900)
	check(_id() == "orbit", "revving to the limiter and letting go passes it (%s, %.0f rpm)" % [_id(), _main._sim.rpm])
	check(not _tut._cue.visible, "the cue hides on steps that do not name it")

	# ---- the mouse tasks ----
	var orbit = _main._orbit
	_run(60)
	check(_id() == "orbit" and _tut._goal.visible and _tut._goal.text.contains("of 270"), "going round the bike is a goal with a live count (%s)" % _tut._goal.text)
	orbit.yaw += 1.0
	_run(5)
	check(_id() == "orbit", "a small turn is not enough")
	for i in 4:
		orbit.yaw += 1.5
		_run(2)
	check(_id() == "zoom", "270 degrees round the bike passes it (%s)" % _id())
	check(not (_tut._sub_label.text in ["Well played.", "A fine move.", "Very good.", "Just so."]), "an easy task is not praised: the next lesson's line comes straight away (%s)" % _tut._sub_label.text.left(30))
	var d0: float = orbit.distance
	orbit.distance = d0 * 0.5
	await process_frame
	_run(3)
	check(_id() == "zoom", "zooming in alone is not enough: the whole bike has to come back into view")
	check(_tut._sub_label.text == "Very well.", "zooming in is answered at once: 'Very well.' (%s)" % _tut._sub_label.text)
	_run(150)
	check(_tut._sub_label.text.contains("zoom out"), "and followed by the next part: 'Now zoom out...' (%s)" % _tut._sub_label.text)
	var tries := 0
	while _id() == "zoom" and tries < 60:
		orbit.distance *= 1.08
		await process_frame
		_run(2)
		tries += 1
	check(_id() == "pan", "zooming out until the whole bike fits passes it (distance %.1f from %.1f, %d tries)" % [orbit.distance, d0, tries])
	check(_tut._goal.text.contains("centre"), "the pan task shows how far the wheel is from the centre (%s)" % _tut._goal.text)
	orbit.target = _main._drivetrain.to_global(_main._drivetrain.rear_axle)
	await process_frame
	await process_frame
	_run(3)
	check(_id() == "cylinders", "the rear wheel in the middle of the screen passes it (%s)" % _id())

	# ---- cylinders: three counts ----
	await process_frame
	await process_frame
	_run(2)
	check(_main._panel.visible and _tut._card.position.x >= _main._panel.screen_rect().end.x, "the card sits beside the panel, clear of it (card x %.0f, panel right %.0f)" % [_tut._card.position.x, _main._panel.screen_rect().end.x])
	_main._set_setup_open(false) # the player closes the panel the step needs
	_run(150)
	await process_frame
	await process_frame
	_run(2)
	check(_main._panel.visible, "closing the panel mid-step brings it back after a moment")
	_run(60 * 21)
	check(_tut._note.visible and _tut._note.text.contains("Change the count"), "after 20 s on a step its stuck hint appears")
	var play := 0.35 * redline
	_rev_until(play)
	_main._touch_throttle = 0.0
	check(_id() == "cylinders", "one cylinder count heard is not enough (%s)" % _tut._goal.text)
	_run(300)
	await _pick_up("cyl", 1)
	_run(240)
	check(_main._sim.cylinders.size() == 2 and _main._sim.running, "2 cylinders run live after the change (%d cylinders, running %s)" % [_main._sim.cylinders.size(), _main._sim.running])
	_rev_until(play)
	_main._touch_throttle = 0.0
	check(_id() == "cylinders", "two counts heard is not enough (%s)" % _tut._goal.text)
	_run(300)
	await _pick_up("cyl", 1)
	_run(240)
	_rev_until(play)
	_main._touch_throttle = 0.0
	_run(10)
	check(_id() == "bigger", "a third count, revved, passes it (%s)" % _id())

	# ---- bigger: 25% ----
	await _pick_up("bore", 1.0)
	_run(60)
	check(_id() == "bigger" and _tut._goal.text.contains("need"), "a 1 mm bore change is not 25 percent bigger (%s)" % _tut._goal.text)
	await _pick_up("bore", 8.0)
	_run(120)
	check(_id() == "first", "a bore that makes it 25 percent bigger advances to the riding section (%s)" % _id())

	# ---- ride: first gear, pull away, up through the gears, stop ----
	check(_id() == "first" and _tut._cue_cols["clutch"].visible and _tut._cue_cols["gear"].visible and _tut._target == _tut._cue_cols["gear"], "the first-gear task shows the clutch and gear cues, the gear one pulses (%s)" % _id())
	_main._touch_clutch = 1.0
	_run(30)
	check(_tut._cue_bars["clutch"].value > 0.9, "the clutch bar follows the lever (%.2f)" % _tut._cue_bars["clutch"].value)
	_main._panel.toggle_kill() # a lesson that needs the engine says so when it has stopped
	_run(900)
	check(_id() == "first" and _tut._note.visible and _tut._note.text.contains("engine has stopped"), "a stopped engine is named on a step that needs it running (%s)" % _tut._note.text)
	_main._panel.toggle_kill()
	_main._touch_starter = true
	_run(500)
	_main._touch_starter = false
	_run(60)
	check(_main._sim.running and not _tut._note.text.contains("stopped"), "starting it again clears the note")
	_main._shift(false) # neutral -> first
	_run(90)
	check(_main._sim.gear.gear == 1, "shifting down from neutral selects first gear (gear %d)" % _main._sim.gear.gear)
	check(_id() == "pull" and _main.launch_assist and _tut._count.text.contains("Riding"), "first gear advances to the pull away, with the launch assist on (%s)" % _id())
	_main._panel.toggle_kill() # a stalled engine: the card says so in its own line, and the line goes when the engine runs again
	_run(900)
	check(_tut._note.visible and _tut._note.text.contains("stalled"), "a stall puts its own message under the card text")
	_main._panel.toggle_kill()
	_main._touch_starter = true
	_run(500)
	_main._touch_starter = false
	_run(60)
	check(_main._sim.running and not _tut._note.text.contains("stalled"), "starting again clears it")
	for i in 150: # the lever comes out over 2.5 s, throttle open
		_main._touch_clutch = 1.0 - float(i) / 150.0
		_main._touch_throttle = 1.0
		_run(1)
	_main._touch_clutch = 0.0
	var frames := 0
	while _id() == "pull" and frames < 3000:
		_run(10)
		frames += 10
	check(_id() == "climb", "reaching 20 km/h in first gear passes the pull away (%s, %.0f km/h)" % [_id(), _main._sim.speed * 3.6])
	check(_tut._text.text.contains("third gear") and _tut._goal.text.contains("60"), "the climb names its goal: third gear, 60 km/h (%s)" % _tut._goal.text)
	var since_shift := 0
	while _id() == "climb" and frames < 12000:
		since_shift += 10
		if _main._sim.gear.gear < 3 and _main._sim.rpm > 0.7 * redline and since_shift > 80 and _main._sim.speed * 3.6 > 4.0:
			_main._touch_clutch = 1.0
			_run(20)
			_main._shift(true)
			_run(50)
			_main._touch_clutch = 0.0
			since_shift = 0
		_run(10)
		frames += 10
	check(_id() == "stop", "reaching third gear at 60 km/h passes the climb (%s, gear %d, %.0f km/h)" % [_id(), _main._sim.gear.gear, _main._sim.speed * 3.6])
	check(not _main.launch_assist and _tut._cue_cols["brake"].visible and _tut._cue_cols["clutch"].visible, "the assist is off and the brake cue shows")
	check(_tut._text.text.contains("clutch") and _tut._goal.text.contains("clutch"), "the stop task is about the clutch at a standstill (%s)" % _tut._goal.text)
	# brake, and clutch in as the bike slows, kept in until it has stopped
	_main._touch_throttle = 0.0
	_main._touch_brake = true
	frames = 0
	while _id() == "stop" and frames < 6000:
		var kmh: float = _main._sim.speed * 3.6
		if kmh < 30.0:
			_main._touch_clutch = 1.0
		_run(10)
		frames += 10
	_main._touch_brake = false
	check(_id() == "neutral", "stopping with the clutch in and the engine running passes it to the return-to-neutral cue (%s, %.1f km/h, running %s)" % [_id(), _main._sim.speed * 3.6, _main._sim.running])
	# the ride's tail: the clutch stays in, the brake holds the stop, and Q walks the box down the street drum:
	# third, second, first, and one more click into the neutral detent below first.
	_main._touch_brake = true
	_run(60)
	check(_main._sim.gear.gear == 3 and _main._sim.speed < 0.5, "the cue opens in third at a standstill, where its line would be a lie (gear %d, %.2f m/s)" % [_main._sim.gear.gear, _main._sim.speed])
	_main._shift(false) # third -> second
	_run(30)
	check(_main._sim.gear.gear == 2 and _id() == "neutral", "one press of Q from third gives second and the step is not done yet (gear %d, %s)" % [_main._sim.gear.gear, _id()])
	check(_tut._sub_label.text != Tutorial.VOICE_TEXT["neutral"], "second gear does not get the once-more line: from here one Q is first, not N (%s)" % _tut._sub_label.text)
	_main._shift(false) # second -> first
	_run(30)
	check(_main._sim.gear.gear == 1 and _id() == "neutral", "one press of Q from second gives first and the step is still not done (gear %d, %s)" % [_main._sim.gear.gear, _id()])
	check(_tut._sub_label.text == Tutorial.VOICE_TEXT["neutral"], "the cue speaks the neutral line verbatim once it is true (%s)" % _tut._sub_label.text)
	_main._shift(false) # first, stopped, clutch in -> the detent below first is neutral
	_run(150)
	check(_main._sim.gear.gear == 0, "pressing Q once more from first at a standstill puts the box into neutral (gear %d)" % _main._sim.gear.gear)
	check(_id() == "save", "the gear reading N for a second passes the cue (%s)" % _id())
	_main._touch_brake = false
	_main._touch_clutch = 0.0

	# ---- save ----
	check(_tut._target != null and _tut._target is Button and (_tut._target as Button).text == "Builds", "the save step outlines the Builds button")
	_main._panel._build_name.text = "Tutorial test engine"
	PanelBuilds.save_build(_main._panel)
	await process_frame
	_run(10)
	check(_id() == "closing", "saving a build advances to the closing card (%s, status '%s')" % [_id(), _main._panel._build_status.text])
	check(_tut._count.text.contains("Keep it"), "saving and the closing card are a section of their own (%s)" % _tut._count.text)

	check(_tut._compare.visible and _tut._compare.text.contains("Ninja"), "the closing card offers the real bike to compare with")
	_tut._compare.pressed.emit() # ends the tutorial like Finish, and hands over the real bike
	await process_frame
	check(Tutorial.is_done(), "finishing sets the done flag")
	check(_main._panel._preset_button.selected == _main._panel._preset_ids.find("kawasaki_ninja_300"), "the compare button loads the Ninja 300")
	check(not is_instance_valid(_tut) or _tut.is_queued_for_deletion(), "the tutorial removes itself")

	_main.start_tutorial() # replay from the pause menu
	for i in 12:
		await process_frame
	var again: Node = _main._tutorial
	check(is_instance_valid(again) and again.step_index() == 0, "it can be replayed")
	again._end(false)
	await process_frame

	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.FLAG_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tutorial_test_builds.cfg"))
	if had_last:
		var f := FileAccess.open(LAST, FileAccess.WRITE)
		f.store_string(saved_last)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LAST))
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)
