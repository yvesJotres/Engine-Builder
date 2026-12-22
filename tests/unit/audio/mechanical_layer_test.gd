extends SceneTree

# The mechanical layer: finite and bounded, silent when stopped, the shake and whine rise with rpm, the whine sits on the gear mesh
# frequency, the shake is the reciprocating inertia orders of the real cylinder layout (no broadband noise), and two instances
# render the same. Exits 1 on any failure.
# Run: godot --headless --path . -s res://tests/unit/audio/mechanical_layer_test.gd

const LAYER := preload("res://scripts/audio/layers/mechanical_layer.gd")
const CTX := preload("res://scripts/audio/layers/sound_context.gd")
const RATE_HZ := 44100.0
const BLOCK := 441

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _ctx(rpm: float, load: float = 0.5, running: bool = true) -> Variant:
	var c = CTX.new()
	c.rpm = rpm
	c.engine_load = load
	c.running = running
	c.fire_time = 10.0 # long past the fade-in, so the tests hear the settled whine
	c.primary_ratio = 1.0
	c.cylinder_phase_deg = PackedFloat32Array([0.0, 180.0, 360.0, 540.0]) # flat-plane inline-4: crank angles 0, 180, 0, 180
	return c


# Renders total samples in blocks of BLOCK frames, the way the engine calls a layer.
func _render(layer: Variant, c: Variant, total: int) -> PackedFloat32Array:
	var all := PackedFloat32Array()
	all.resize(total)
	var pos := 0
	while pos < total:
		var n := mini(BLOCK, total - pos)
		var block: PackedFloat32Array = layer.render(n, c)
		for i in n:
			all[pos + i] = block[i]
		pos += n
	return all


func _rms(x: PackedFloat32Array) -> float:
	var sum := 0.0
	for v in x:
		sum += v * v
	return sqrt(sum / maxf(1.0, float(x.size())))


# Goertzel power of x at frequency f: the power of one bin, no FFT needed.
func _goertzel(x: PackedFloat32Array, f: float) -> float:
	var coeff := 2.0 * cos(TAU * f / RATE_HZ)
	var s1 := 0.0
	var s2 := 0.0
	for v in x:
		var s0 := float(v) + coeff * s1 - s2
		s2 = s1
		s1 = s0
	return s1 * s1 + s2 * s2 - coeff * s1 * s2


