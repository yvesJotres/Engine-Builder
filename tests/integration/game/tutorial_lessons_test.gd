extends SceneTree

# What surrounds the tutorial's five sections, through the real main scene: the Engine page shows the displacement, the blank engine
# replaces the one on screen (an edited engine is saved as a build first, a failed save stops it), the voice follows pause and the Sound option.
# The flag file and the remembered engine are put back afterwards.
# Run: godot --headless --path . -s tests/integration/game/tutorial_lessons_test.gd (exit code 1 on failure)

const Tutorial := preload("res://scripts/tutorial/tutorial.gd")
const LAST := "user://last_engine.cfg"

var _fails := 0
var _main: Node
var _tut: Node


func check(ok: bool, msg: String) -> void:
	print(("ok   " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1


func _backups(panel) -> Array:
	var config := ConfigFile.new()
	config.load(panel.builds_path)
	return Array(config.get_sections()).filter(func(n: String) -> bool: return n.begins_with("Before tutorial"))


func _saved(panel, build: String, key: String) -> Variant:
	var config := ConfigFile.new()
	config.load(panel.builds_path)
	return config.get_value(build, key, 0.0)


func _init() -> void:
	var had_last := FileAccess.file_exists(LAST)
	var saved_last := FileAccess.get_file_as_string(LAST) if had_last else ""
	Tutorial.FLAG_PATH = "user://tutorial_lessons_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.FLAG_PATH))
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await process_frame
	await process_frame

	# ---- the displacement readout ----
	var panel = _main._panel
	panel._select_category(0)
	_main.start_tutorial()
	for i in 12:
		await process_frame
	_tut = _main._tutorial
	_main.flush_rebuild()
	await process_frame
	await process_frame
	check(panel._displacement_value.text == "149 cc", "the Engine page shows the blank engine's displacement (%s)" % panel._displacement_value.text)
	_tut._end(false)
	await process_frame

	# ---- the blank engine replaces the one on screen: an edited engine is saved first, an untouched one is not, and a failed save stops it ----
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.FLAG_PATH))
	var test_builds := "user://tutorial_lessons_test_builds.cfg"
	panel.builds_path = test_builds
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_builds))
	var ninja: int = panel._preset_ids.find("kawasaki_ninja_300")
	PanelPresets.select_preset(panel, ninja) # a chosen preset, not edited: nothing to save
	_main.flush_rebuild()
	_main.start_tutorial()
	for i in 12:
		await process_frame
	_tut = _main._tutorial
	check(_tut.step_index() == 0 and _backups(panel).is_empty(), "an engine that was only chosen is replaced without a backup, and the tutorial starts at once")
	check(_main.spec.cylinders == 1, "the blank engine is loaded (%d cylinder)" % _main.spec.cylinders)
	_tut._end(false)
	await process_frame
	var cr: SpinBox = panel._controls["cr"]
	cr.value = 13.0
	await process_frame
	await process_frame
	_main.flush_rebuild()
	_main.start_tutorial()
	for i in 12:
		await process_frame
	_tut = _main._tutorial
	var backups := _backups(panel)
	check(_tut.step_index() == 0 and backups.size() == 1, "an engine the player edited is saved as a build first (%s)" % str(backups))
	check(not backups.is_empty() and absf(float(_saved(panel, backups[0], "compression_ratio")) - 13.0) < 0.01, "the backup holds the edited engine (compression 13)")
	check(_main.spec.compression_ratio < 12.0, "and the blank engine replaced it (compression %.1f)" % _main.spec.compression_ratio)
	_tut._go(_tut._steps.find_custom(func(st: Dictionary) -> bool: return st["id"] == "climb")) # the ride's climb
	check(_main.launch_assist, "the pull-away turns the launch assist on")
	_tut._end(false)
	await process_frame
	check(not _main.launch_assist, "skipping the tutorial turns it off again")
	check(Tutorial.is_done(), "skipping marks it done, so the first run does not start it again")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.FLAG_PATH))
	cr.value = 12.5 # a different edit: the same one as the saved backup would count as saved
	await process_frame
	await process_frame
	_main.flush_rebuild()
	panel.builds_path = "user://no_such_folder/builds.cfg" # a save that cannot succeed
	_main.start_tutorial()
	for i in 12:
		await process_frame
	check(not is_instance_valid(_main._tutorial) or _main._tutorial.is_queued_for_deletion(), "when the backup cannot be saved the tutorial does not start")
	check(absf(_main.spec.compression_ratio - 12.5) < 0.01 and not Tutorial.is_done(), "the engine is kept and the tutorial is not marked done (compression %.1f)" % _main.spec.compression_ratio)
	panel.builds_path = test_builds
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_builds))

	# ---- a goal that shows "745 of 745" passes (the card rounds, so the check does too) ----
	_main.start_tutorial()
	for i in 12:
		await process_frame
	_tut = _main._tutorial
	_tut._go(_tut._steps.find_custom(func(st: Dictionary) -> bool: return st["id"] == "bigger"))
	var now_cc: float = Units.displacement_cc(_main.spec.bore_mm, _main.spec.stroke_mm, _main.spec.cylinders)
	_tut._scratch["cc"] = now_cc / 1.25 + 0.3 # the target is 0.3 cc above the engine: the card reads the same number twice
	check(roundi(now_cc) == roundi(1.25 * float(_tut._scratch["cc"])) and now_cc < 1.25 * float(_tut._scratch["cc"]), "(the target is just above the engine's size, and rounds to it)")
	_main._sim.running = true
	for i in 120:
		_tut._process(1.0 / 60.0)
	check(_tut.step_id() != "bigger", "the goal passes when the card shows the same number twice (now on '%s')" % _tut.step_id())
	_tut._end(false)
	await process_frame

	# ---- a player who does nothing is nudged, gently and then plainly, and not while the narrator is speaking ----
	Tutorial.VOICE_ENABLED = false # the subtitles keep the time: a recording would only end in real time
	_main.start_tutorial()
	for i in 12:
		await process_frame
	_tut = _main._tutorial
	_tut._go(_tut._steps.find_custom(func(st: Dictionary) -> bool: return st["id"] == "ignition"))
	_tut._voice_queue = [] # the step's own line is not the point here
	_tut._play_next_voice()
	for i in 60 * 11:
		_tut._process(1.0 / 60.0)
	check(not _tut._sub_label.text.contains("is the ignition"), "no nudge before 12 seconds of nothing")
	for i in 60 * 3:
		_tut._process(1.0 / 60.0)
	check(_tut._sub_label.text.contains("is the ignition"), "after 12 seconds of nothing the narrator nudges (%s)" % _tut._sub_label.text)
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_K
	_tut._input(key) # the player does something: the clock starts again
	check(is_equal_approx(_tut._idle_s, 0.0), "a key press counts as doing something")
	for i in 60 * 14:
		_tut._process(1.0 / 60.0)
	check(_tut._sub_label.text.contains("Or press K"), "a second, plainer nudge follows (%s)" % _tut._sub_label.text)
	for i in 60 * 14:
		_tut._process(1.0 / 60.0)
	var idle_said: String = _tut._sub_label.text
	check(["Are you there?", "Hello?", "Of course, I will wait."].has(idle_said), "a third, teasing line follows (%s)" % idle_said)
	for i in 60 * 40:
		_tut._process(1.0 / 60.0)
	check(_tut._sub_label.text == idle_said and _tut._nudges == 3, "and then no more (%s)" % _tut._sub_label.text)
	_tut._end(false)
	await process_frame
	Tutorial.VOICE_ENABLED = true

	# ---- the clips cut from the recorded lines are there, and the lines that use them say what they say ----
	for clip in ["climb_fall", "keeps_running", "no_reload", "hear_difference"]:
		check(ResourceLoader.exists(Tutorial.VOICE_DIR + clip + ".wav") and Tutorial.VOICE_TEXT.has(clip), "the clip '%s' exists and has its subtitle" % clip)

	# ---- the voice follows pause and the Sound option ----
	_main.start_tutorial()
	for i in 12:
		await process_frame
	_tut = _main._tutorial
	_main._paused = true
	_tut._process(0.016)
	check(_tut._voice.stream_paused, "pausing the game pauses the voice")
	_main._paused = false
	_tut._process(0.016)
	check(not _tut._voice.stream_paused, "resuming resumes it")
	_main._sound_on = false
	_tut._process(0.016)
	check(_tut._voice.stream_paused, "Sound off silences the voice")
	_main._sound_on = true
	_tut._process(0.016)
	check(not _tut._voice.stream_paused, "Sound on brings it back")
	_tut._end(false)
	await process_frame

	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.FLAG_PATH))
	if had_last:
		var f := FileAccess.open(LAST, FileAccess.WRITE)
		f.store_string(saved_last)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LAST))
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)
