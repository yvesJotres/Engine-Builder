extends SceneTree

# A/B re-derivation for t_88ea5a1d: the sound_tuning_panel_test assertions run twice on the current tree —
# phase A with SoundTuning.PATH pointed at a SYNTHETIC owner-state file (a fresh file holding the exact
# kawasaki_ninja_300 IR pin from the card evidence), phase B with PATH pointed at an absent empty file.
# The real user://sound_tuning.json is never opened for write; its size and mtime are printed around the run.
# Expected: A fails exactly the 2 IR checks, B passes. Exit 0 only when that demonstration holds.
# Run: godot --headless --path . -s res://tools/diagnostics/probe_panel_tuning_ab_t_88ea5a1d.gd

const IrLibrary := preload("res://scripts/audio/ir_library.gd")
const SoundTuning := preload("res://scripts/audio/sound_tuning.gd")
const SYNTH := "user://t_88ea5a1d_synth_owner.json"
const EMPTY := "user://t_88ea5a1d_empty.json"
const OWNER := "user://sound_tuning.json"
const NINJA := "res://assets/ir/ninja300_fullsystem_ir.wav"
const PIN := "res://assets/ir/ninja300_pipe_model_ir.wav"

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _remove_if(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


# The exact assertion sequence of tests/unit/audio/sound_tuning_panel_test.gd, on a fresh panel.
func run_phase(tag: String) -> int:
	_fails = 0
	var panel := ControlPanel.new()
	root.add_child(panel)
	await process_frame
	check(not panel.sound_changed(), "a panel that has loaded no preset has nothing to save")
	panel._on_preset_selected(panel._preset_ids.find("kawasaki_ninja_300"))
	check(not panel.sound_changed(), "a freshly loaded preset has nothing to save")
	var picker: OptionButton = panel._controls["exhaust_ir_path"]
	print("%s picker: item_count=%d selected=%d text='%s'" % [tag, picker.item_count, picker.selected, picker.get_item_text(picker.selected)])
	check(IrLibrary.path_of(picker.get_item_text(picker.selected)) == NINJA, "the Ninja 300 panel shows the Ninja IR")
	check(absf(panel._controls["sound_rasp"].value - 1.0) < 1e-6 and absf(panel._controls["sound_valvetrain"].value - 1.2) < 1e-6, "the Ninja 300 panel shows its own rasp and valvetrain levels")
	var spec := EngineSpec.new()
	panel.apply_to(spec)
	check(spec.exhaust_ir_path == NINJA, "the picker reaches the spec")
	panel._controls["sound_tone_high_db"].value = 3.0
	check(panel.sound_changed(), "moving a Sound control is a change")
	panel._set_quiet(panel._controls["sound_tone_high_db"], 0.0)
	check(not panel.sound_changed(), "putting it back is not")
	picker.select(0)
	check(panel.sound_changed(), "choosing another IR is a change")
	panel.apply_to(spec)
	check(spec.exhaust_ir_path == "", "Automatic puts the empty path in the spec")
	root.remove_child(panel)
	panel.free()
	return _fails


func _init() -> void:
	await process_frame
	print("owner file before: exists=%s size=%d mtime=%d" % [FileAccess.file_exists(OWNER), FileAccess.get_size(OWNER), FileAccess.get_modified_time(OWNER)])
	print("library items offered: %d" % IrLibrary.items().size())
	var library = EngineLibrary.get_instance()
	library._library = Presets.PRESETS
	library._ready = true

	# phase A: synthetic owner state — the IR pin from the card evidence, in a fresh file
	_remove_if(SYNTH)
	var f := FileAccess.open(SYNTH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"kawasaki_ninja_300": {"exhaust_ir_path": PIN}}, "\t"))
	f.close()
	SoundTuning.PATH = SYNTH
	var a := await run_phase("A(owner-state synth)")
	print("A verdict: %s" % ("PASS" if a == 0 else "FAIL %d" % a))

	# phase B: isolated — PATH at an absent file
	_remove_if(EMPTY)
	SoundTuning.PATH = EMPTY
	print("B isolated: PATH=%s exists=%s" % [SoundTuning.PATH, FileAccess.file_exists(EMPTY)])
	var b := await run_phase("B(isolated)")
	print("B verdict: %s" % ("PASS" if b == 0 else "FAIL %d" % b))

	_remove_if(SYNTH)
	_remove_if(EMPTY)
	print("cleanup: synth exists=%s empty exists=%s" % [FileAccess.file_exists(SYNTH), FileAccess.file_exists(EMPTY)])
	print("owner file after: exists=%s size=%d mtime=%d" % [FileAccess.file_exists(OWNER), FileAccess.get_size(OWNER), FileAccess.get_modified_time(OWNER)])
	var demonstrated := a == 2 and b == 0
	print("RESULT: %s" % ("PASS (A fails the 2 IR checks, B passes — isolation is the fix)" if demonstrated else "FAIL (unexpected demonstration: A=%d B=%d)" % [a, b]))
	quit(0 if demonstrated else 1)
