extends SceneTree

# Structure-borne combustion-noise layer (docs/engine_physics/25_structure_borne_combustion_noise.md). It must be a
# noise-like, firing-locked, load/speed-scaled 40-300 Hz source on the engine bus: silent when off, deterministic,
# bounded, continuous across blocks, and Gaussian-ish in its band (the real Ninja idle engine-mic low band has raw
# kurtosis ~3; the layer must not be an impulse train). Run:
#   Godot --headless --path . -s res://tests/unit/audio/structure_layer_test.gd

var _fails := 0


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("  ok  " + msg)
	else:
		_fails += 1
		print("  FAIL " + msg)


func _ctx(rpm: float, load: float, phases: Array[float], fire_time: float = 3.0) -> SoundContext:
	var c := SoundContext.new()
	c.rpm = rpm
	c.engine_load = load
	c.throttle = load
	c.running = true
	c.fire_time = fire_time
	var ph := PackedFloat32Array()
	for p in phases:
		ph.append(p)
	c.cylinder_phase_deg = ph
	return c


func _rms(x: PackedFloat32Array) -> float:
	var s := 0.0
	for v in x:
		s += v * v
	return sqrt(s / maxf(float(x.size()), 1.0))


func _peak(x: PackedFloat32Array) -> float:
	var p := 0.0
	for v in x:
		p = maxf(p, absf(v))
	return p


func _kurt(x: PackedFloat32Array) -> float:
	var m := 0.0
	for v in x:
		m += v
	m /= maxf(float(x.size()), 1.0)
	var m2 := 0.0
	var m4 := 0.0
	for v in x:
		var d := v - m
		m2 += d * d
		m4 += d * d * d * d
	m2 /= maxf(float(x.size()), 1.0)
	m4 /= maxf(float(x.size()), 1.0)
	return m4 / maxf(m2 * m2, 1e-30)


func _finite(x: PackedFloat32Array) -> bool:
	for v in x:
		if is_nan(v) or is_inf(v):
			return false
	return true


# one-pole lowpass power fraction below fc (rough band-concentration probe)
func _lp_frac(x: PackedFloat32Array, fc: float) -> float:
	var rc := 1.0 / (TAU * fc)
	var a := (1.0 / 44100.0) / (rc + 1.0 / 44100.0)
	var y := 0.0
	var pl := 0.0
	var pt := 0.0
	for v in x:
		y += a * (v - y)
		pl += y * y
		pt += v * v
	return pl / maxf(pt, 1e-30)


func _initialize() -> void:
	print("structure_layer_test")
	var spec := EngineSpec.new()
	spec.cylinders = 2
	spec.idle_target_rpm = 1400.0
	var phases: Array[float] = [0.0, 180.0] # 180 deg twin, uneven firing

	var layer := StructureLayer.new()
	layer.configure(spec)

	# silent when not running / under 1 rpm
	var off := _ctx(0.0, 0.0, phases)
	off.running = false
	_check(_rms(layer.render(4096, off)) == 0.0, "silent when not running")
	_check(_rms(layer.render(4096, _ctx(0.5, 0.0, phases))) == 0.0, "silent under 1 rpm")

	# deterministic: same context, two fresh renders after reset are identical
	layer.reset()
	var a := layer.render(8192, _ctx(1400.0, 0.0, phases))
	layer.reset()
	var b := layer.render(8192, _ctx(1400.0, 0.0, phases))
	var same := true
	for i in a.size():
		if a[i] != b[i]:
			same = false
			break
	_check(same, "deterministic for a fixed seed and context")

	# bounded + finite at the loudest (high load, high rpm, fully faded in)
	var loud := layer.render(16384, _ctx(9000.0, 1.0, phases))
	_check(_finite(loud), "finite at high load/rpm")
	_check(_peak(loud) <= StructureLayer.LIMIT + 1e-4, "peak within the layer contract (<= %.2f)" % StructureLayer.LIMIT)

	# noise-like in its band: raw kurtosis well below an impulse train (real idle engine low band ~3)
	var idle := layer.render(32768, _ctx(1400.0, 0.0, phases))
	var k := _kurt(idle)
	_check(k < 8.0, "idle output is noise-like, not clicky (raw kurtosis %.2f < 8)" % k)
	_check(k > 1.5, "idle output is not a pure tone / DC (raw kurtosis %.2f > 1.5)" % k)

	# band concentration: most power below 300 Hz, little above 1 kHz
	_check(_lp_frac(idle, 300.0) > 0.70, "most energy below 300 Hz (%.2f)" % _lp_frac(idle, 300.0))
	_check(_lp_frac(idle, 1000.0) > 0.95, "almost all energy below 1 kHz (%.2f)" % _lp_frac(idle, 1000.0))

	# load scaling: more load -> more rms (combustion force rises with load)
	layer.reset()
	var lo := _rms(layer.render(16384, _ctx(1400.0, 0.0, phases)))
	layer.reset()
	var hi := _rms(layer.render(16384, _ctx(1400.0, 1.0, phases)))
	_check(hi > lo * 1.2, "load raises the level (idle %.5f -> WOT %.5f)" % [lo, hi])

	# speed scaling: more rpm -> more rms (within the cap)
	layer.reset()
	var slow := _rms(layer.render(16384, _ctx(1400.0, 0.3, phases)))
	layer.reset()
	var fast := _rms(layer.render(16384, _ctx(4000.0, 0.3, phases)))
	_check(fast > slow * 1.2, "rpm raises the level (1400 %.5f -> 4000 %.5f)" % [slow, fast])

	# continuous across blocks: no block-edge click (the sample after a block boundary is not a spike)
	layer.reset()
	var c1 := _ctx(1400.0, 0.2, phases)
	var blk1 := layer.render(2048, c1)
	var blk2 := layer.render(2048, c1)
	var jump := absf(blk2[0] - blk1[blk1.size() - 1])
	var typ := _rms(blk1)
	_check(jump < 6.0 * typ + 1e-5, "continuous across a block boundary (jump %.4f vs rms %.4f)" % [jump, typ])

	# reads the firing phases: a different phase set changes the envelope placement
	layer.reset()
	var p0 := layer.render(8192, _ctx(1400.0, 0.2, [0.0, 180.0]))
	layer.reset()
	var p1 := layer.render(8192, _ctx(1400.0, 0.2, [90.0, 270.0]))
	var diff := 0.0
	for i in p0.size():
		diff += absf(p0[i] - p1[i])
	_check(diff > 0.0, "firing phases move the combustion envelope")

	# Fire times are relative to this block even after a long render.
	layer.reset()
	var before := _ctx(1400.0, 0.2, [90.0])
	layer.render(4096, before)
	var delayed := layer.render(512, _ctx(1400.0, 0.2, [660.0]))
	layer.reset()
	layer.render(4096, before)
	var no_fire := layer.render(512, before)
	_check(delayed.slice(0, 310) == no_fire.slice(0, 310) and delayed != no_fire, "next fire occurs about 315 samples into the second block")
	before.decel_fuel_cut = true
	var cut := layer.render(4096, before)
	_check(_rms(cut.slice(3072)) < 1.0e-8, "fuel cut lets combustion noise decay to silence")

	print("structure_layer_test: %s (%d failures)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	quit(1 if _fails > 0 else 0)