extends SceneTree

# The firing-interval lesson, played on the player's own bike through the real main scene. What it holds the engine to:
# the LESSONS row's "keep" engine mode leaves that bike alone (the intro would have replaced it with the blank engine), the
# setup cards pass on what the engine does and not on a button, a crank-pin angle counts only once the engine has been revved
# on it, the last listen gives back the angle the bike came with (and will not borrow the rev that ended the card before it),
# and finishing marks only the firing lesson done: the intro's flags stay as they were.
# The flag file and the remembered engine are put back afterwards.
# Run: godot --headless --path . -s tests/integration/game/tutorial_firing_test.gd (exit code 1 on failure)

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
	for i in frames:
		_main._process(1.0 / 60.0)
		if is_instance_valid(_tut):
			_tut._process(1.0 / 60.0)


func _id() -> String:
	return _tut.step_id() if is_instance_valid(_tut) else "gone"


# The Crank pin row, picked the way the player picks it. The panel's change signal is deferred, so the pick has to have a
# real frame or two before it reaches the engine spec — the same frame the rebuild waits for in the game.
func _pick_pin(deg: int) -> void:
	var opt: OptionButton = _main._panel._controls["twin"]
	var picked := false
	for i in opt.item_count:
		if opt.get_item_text(i) == str(deg):
			opt.select(i)
			opt.item_selected.emit(i)
			picked = true
			break
	if not picked:
		check(false, "the Crank pin row offers %d degrees" % deg)
	for i in 3:
		await process_frame
	_main.flush_rebuild()
	_run(6)
	check(roundi(_main.spec.twin_pin_deg) == deg, "the engine is now on %d degrees" % deg)


# Holds the throttle until the rpm passes the mark, then lets go.
func _rev_past(mark: float) -> void:
	_main._touch_throttle = 1.0
	var frames := 0
	while _main._sim.rpm < mark and frames < 1500:
		_run(5)
		frames += 5
	_main._touch_throttle = 0.0


# Lets the engine come back under the mark, or gives up after 15 s.
func _settle_below(mark: float) -> void:
	var frames := 0
	while _main._sim.rpm >= mark and frames < 900:
		_run(5)
		frames += 5


