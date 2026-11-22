extends SceneTree

# The Lessons layer, through the real main scene: the LESSONS table, the pause menu rows (title, minutes, done tick),
# picking a row starts that lesson (and asks first when one is already running), and the intro closing speaks
# more_lesson and points at the Lessons list the clip promises.
# The flag file, the builds file and the remembered engine are put back afterwards.
# The two checks about the recorded clip itself are gated on the clip being on disk: vo_draft is gitignored and
# export-excluded, so a fresh clone or frozen tree prints SKIP lines instead of a red, and asserts exactly as before
# wherever the draft voice exists. No check was removed; nothing here is a regression in a tree without the voice.
# Run: godot --headless --path . -s tests/integration/game/tutorial_menu_test.gd (exit code 1 on failure)

const Tutorial := preload("res://scripts/tutorial/tutorial.gd")
const LAST := "user://last_engine.cfg"
const MORE_LESSON_TEXT := "If you wish to hear more about me, I mean the mechanics, just open the menu and look at lesson. Until next time."
const MORE_LESSON_CLIP := "more_lesson.wav" # the one clip these two checks are about, under Tutorial.VOICE_DIR
const PRIVACY_RULING := "privacy ruling t_037616bc item 5: vo_draft is gitignored + export-excluded, so the draft voice is absent in a fresh clone / frozen tree"

var _fails := 0
var _main: Node
var _tut: Node


