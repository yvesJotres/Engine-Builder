extends SceneTree

# Legacy files remain available for lab comparisons. Old tuning must never affect the live source.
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

	var spec := EngineSpec.new()
	var layout := ExhaustLayout.build(spec)
	var flow := PackedFloat32Array()
	for i in 2048:
		flow.append(0.001 * sin(TAU * 240.0 * i / EngineSound.RATE))
	var reference := PackedVector2Array()
	for path in ["", ninja, "res://missing.wav"]:
		spec.exhaust_ir_path = path
		spec.sound_physical_pipe = not path.is_empty()
		spec.sound_ir_amount = 0.0 if path == ninja else 1.0
		var sound := EngineSound.new()
		sound.setup(spec, layout)
		sound._layers.enabled = false
		sound.push_flow(flow)
		var audio := sound.render(flow.size())
		check(sound.output_rms > 0.001, "the flow is audible")
		if reference.is_empty():
			reference = audio
		else:
			check(reference == audio, "legacy settings cannot change a sample")
		sound.free()
	var file := FileAccess.open(TEMP, FileAccess.WRITE)
	file.store_string(JSON.stringify({"legacy": {"exhaust_ir_path": ninja, "sound_ir_amount": 0.0, "sound_rasp": 0.3, "sound_intake": 0.3}}))
	file.close()
	var back := EngineSpec.new()
	check(SoundTuning.apply("legacy", back, TEMP) == 1 and back.sound_intake == 0.3 and back.exhaust_ir_path.is_empty(), "old tuning keeps only active controls")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))

	print("RESULT: PASS" if _fails == 0 else "RESULT: FAIL %d" % _fails)
	quit(1 if _fails > 0 else 0)
