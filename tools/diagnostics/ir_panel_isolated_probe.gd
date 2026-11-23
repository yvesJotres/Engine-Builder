extends SceneTree

# The sound-tuning panel assertions from tests/unit/audio/sound_tuning_panel_test.gd, re-run with SoundTuning.PATH pointed at an
# empty file so the owner's saved per-preset tuning in user://sound_tuning.json cannot change the result. That saved tuning is
# allowed to override a preset's own IR, which is correct behaviour in game and a false FAIL in a test that does not isolate it.
# Run: godot --headless --path . -s res://tools/diagnostics/ir_panel_isolated_probe.gd

const IrLibrary := preload("res://scripts/audio/ir_library.gd")
const SoundTuning := preload("res://scripts/audio/sound_tuning.gd")
const EMPTY := "user://ir_panel_isolated_probe_empty.json"
const NINJA := "res://assets/ir/ninja300_fullsystem_ir.wav"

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
	print("library items offered: %d" % IrLibrary.items().size())
	var library = EngineLibrary.get_instance()
	library._library = Presets.PRESETS
	library._ready = true
	var panel := ControlPanel.new()
	root.add_child(panel)
	await process_frame
	check(not panel.sound_changed(), "a panel that has loaded no preset has nothing to save")
	panel._on_preset_selected(panel._preset_ids.find("kawasaki_ninja_300"))
	await process_frame
	check(not panel.sound_changed(), "a freshly loaded preset has nothing to save")
	var picker: OptionButton = panel._controls["exhaust_ir_path"]
	print("picker: item_count=%d selected=%d text='%s'" % [picker.item_count, picker.selected, picker.get_item_text(picker.selected)])
	check(picker.item_count == IrLibrary.items().size(), "the picker holds every library item")
	check(IrLibrary.path_of(picker.get_item_text(picker.selected)) == NINJA, "the Ninja 300 panel shows the Ninja IR")
	check(absf(panel._controls["sound_rasp"].value - 1.0) < 1e-6 and absf(panel._controls["sound_valvetrain"].value - 1.2) < 1e-6, "the Ninja 300 panel shows its own rasp and valvetrain levels")
	var spec := EngineSpec.new()
	panel.apply_to(spec)
	check(spec.exhaust_ir_path == NINJA, "the picker reaches the spec")
	picker.select(0)
	check(panel.sound_changed(), "choosing another IR is a change")
	panel.apply_to(spec)
	check(spec.exhaust_ir_path == "", "Automatic puts the empty path in the spec")
	# an atg subfolder entry round-trips through the panel the same way
	var atg_label := "atg smooth 10"
	var atg_path := IrLibrary.path_of(atg_label)
	panel._select_text(picker, atg_label)
	panel.apply_to(spec)
	check(spec.exhaust_ir_path == atg_path and atg_path == "res://assets/ir/atg/smooth_10.wav", "a subfolder IR reaches the spec: %s" % spec.exhaust_ir_path)
	print("RESULT: %s" % ("PASS" if _fails == 0 else "FAIL %d" % _fails))
	quit(1 if _fails > 0 else 0)
