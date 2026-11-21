extends SceneTree

# The live sound tuning: the tone shelves have the set gain at their ends and leave the other end alone; the tuning file keeps only what was
# changed, per preset, and puts it back; the panel's values reach EngineSound.
# Run: godot --headless --path . -s tests/unit/audio/sound_tuning_test.gd

const SoundTone := preload("res://scripts/audio/sound_tone.gd")
const SoundTuning := preload("res://scripts/audio/sound_tuning.gd")
const TEMP := "user://sound_tuning_test.json"
const RATE := 44100.0

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func gain_db(tone, hz: float) -> float:
	tone.reset()
	var peak_in := 0.0
	var peak_out := 0.0
	var n := int(RATE * 0.5)
	for i in n:
		var x := sin(TAU * hz * i / RATE)
		var y: float = tone.process(x)
		if i > n / 2:
			peak_in = maxf(peak_in, absf(x))
			peak_out = maxf(peak_out, absf(y))
	return 20.0 * log(peak_out / peak_in) / log(10.0)


func panel_default_spec() -> EngineSpec:
	var spec := EngineSpec.new()
	for key in SoundTuning.KEYS:
		spec.set(key, float(PanelSchema.get_def(key).get("default", 0.0)))
	return spec


func _init() -> void:
	var tone := SoundTone.new()
	tone.set_gains(0.0, 0.0, RATE)
	check(not tone.active(), "0 dB and 0 dB leaves the filter off")
	tone.set_gains(6.0, 0.0, RATE)
	check(tone.active(), "a set gain turns it on")
	check(absf(gain_db(tone, 30.0) - 6.0) < 0.6, "low shelf +6 dB: %.2f dB at 30 Hz" % gain_db(tone, 30.0))
	check(absf(gain_db(tone, 8000.0)) < 0.3, "low shelf leaves 8 kHz alone: %.2f dB" % gain_db(tone, 8000.0))
	tone.set_gains(0.0, -6.0, RATE)
	check(absf(gain_db(tone, 18000.0) + 6.0) < 1.4, "high shelf -6 dB approaches the set gain: %.2f dB at 18 kHz" % gain_db(tone, 18000.0))
	check(gain_db(tone, 8000.0) < -3.5, "high shelf -6 dB cuts 8 kHz by more than 3.5 dB: %.2f dB" % gain_db(tone, 8000.0))
	check(absf(gain_db(tone, 60.0)) < 0.3, "high shelf leaves 60 Hz alone: %.2f dB" % gain_db(tone, 60.0))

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
	spec.sound_rasp = 0.7
	spec.sound_tone_high_db = 3.5
	spec.sound_mic_engine_m = 0.15
	SoundTuning.save("some_bike", spec, TEMP)
	var other := EngineSpec.new()
	var applied := SoundTuning.apply("some_bike", other, TEMP)
	check(applied == SoundTuning.KEYS.size() + 1, "every key and the IR choice are saved and restored, got %d" % applied)
	check(absf(other.sound_rasp - 0.7) < 1e-6 and absf(other.sound_tone_high_db - 3.5) < 1e-6 and absf(other.sound_mic_engine_m - 0.15) < 1e-6, "values come back")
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
	s.sound_tone_low_db = 3.0
	sound.apply_levels(s)
	check(absf(sound._mic_exhaust - EngineSound.mic_gain(0.5)) < 1e-9 and absf(sound._mic_engine - EngineSound.mic_gain(0.15, EngineSound.MIC_REFERENCE_M, EngineSound.ENGINE_MIC_EXPONENT)) < 1e-9, "mic distances reach the sound")
	check(absf(sound._ir_amount - 0.4) < 1e-9 and sound._tone_on, "IR amount and tone reach the sound")
	sound.free()

	print("PASS sound_tuning_test" if _fails == 0 else "FAIL sound_tuning_test %d" % _fails)
	quit(1 if _fails > 0 else 0)