func check(ok: bool, msg: String) -> void:
	print(("ok   " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1


# A check this tree cannot answer, said out loud rather than quietly dropped: the coverage stays in the file and runs
# wherever the draft voice exists (the dev tree). Not a verdict and not a regression — the exit code never sees it.
func skip(msg: String) -> void:
	print("SKIP " + msg + " -- " + Tutorial.VOICE_DIR + MORE_LESSON_CLIP + " is not on disk (" + PRIVACY_RULING + ")")


func _row(id: String) -> Button:
	return _main._pause._lesson_buttons[id] as Button


func _init() -> void:
	var had_last := FileAccess.file_exists(LAST)
	var saved_last := FileAccess.get_file_as_string(LAST) if had_last else ""
	Tutorial.FLAG_PATH = "user://tutorial_menu_test.cfg"
	var test_builds := "user://tutorial_menu_test_builds.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.FLAG_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_builds))
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await process_frame
	await process_frame
	_main._panel.builds_path = test_builds # the owner's saved builds are not touched

	# ---- the LESSONS table ----
	check(not Tutorial.LESSONS.is_empty(), "the LESSONS table lists the built lessons (%d rows)" % Tutorial.LESSONS.size())
	for entry in Tutorial.LESSONS:
		var id := String(entry["id"])
		check(Tutorial.lesson(id) == entry, "'%s' is found by its id" % id)
		check(String(entry.get("title", "")) != "" and int(entry.get("minutes", 0)) > 0 and String(entry.get("steps", "")) != "", "'%s' has title, minutes and a steps method" % id)
	# ---- the pause menu rows: title, minutes, tick from the done flag ----
	_main._set_paused(true)
	await process_frame
	check(_main._pause._lesson_buttons.size() == Tutorial.LESSONS.size(), "the pause menu shows one Lessons row per lesson (%d rows)" % _main._pause._lesson_buttons.size())
	for entry in Tutorial.LESSONS:
		var text := _row(String(entry["id"])).text
		check(text.contains(String(entry["title"])) and text.contains("%d min" % int(entry["minutes"])), "the row '%s' reads title and minutes" % text)
	check(not _row("intro").text.contains("✓"), "the intro row has no tick before it is done (%s)" % _row("intro").text)
	Tutorial.mark_done()
	_main._set_paused(false)
	await process_frame
	_main._set_paused(true) # opening the menu re-reads the ticks
	await process_frame
	check(_row("intro").text.contains("✓"), "finishing the tutorial puts a tick on its row (%s)" % _row("intro").text)
	# ---- picking a row starts that lesson ----
	_row("intro").pressed.emit()
	for i in 12:
		await process_frame
	_tut = _main._tutorial
	check(is_instance_valid(_tut) and _tut.step_index() == 0, "picking the Lessons row starts the lesson at its first step")
	check(not _main._pause.visible and not _main._paused, "and the game plays on")
	# ---- the ask before throwing away a running lesson ----
	_row("intro").pressed.emit()
	check(_main._tutorial == _tut and _row("intro").text.contains("tap again"), "the first tap while a lesson runs asks instead of replacing it (%s)" % _row("intro").text)
	_row("intro").pressed.emit()
	for i in 12:
		await process_frame
	check(_main._tutorial != _tut and is_instance_valid(_main._tutorial) and _main._tutorial.step_index() == 0, "the second tap starts it over from the first step")
	_tut = _main._tutorial
	# ---- the intro closing: more_lesson is said, and the card points at this menu ----
	var closing: int = _tut._steps.find_custom(func(st: Dictionary) -> bool: return st["id"] == "closing")
	check(closing >= 0, "the intro has a closing step")
	check(((_tut._steps[closing] as Dictionary).get("voice", []) as Array).has("more_lesson"), "the closing step's voice list ends with more_lesson")
	_tut._go(closing)
	# These two are about the recorded clip, which only the dev tree carries — see the skip() note above.
	var have_more_lesson := ResourceLoader.exists(Tutorial.VOICE_DIR + MORE_LESSON_CLIP)
	if have_more_lesson:
		check(_tut._sub_label.text.contains("open the menu") or _tut._voice.playing, "more_lesson is spoken at the closing, not just printed")
	else:
		skip("more_lesson is spoken at the closing, not just printed")
	check(_tut._text.text.contains("Lessons"), "the closing card points at the Lessons list (%s)" % _tut._text.text.right(70))
	check(String(Tutorial.VOICE_TEXT.get("more_lesson", "")) == MORE_LESSON_TEXT, "the more_lesson subtitle is the recorded words verbatim")
	if have_more_lesson:
		check(ResourceLoader.exists(Tutorial.VOICE_DIR + MORE_LESSON_CLIP) and load(Tutorial.VOICE_DIR + MORE_LESSON_CLIP) is AudioStream, "more_lesson.wav loads (still in vo_draft, the draft-voice policy)")
	else:
		skip("more_lesson.wav loads (still in vo_draft, the draft-voice policy)")
	_tut._end(false)
	await process_frame

	# ---- the firing lesson: a second row, its own flag, and the player's own bike under it ----
	PanelPresets.select_preset(_main._panel, _main._panel._preset_ids.find("kawasaki_ninja_300")) # a bike the player picked, not the tutorial's
	_main.flush_rebuild()
	await process_frame
	check(_main.spec.cylinders == 2, "the Lessons menu is opened on the player's own two-cylinder bike (%d cylinders)" % _main.spec.cylinders)
	_main._set_paused(false)
	await process_frame
	_main._set_paused(true) # opening the menu re-reads the rows, now two of them
	await process_frame
	check(_main._pause._lesson_buttons.has("firing"), "the Lessons list carries a row for the firing lesson")
	var firing_row: Button = _main._pause._lesson_buttons["firing"]
	check(firing_row.text.contains("Firing interval") and firing_row.text.contains("3 min") and not firing_row.text.contains("✓"), "the row reads '%s', with no tick yet" % firing_row.text)
	firing_row.pressed.emit()
	for i in 12:
		await process_frame
	_tut = _main._tutorial
	check(is_instance_valid(_tut) and String(_tut._lesson_id) == "firing" and _tut.step_index() == 0, "picking the firing row starts that lesson at its first step (%s)" % _tut.step_id())
	check(_main.spec.cylinders == 2, "a keep lesson leaves that bike on screen instead of loading the blank engine (%d cylinders)" % _main.spec.cylinders)
	check(not Tutorial.lesson_done("firing"), "the firing lesson has its own done flag, and it is not set yet")
	_tut._end(false, false)
	await process_frame
	Tutorial.mark_lesson_done("firing")
	_main._set_paused(false)
	await process_frame
	_main._set_paused(true)
	await process_frame
	check(firing_row.text.contains("✓") and Tutorial.lesson_done("intro"), "finishing it ticks its own row and leaves the intro's as it was (%s)" % firing_row.text)
	_main._set_paused(false)
	await process_frame

	# ---- cleanup: flags and the remembered engine back as they were ----
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.FLAG_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_builds))
	if had_last:
		var f := FileAccess.open(LAST, FileAccess.WRITE)
		f.store_string(saved_last)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LAST))
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)