func _init() -> void:
	# 1. finite and bounded across a rpm sweep, on one continuous instance
	var sweep: Variant = LAYER.new()
	var spec_zx := EngineSpec.new() # real ZX-25R geometry: the default 57.8 mm stroke is not a 14,000 rpm engine
	spec_zx.stroke_mm = 31.8
	spec_zx.rod_ratio = 2.0
	sweep.configure(spec_zx)
	var bounded := true
	var finite := true
	for rpm in [600.0, 1500.0, 4000.0, 9000.0, 14000.0]:
		var x := _render(sweep, _ctx(rpm), int(2.0 * RATE_HZ))
		for v in x:
			if not is_finite(v):
				finite = false
			if absf(v) > 0.25:
				bounded = false
	check(finite, "every sample is finite across the sweep")
	check(bounded, "every sample is within |x| <= 0.25 across the sweep")

	# 2. silent when the engine is not running
	var off: Variant = LAYER.new()
	var off_out := _render(off, _ctx(6000.0, 0.5, false), int(RATE_HZ))
	var all_zero := true
	for v in off_out:
		if v != 0.0:
			all_zero = false
	check(all_zero, "all samples are exactly 0.0 when not running")

	# 3. the rms rises with rpm
	var low: Variant = LAYER.new()
	var high: Variant = LAYER.new()
	var rms_low := _rms(_render(low, _ctx(1500.0), int(2.0 * RATE_HZ)))
	var rms_high := _rms(_render(high, _ctx(9000.0), int(2.0 * RATE_HZ)))
	check(rms_high > rms_low, "rms at 9000 rpm (%f) is above rms at 1500 rpm (%f)" % [rms_high, rms_low])

	# 4. the whine sits on rpm / 60 * crank-pinion teeth. The ZX25R primary is 87/30, so 30 teeth and 3000 Hz at 6000 rpm.
	var spec := EngineSpec.new()
	spec.primary_crank_teeth = 30
	var tone: Variant = LAYER.new()
	tone.configure(spec)
	var warm := int(0.2 * RATE_HZ)
	var seg := _render(tone, _ctx(6000.0), warm + int(RATE_HZ)).slice(warm)
	var p_mesh := _goertzel(seg, 3000.0)
	var p_off := _goertzel(seg, 2300.0)
	check(p_mesh >= 3.0 * p_off, "3000 Hz power (%f) is at least 3x the 2300 Hz power (%f)" % [p_mesh, p_off])


	# 4b. gear whine follows tooth load: at idle load the mesh tone is at least 20 dB (100x in power) under the same tone at full load.
	# Before, a 0.2 floor left it only 12 dB under, a steady line standing 16 dB above its neighbours in a Ninja 300 idle render.
	var mesh_hz := 1500.0 / 60.0 * 30.0 # 750 Hz at 1500 rpm with 30 teeth
	var idle_l: Variant = LAYER.new()
	var full_l: Variant = LAYER.new()
	idle_l.configure(spec)
	full_l.configure(spec)
	var idle_seg := _render(idle_l, _ctx(1500.0, 0.15), warm + int(RATE_HZ)).slice(warm)
	var full_seg := _render(full_l, _ctx(1500.0, 1.0), warm + int(RATE_HZ)).slice(warm)
	var p_idle := _goertzel(idle_seg, mesh_hz)
	var p_full := _goertzel(full_seg, mesh_hz)
	check(p_idle * 100.0 <= p_full, "idle whine power (%f) is at least 20 dB under the full-load whine (%f)" % [p_idle, p_full])

	# 4c. the shake is the inertia force orders of the cylinder layout. A flat-plane inline-4 cancels the 1st order and keeps the
	# 2nd; a single cylinder keeps both. At 6000 rpm the crank turns at 100 Hz, so the orders sit at 100 and 200 Hz.
	var spec_i := EngineSpec.new()
	spec_i.primary_crank_teeth = 30
	var inl: Variant = LAYER.new()
	inl.configure(spec_i)
	var seg4 := _render(inl, _ctx(6000.0, 0.0), warm + int(RATE_HZ)).slice(warm)
	check(_goertzel(seg4, 200.0) >= 100.0 * _goertzel(seg4, 100.0), "inline-4 2nd order (200 Hz) is at least 20 dB over its cancelled 1st order (100 Hz)")
	var one: Variant = LAYER.new()
	one.configure(spec_i)
	var c1 = _ctx(6000.0, 0.0)
	c1.cylinder_phase_deg = PackedFloat32Array([0.0])
	var seg1 := _render(one, c1, warm + int(RATE_HZ)).slice(warm)
	check(_goertzel(seg1, 100.0) >= 10.0 * _goertzel(seg1, 200.0), "a single cylinder keeps a 1st order (100 Hz) well over its 2nd (200 Hz)")
	# no broadband noise: a frequency that is not an order, the mesh or the mode holds almost nothing (the old rumble was white noise)
	check(_goertzel(seg4, 200.0) >= 1000.0 * _goertzel(seg4, 137.0), "energy between the orders (137 Hz) is at least 30 dB under the 2nd order")
	# inertia does not depend on load or fuel: the shake is the same at closed throttle as at full load
	var lo: Variant = LAYER.new()
	var hi: Variant = LAYER.new()
	lo.configure(spec_i)
	hi.configure(spec_i)
	var seg_lo := _render(lo, _ctx(6000.0, 0.0), warm + int(RATE_HZ)).slice(warm)
	var seg_hi := _render(hi, _ctx(6000.0, 1.0), warm + int(RATE_HZ)).slice(warm)
	var p_lo := _goertzel(seg_lo, 200.0)
	var p_hi := _goertzel(seg_hi, 200.0)
	check(absf(p_lo - p_hi) <= 0.05 * p_hi, "2nd order power at closed throttle (%f) matches full load (%f)" % [p_lo, p_hi])

	# 4d. the shake is continuous across block edges. 7300 rpm does not fit a whole number of turns in a 441-frame block, so a
	# shake that restarted its angle every block would jump at each edge. The largest step at an edge stays within the largest
	# step inside the blocks.
	var cont: Variant = LAYER.new()
	cont.configure(spec_i)
	var segc := _render(cont, _ctx(7300.0, 0.0), int(RATE_HZ)).slice(warm)
	var edge_step := 0.0
	var body_step := 0.0
	for n in range(1, segc.size()):
		var d := absf(segc[n] - segc[n - 1])
		if (n + warm) % BLOCK == 0:
			edge_step = maxf(edge_step, d)
		else:
			body_step = maxf(body_step, d)
	check(edge_step <= body_step * 1.05, "largest step at a block edge (%f) is within the largest step inside blocks (%f)" % [edge_step, body_step])

	# 5. two fresh instances with the same context render the same samples
	var a: Variant = LAYER.new()
	var b: Variant = LAYER.new()
	var ra := _render(a, _ctx(6000.0), int(RATE_HZ))
	var rb := _render(b, _ctx(6000.0), int(RATE_HZ))
	check(ra == rb, "two fresh instances render identical samples")

	print("mechanical_layer_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(0 if _fails == 0 else 1)
