extends SceneTree

# Only changes to active controls should save tuning.
# Run: godot --headless --path . -s tests/unit/audio/sound_tuning_panel_test.gd

const SoundTuning := preload("res://scripts/audio/sound_tuning.gd")
const EMPTY := "user://sound_tuning_panel_test_empty.json"

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	SoundTuning.PATH = EMPTY
	if FileAccess.file_exists(EMPTY):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(EMPTY))
	print("isolated: SoundTuning.PATH = %s (exists=%s)" % [SoundTuning.PATH, FileAccess.file_exists(EMPTY)])
	var library = EngineLibrary.get_instance()
	library._library = Presets.PRESETS
	library._ready = true
	var panel := ControlPanel.new()
	root.add_child(panel)
	await process_frame
	check(not panel.sound_changed(), "a panel that has loaded no preset has nothing to save")
	panel._on_preset_selected(panel._preset_ids.find("kawasaki_ninja_300"))
	check(not panel.sound_changed(), "a freshly loaded preset has nothing to save")
	check(not panel._controls.has("exhaust_ir_path") and not panel._controls.has("sound_ir_amount"), "no IR controls")
	check(absf(panel._controls["sound_valvetrain"].value - 1.2) < 1e-6, "the Ninja 300 panel shows its own valvetrain level")
	var spec := EngineSpec.new()
	panel.apply_to(spec)
	panel._controls["sound_intake"].value = 0.5
	check(panel.sound_changed(), "moving a Sound control is a change")
	panel._set_quiet(panel._controls["sound_intake"], 1.0)
	check(not panel.sound_changed(), "putting it back is not")
	panel._on_preset_selected(panel._preset_ids.find("honda_cbr150r_k45r"))
	panel.apply_to(spec)
	check(not panel.sound_changed() and not panel._controls.has("sound_rasp") and not panel._controls.has("sound_tone_low_db"), "no rasp or tone controls")
	if FileAccess.file_exists(EMPTY):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(EMPTY))
	print("RESULT: PASS" if _fails == 0 else "RESULT: FAIL %d" % _fails)
	quit(1 if _fails > 0 else 0)
