extends SceneTree

# Saving the sound tuning follows real changes only: a freshly loaded preset has nothing to save (so building the panel or loading a preset cannot write the defaults
# as tuning), the Ninja 300 panel shows its own IR and sound levels, and moving a Sound control, or the IR picker, is a change.
# SoundTuning.PATH is pointed at an absent empty file first: the owner's saved tuning in user://sound_tuning.json may legitimately
# override a preset's own IR in game, and must not be able to flip this test's verdict (t_88ea5a1d).
# Run: godot --headless --path . -s tests/unit/audio/sound_tuning_panel_test.gd

const IrLibrary := preload("res://scripts/audio/ir_library.gd")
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
	var picker: OptionButton = panel._controls["exhaust_ir_path"]
	check(IrLibrary.path_of(picker.get_item_text(picker.selected)) == "res://assets/ir/ninja300_fullsystem_ir.wav", "the Ninja 300 panel shows the Ninja IR")
	check(absf(panel._controls["sound_rasp"].value - 1.0) < 1e-6 and absf(panel._controls["sound_valvetrain"].value - 1.2) < 1e-6, "the Ninja 300 panel shows its own rasp and valvetrain levels")
	var spec := EngineSpec.new()
	panel.apply_to(spec)
	check(spec.exhaust_ir_path == "res://assets/ir/ninja300_fullsystem_ir.wav", "the picker reaches the spec")
	panel._controls["sound_tone_high_db"].value = 3.0
	check(panel.sound_changed(), "moving a Sound control is a change")
	panel._set_quiet(panel._controls["sound_tone_high_db"], 0.0)
	check(not panel.sound_changed(), "putting it back is not")
	picker.select(0)
	check(panel.sound_changed(), "choosing another IR is a change")
	panel.apply_to(spec)
	check(spec.exhaust_ir_path == "", "Automatic puts the empty path in the spec")
	if FileAccess.file_exists(EMPTY):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(EMPTY))
	print("RESULT: PASS" if _fails == 0 else "RESULT: FAIL %d" % _fails)
	quit(1 if _fails > 0 else 0)
