extends SceneTree

# Door open/close synth: finite, DC-free, peak-limited, deterministic, and the two events are distinct.
# Exits 1 on any failure.
# Run: godot --headless --path . -s res://tests/unit/audio/door_sound_test.gd

const RATE := 44100.0

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func mono_of(x: PackedVector2Array) -> PackedFloat64Array:
	var m := PackedFloat64Array()
	m.resize(x.size())
	for i in x.size():
		m[i] = x[i].x
	return m


func stats(m: PackedFloat64Array) -> Dictionary:
	var peak := 0.0
	var mean := 0.0
	var energy := 0.0
	var finite := true
	for v in m:
		peak = maxf(peak, absf(v))
		mean += v
		energy += v * v
		if not is_finite(v):
			finite = false
	return {"peak": peak, "mean": mean / maxf(float(m.size()), 1.0), "rms": sqrt(energy / maxf(float(m.size()), 1.0)), "finite": finite}


func band_energy(m: PackedFloat64Array, t0: float, t1: float) -> float:
	var s := 0.0
	for i in range(int(t0 * RATE), mini(int(t1 * RATE), m.size())):
		s += m[i] * m[i]
	return s


func _init() -> void:
	for type in ["open", "close"]:
		var a := DoorSound.render({"type": type, "intensity": 0.6})
		var b := DoorSound.render({"type": type, "intensity": 0.6})
		check(a == b, "%s render is not bit-identical across runs" % type)
		var m := mono_of(a)
		var st := stats(m)
		check(st.finite, "%s has non-finite samples" % type)
		check(st.peak > 0.1 and st.peak <= DoorSound.PEAK_LIMIT + 1e-6, "%s peak is %f" % [type, st.peak])
		check(absf(st.mean) < 1e-4, "%s DC offset is %f" % [type, st.mean])
		check(st.rms > 0.005, "%s is effectively silent (rms %f)" % [type, st.rms])
		# Stereo is dual-mono by construction.
		var dual := true
		for v in a:
			if v.x != v.y:
				dual = false
		check(dual, "%s channels differ" % type)

	# DC removal shifts every sample by -mean, so even silent regions carry a small pedestal. Measure the actual
	# silent-region level (last 50 ms before the end fade) and require the tail not to exceed it: any real ring
	# would sit above that floor. The 5 ms end fade kills the buffer-edge step itself.
	var mo := mono_of(DoorSound.render({"type": "open", "intensity": 0.6}))
	check(band_energy(mo, 0.03, 0.20) > 1e-6, "open has no handle-click energy")
	check(band_energy(mo, 0.30, 1.25) > 1e-5, "open has no creak energy")
	check(band_energy(mo, 1.36, 1.55) > 1e-7, "open has no full-travel check energy")
	var quiet_o := band_energy(mo, 1.50, 1.55) / (0.05 * RATE) # per-sample pedestal in a known-silent window
	var tail_e_o := band_energy(mo, 1.55, 1.70) / (0.15 * RATE)
	check(tail_e_o <= quiet_o * 1.05 + 1e-12, "open rings past its end (tail %f vs quiet %f)" % [tail_e_o, quiet_o])

	# Close: impact thud dominates the low band; striker click adds high-band energy after impact.
	var mc := mono_of(DoorSound.render({"type": "close", "intensity": 0.9}))
	check(band_energy(mc, 0.10, 0.30) > 1e-4, "close has no impact energy")
	var quiet_c := band_energy(mc, 0.40, 0.45) / (0.05 * RATE)
	var tail_e_c := band_energy(mc, 0.45, 0.60) / (0.15 * RATE)
	check(tail_e_c <= quiet_c * 1.05 + 1e-12, "close rings past its end (tail %f vs quiet %f)" % [tail_e_c, quiet_c])
	# A harder close is louder overall.
	var soft := stats(mono_of(DoorSound.render({"type": "close", "intensity": 0.1})))
	var hard := stats(mono_of(DoorSound.render({"type": "close", "intensity": 1.0})))
	check(hard.rms > soft.rms, "hard close (%f) not louder than soft (%f)" % [hard.rms, soft.rms])
	# The two events are different sounds, not one sample relabelled.
	check(mo.size() != mc.size(), "open and close have identical length")

	print("door_sound_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(0 if _fails == 0 else 1)