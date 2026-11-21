extends SceneTree

# The exhaust and intake flow handed to the audio must not be a staircase at the physics step rate: a held value plays as a tone at the step rate
# (2.4 kHz at 2,400 steps/s) that chirps with every blowdown pulse.
#  1. Unit: a jump from 0 to 1 over one 1/2400 s step (18.375 samples at 44.1 kHz -> 18) is a ramp ending at 1, never a block of 1s.
#  2. End to end: the CBR1000RR-R SP idling at 2,400 steps/s has no tone at 2,400 Hz: its level is within 10 dB of the neighbouring bins. (Held, it was 30 dB or more above.)
# Run: godot --headless --path . -s res://tests/unit/audio/blowdown_hold_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


# Power at one frequency (Goertzel), dB.
func _bin(x: PackedFloat32Array, f: float, rate: float) -> float:
	var w := TAU * f / rate
	var c := 2.0 * cos(w)
	var s1 := 0.0
	var s2 := 0.0
	for v in x:
		var s0 := v + c * s1 - s2
		s2 = s1
		s1 = s0
	var p := s1 * s1 + s2 * s2 - c * s1 * s2
	return 10.0 * log(maxf(p, 1e-30)) / log(10.0)


func _init() -> void:
	await process_frame
	var sim := EngineSim.new()
	sim._emit_blowdown(0.0, 1.0 / 2400.0) # settle the last value at 0
	sim.take_blowdown()
	sim._emit_blowdown(1.0, 1.0 / 2400.0)
	var ramp := sim.take_blowdown()
	check(ramp.size() >= 10, "a step makes a block of samples (%d)" % ramp.size())
	var monotone := true
	for i in range(1, ramp.size()):
		if ramp[i] < ramp[i - 1]:
			monotone = false
	# the notch passes a step at 0.5 x (1 + 0.9) = 0.95 on its first sample (hand value), then the ramp reaches it
	check(monotone and ramp[0] < 0.5 and absf(ramp[ramp.size() - 1] - 0.95) < 1e-6, "the jump is a ramp from near 0 to 0.95, not a held block (first %.3f, last %.3f)" % [ramp[0], ramp[ramp.size() - 1]])
	# a Nyquist alternation (+1, -1, +1 ...) is removed: after the filter settles, the output is a small fraction of the input
	var alt := EngineSim.new()
	var peak := 0.0
	for i in 400:
		alt._emit_blowdown(1.0 if i % 2 == 0 else -1.0, 1.0 / 4800.0)
	alt.take_blowdown()
	for i in 20:
		alt._emit_blowdown(1.0 if i % 2 == 0 else -1.0, 1.0 / 4800.0)
	for v in alt.take_blowdown():
		peak = maxf(peak, absf(v))
	check(peak < 0.05, "an alternation at half the step rate is notched out (peak %.4f of 1)" % peak)
	# and DC passes unchanged
	var dc := EngineSim.new()
	for i in 400:
		dc._emit_blowdown(0.5, 1.0 / 4800.0)
	var last := dc.take_blowdown()
	check(absf(last[last.size() - 1] - 0.5) < 1e-3, "a steady flow passes at its own level (%.4f)" % last[last.size() - 1])

	var s := EngineSpec.new()
	for k in Presets.PRESETS["honda_cbr1000rrr_sp"]:
		s.set(k, Presets.PRESETS["honda_cbr1000rrr_sp"][k])
	var e := EngineSim.new()
	e.physics_dt = 1.0 / 2400.0
	e.fuel.set_kind(s.fuel)
	e.audio_enabled = true
	var g := 0
	while (not e.running or e.rpm < s.idle_target_rpm * 1.5) and g < 60 * 2400:
		e.step(e.physics_dt, s, 0.0, true, true, false, false, 1.0)
		g += 1
	for i in 2400:
		e.step(e.physics_dt, s, 0.0, true, false, false, false, 1.0)
	e.take_blowdown()
	for i in 7200:
		e.step(e.physics_dt, s, 0.0, true, false, false, false, 1.0)
	var flow := e.take_blowdown()
	var at := _bin(flow, 2400.0, 44100.0)
	var near := 0.0
	for off in [-300.0, -200.0, -100.0, 100.0, 200.0, 300.0]:
		near += _bin(flow, 2400.0 + off, 44100.0)
	near /= 6.0
	check(at - near < 10.0, "the flow has no tone at the 2,400 Hz step rate: %.1f dB over its neighbours" % (at - near))
	print("blowdown_hold_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(1 if _fails > 0 else 0)
