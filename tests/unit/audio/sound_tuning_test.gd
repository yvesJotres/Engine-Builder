extends SceneTree

# The live sound tuning: the tuning file keeps only what was
# changed, per preset, and puts it back; the panel's values reach EngineSound.
# Run: godot --headless --path . -s tests/unit/audio/sound_tuning_test.gd

const SoundTuning := preload("res://scripts/audio/sound_tuning.gd")
const TEMP := "user://sound_tuning_test.json"
const RATE := 44100.0

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func panel_default_spec() -> EngineSpec:
	var spec := EngineSpec.new()
	for key in SoundTuning.KEYS:
		spec.set(key, float(PanelSchema.get_def(key).get("default", 0.0)))
	return spec


func _init() -> void:
	# the tuning file
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))
	var spec := panel_default_spec()
	SoundTuning.save("some_bike", spec, TEMP)
	check(not FileAccess.file_exists(TEMP), "a set equal to the panel's defaults writes nothing")
	SoundTuning.save("some_bike", EngineSpec.new(), TEMP)
	check(FileAccess.file_exists(TEMP), "EngineSpec's own 1.0 levels differ from the panel's defaults, so they are saved as tuning")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))
	spec = panel_default_spec()
	spec.sound_intake = 0.7
	spec.sound_mic_engine_m = 0.15
	SoundTuning.save("some_bike", spec, TEMP)
	var other := EngineSpec.new()
	var applied := SoundTuning.apply("some_bike", other, TEMP)
	check(applied == SoundTuning.KEYS.size(), "all active keys are saved and restored, got %d" % applied)
	check(absf(other.sound_intake - 0.7) < 1e-6 and absf(other.sound_mic_engine_m - 0.15) < 1e-6, "values come back")
	check(SoundTuning.apply("another_bike", EngineSpec.new(), TEMP) == 0, "another preset has no tuning")
	SoundTuning.save("some_bike", panel_default_spec(), TEMP)
	check(SoundTuning.apply("some_bike", EngineSpec.new(), TEMP) == 0, "putting every value back to the panel default removes the entry")
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))

	# the panel values reach the sound
	var sound := EngineSound.new()
	var s := EngineSpec.new()
	s.sound_mic_exhaust_m = 0.5
	s.sound_mic_engine_m = 0.15
	s.sound_ir_amount = 0.4
	sound.apply_levels(s)
	check(absf(sound._mic_exhaust - EngineSound.mic_gain(0.5)) < 1e-9 and absf(sound._mic_engine - EngineSound.mic_gain(0.15, EngineSound.MIC_REFERENCE_M, EngineSound.ENGINE_MIC_EXPONENT)) < 1e-9, "mic distances reach the sound")
	sound.free()

	print("PASS sound_tuning_test" if _fails == 0 else "FAIL sound_tuning_test %d" % _fails)
	quit(1 if _fails > 0 else 0)
