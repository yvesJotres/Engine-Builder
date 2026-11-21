extends SceneTree

# The microphone position mix: each source's level at the listener follows the 1/r law (SpatialFalloff) against the distance the mix was tuned at.
# No mic set leaves every source at its tuned level.
# Run: godot --headless --path . -s tests/unit/audio/mic_position_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func near(a: float, b: float, tol: float) -> bool:
	return absf(a - b) <= tol


func _init() -> void:
	var ref := EngineSound.MIC_REFERENCE_M
	check(near(EngineSound.mic_gain(ref), 1.0, 1e-9), "at the tuned distance the gain is 1")
	check(near(EngineSound.mic_gain(ref * 0.5), 2.0, 1e-6), "half the distance doubles the pressure (+6.02 dB)")
	check(near(EngineSound.mic_gain(ref * 2.0), 0.5, 1e-6), "twice the distance halves it")
	check(near(linear_to_db(EngineSound.mic_gain(0.15)), 20.0 * log(ref / 0.15) / log(10.0), 1e-4), "a mic 0.15 m away reads +17.3 dB against 1.1 m (1/r)")
	check(near(linear_to_db(EngineSound.mic_gain(0.15, ref, 2.0)), 2.0 * linear_to_db(EngineSound.mic_gain(0.15)), 1e-4), "exponent 2 doubles the decibels: the engine at 0.15 m reads +34.7 dB, not +17.3")
	check(EngineSound.mic_gain(0.0) == 1.0 and EngineSound.mic_gain(-1.0) == 1.0, "a distance of 0 or less leaves the source at its tuned level")
	var sound := EngineSound.new()
	check(sound._mic_exhaust == 1.0 and sound._mic_engine == 1.0, "a new EngineSound has no mic offset")
	sound.set_mic(0.81, 0.15)
	check(near(sound._mic_exhaust, EngineSound.mic_gain(0.81), 1e-9) and near(sound._mic_engine, EngineSound.mic_gain(0.15, ref, EngineSound.ENGINE_MIC_EXPONENT), 1e-9), "set_mic scales exhaust and engine separately")
	check(sound._mic_engine > sound._mic_exhaust, "a mic next to the engine hears the engine louder than the exhaust, against the tuned mix")
	sound.set_mic(0.0, 0.0)
	check(sound._mic_exhaust == 1.0 and sound._mic_engine == 1.0, "set_mic(0, 0) restores the tuned mix")
	sound.free()
	print("PASS mic_position_test" if _fails == 0 else "FAIL mic_position_test %d" % _fails)
	quit(1 if _fails > 0 else 0)
