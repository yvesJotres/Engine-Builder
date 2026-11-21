extends SceneTree

# The exhaust IR picker: the library lists Automatic and the bundled WAVs and maps labels to paths both ways; EngineSound reloads its IR when
# the path changes while it runs; the choice is saved per preset and only when it differs from what the preset itself sets.
# Run: godot --headless --path . -s tests/unit/audio/ir_picker_test.gd

const IrLibrary := preload("res://scripts/audio/ir_library.gd")
const SoundTuning := preload("res://scripts/audio/sound_tuning.gd")
const TEMP := "user://ir_picker_test.json"

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	var items := IrLibrary.items()
	check(items[0] == IrLibrary.AUTO, "the first item is Automatic")
	check(items.size() >= 4, "the bundled IRs are listed, got %d items" % items.size())
	var ninja := "res://assets/ir/ninja300_fullsystem_ir.wav"
	check(IrLibrary.label_of(ninja) in items, "the Ninja 300 IR is in the list")
	check(IrLibrary.path_of(IrLibrary.label_of(ninja)) == ninja, "label and path round-trip")
	check(IrLibrary.path_of(IrLibrary.AUTO) == "" and IrLibrary.label_of("") == IrLibrary.AUTO, "Automatic is the empty path")
	check(IrLibrary.label_of("res://assets/ir/missing.wav") == IrLibrary.AUTO, "an unknown path shows as Automatic")

	# live reload
	var spec := EngineSpec.new()
	var layout := ExhaustLayout.build(spec)
	var sound := EngineSound.new()
	sound.setup(spec, layout)
	check(not sound._ir_measured, "Automatic is not a measured IR")
	var auto_ir := sound._ir.duplicate()
	spec.exhaust_ir_path = ninja
	sound.apply_levels(spec)
	check(sound._ir_measured and sound._ir == EngineSound._kernel(ninja), "choosing an IR while running loads that IR")
	check(sound._ir_gain > 1.0, "a measured IR gets its unit-energy gain")
	spec.exhaust_ir_path = ""
	sound.apply_levels(spec)
	check(not sound._ir_measured and sound._ir == auto_ir, "going back to Automatic restores the built IR")
	sound.free()

	# the choice is saved per preset, and only when it is not the preset's own
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))
	var id := "kawasaki_ninja_300"
	var own := DynoRunner.spec_for(id)
	for key in SoundTuning.KEYS:
		own.set(key, float(Presets.PRESETS[id].get("snd_" + key.trim_prefix("sound_"), PanelSchema.get_def(key).get("default", 0.0))))
	check(own.exhaust_ir_path == ninja, "the Ninja 300 preset carries its IR")
	SoundTuning.save(id, own, TEMP)
	check(not FileAccess.file_exists(TEMP), "the preset's own IR and levels are not tuning")
	own.exhaust_ir_path = ""
	SoundTuning.save(id, own, TEMP)
	var back := EngineSpec.new()
	back.exhaust_ir_path = ninja
	SoundTuning.apply(id, back, TEMP)
	check(back.exhaust_ir_path == "", "a picked IR (here Automatic) is saved and comes back")
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))

	print("RESULT: PASS" if _fails == 0 else "RESULT: FAIL %d" % _fails)
	quit(1 if _fails > 0 else 0)