func _init() -> void:
	var had_last := FileAccess.file_exists(LAST)
	var saved_last := FileAccess.get_file_as_string(LAST) if had_last else ""
	Tutorial.FLAG_PATH = "user://tutorial_firing_test.cfg"
	Tutorial.VOICE_ENABLED = false # the subtitles keep the time: this lesson's lines have no recordings yet
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.FLAG_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tutorial_firing_test_builds.cfg"))
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await process_frame
	await process_frame
	var panel = _main._panel
	panel.builds_path = "user://tutorial_firing_test_builds.cfg" # the owner's saved builds are not touched
	var ninja := -1
	for i in 180: # the preset library lands a frame or two after startup
		ninja = panel._preset_ids.find("kawasaki_ninja_300")
		if ninja >= 0:
			break
		await process_frame
	PanelPresets.select_preset(panel, ninja) # the player's own bike, chosen before the lesson: a 180 degree inline twin
	_main.flush_rebuild()
	await process_frame
	await process_frame
	check(_main.spec.cylinders == 2 and String(_main.spec.layout) == "inline", "the lesson's bike is the Ninja 300: %d cylinders, %s" % [_main.spec.cylinders, _main.spec.layout])
	check(roundi(_main.spec.twin_pin_deg) == 180, "and its crank pin came out at %d degrees" % roundi(_main.spec.twin_pin_deg))
	check(not Tutorial.is_done() and not Tutorial.is_offered(), "a fresh player has neither finished nor been offered the intro")
	check(not Tutorial.lesson("firing").is_empty() and String(Tutorial.lesson("firing").get("engine", "")) == "keep", "the LESSONS row for firing asks to keep the engine")

	_main.start_tutorial("firing")
	for i in 12:
		await process_frame
	_tut = _main._tutorial
	check(is_instance_valid(_tut) and _tut._lesson_id == "firing" and _id() == "welcome", "the firing row starts the firing lesson on its own first card (%s)" % _id())
	check(_main.spec.cylinders == 2, "engine mode keep: the bike on screen was not replaced by the blank engine (%d cylinders)" % _main.spec.cylinders)
	check(not Tutorial.is_offered(), "taking a lesson from the menu does not use up the intro's one automatic offer")
	check(_tut._steps.size() == 6, "the lesson is six cards long (%d)" % _tut._steps.size())
	var heard: float = float(Tutorial.PLAY_REV) * float(_main.spec.redline_rpm)
	print("RESULT rev mark a rev must pass on this bike: %.0f rpm of a %.0f redline" % [heard, _main.spec.redline_rpm])

	_run(60)
	check(_id() == "welcome" and not _tut._card.visible, "the welcome is the narrator alone, his words shown as subtitles (%s)" % _tut._sub_label.text.left(44))
	var waited := 0
	while _id() == "welcome" and waited < 2000:
		_run(10)
		waited += 10
	check(_id() == "twin", "and the first card comes by itself when he is done (%s)" % _id())
	check(_tut._target == panel._controls["cyl"] and panel.visible, "the card points at the Cylinders row and opens the Engine page")
	_run(90)
	check(_id() == "idle", "a bike that is already an inline twin passes the setup card (%s)" % _id())
	_run(60)
	check(_id() == "idle" and not _main._sim.running, "the next card waits for a running engine, not for a click (%s)" % _id())
	_main._touch_starter = true
	waited = 0
	while _id() == "idle" and waited < 4000:
		if _main._sim.running and _main._sim.rpm > 0.8 * _main.spec.idle_target_rpm:
			_main._touch_starter = false
		_run(5)
		waited += 5
	_main._touch_starter = false
	check(_id() == "three", "cranking to a settled idle opens the lesson itself (%s, %.0f rpm)" % [_id(), _main._sim.rpm])
	check(_tut._goal.text.contains("none yet"), "the goal counts the angles heard (%s)" % _tut._goal.text)

	await _pick_pin(180)
	_run(30)
	check(_id() == "three" and _tut._goal.text.contains("none yet"), "an angle picked but not revved is not heard (%s)" % _tut._goal.text)
	_rev_past(heard)
	_run(10)
	check(_id() == "three" and _tut._goal.text.begins_with("GOAL   Angles heard: 180 ("), "a rev on the first angle counts it: one of three heard (%s)" % _tut._goal.text)
	_settle_below(heard)
	await _pick_pin(270)
	_rev_past(heard)
	_run(10)
	check(_id() == "three" and _tut._goal.text.begins_with("GOAL   Angles heard: 180, 270 ("), "the second angle counts, and two of three is not the lesson over (%s)" % _tut._goal.text)
	_settle_below(heard)
	await _pick_pin(360)
	_rev_past(heard)
	_run(10)
	check(_id() == "back", "the third angle, revved, passes it (%s, pin %d)" % [_id(), roundi(_main.spec.twin_pin_deg)])
	await _pick_pin(180) # the angle the bike came with, which the last card ended on a rev at
	_settle_below(heard)
	_run(60)
	check(_id() == "back", "settling back onto the found angle is not yet a listen on it (%.0f rpm)" % _main._sim.rpm)
	_rev_past(heard)
	_settle_below(heard)
	_run(30)
	check(_id() == "why", "a fresh rev on the angle the bike came with, and letting go, passes it (%s, pin %d)" % [_id(), roundi(_main.spec.twin_pin_deg)])
	check(absf(_main.spec.twin_pin_deg - 180.0) < 0.5, "the lesson leaves the bike on the crank pin it was found on (%d degrees)" % roundi(_main.spec.twin_pin_deg))
	check(_tut._finish.visible and _tut._text.text.contains("720"), "the why card is a reading card with a Next button (%s)" % _tut._count.text)
	check(not _tut._compare.visible, "and it offers no compare engine: this lesson never replaces the player's own")

	_tut._on_finish()
	await process_frame
	check(Tutorial.lesson_done("firing"), "Next finishes the lesson and ticks it in the flag file")
	check(not Tutorial.is_done() and not Tutorial.lesson_done("intro") and not Tutorial.is_offered(), "and marks only the firing lesson: the intro is still neither done nor offered")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.FLAG_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tutorial_firing_test_builds.cfg"))
	if had_last:
		var f := FileAccess.open(LAST, FileAccess.WRITE)
		f.store_string(saved_last)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LAST))
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)
