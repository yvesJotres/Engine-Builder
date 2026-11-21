extends SceneTree

# Does a bike behave normally? "Normal" is defined below, check by check, with where each range comes from:
#   PHYSICS     a conservation or sign law that no real engine breaks
#   MANUAL      the bike's own published figure (only for presets that have one; see MANUAL_FIGURES)
#   DEFINITION  a typical-bike range chosen for this test; not derived. It is the owner's call to move it, and the table prints it so it can be argued with.
# Run: godot --headless --path . -s res://tests/unit/engine/bike_normal_test.gd -- honda_cbr250rr_mc14,kawasaki_zx25r,honda_cbr250rr_2020
# Prints one row per check and exits 1 if any check fails. The checks run on the simulator exactly as the game steps it (2,400 steps/s).

const DT := 1.0 / 2400.0

# Published peak figures, crank basis, for presets built from a manual: [power hp, power rpm, torque N.m, torque rpm]
const MANUAL_FIGURES := {
	"honda_cbr250rr_mc14": [44.4, 14500.0, 24.5, 10500.0], # service manual p.4: 45 PS at 14,500, 2.5 kg-m at 10,500
}

var _rows := []
var _fails := 0


func _spec(id: String) -> EngineSpec:
	var s := EngineSpec.new()
	for k in Presets.PRESETS[id]:
		s.set(k, Presets.PRESETS[id][k])
	return s


func _sim(spec: EngineSpec, dt := DT) -> EngineSim:
	var sim := EngineSim.new()
	sim.physics_dt = dt
	sim.fuel.set_kind(spec.fuel)
	return sim


func _row(name: String, measured: String, normal: String, basis: String, ok: bool) -> void:
	_rows.append([name, measured, normal, basis, ok])
	if not ok:
		_fails += 1


# Cranks from rest until it runs, then lets it idle. Returns [sim, seconds to start, idle rpm samples]
func _start_and_idle(spec: EngineSpec, idle_seconds: float) -> Array:
	var sim := _sim(spec)
	var t := 0.0
	var started := -1.0
	while t < 12.0 and started < 0.0:
		sim.step(DT, spec, 0.0, true, true, false, false, 1.0)
		t += DT
		if sim.running and sim.rpm > spec.idle_target_rpm * 0.8:
			started = t
	var samples := []
	var stalled := false
	if started > 0.0:
		for i in int(2.0 / DT): # a second or two of settling with the starter released is part of starting
			sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
		for i in int(idle_seconds / DT):
			sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
			if i % 24 == 0:
				samples.append(sim.rpm)
			if not sim.running:
				stalled = true
	return [sim, started, samples, stalled]


func _goertzel(x: PackedFloat32Array, f: float, rate: float) -> float:
	var w := TAU * f / rate
	var c := 2.0 * cos(w)
	var s1 := 0.0
	var s2 := 0.0
	for v in x:
		var s0 := v + c * s1 - s2
		s2 = s1
		s1 = s0
	return 10.0 * log(maxf(s1 * s1 + s2 * s2 - c * s1 * s2, 1e-30)) / log(10.0)


func _check_bike(id: String) -> void:
	var spec := _spec(id)
	var idle_target := spec.idle_target_rpm
	var redline := spec.redline_rpm
	var tag := id + ": "

	# 1. starts and idles
	var st := _start_and_idle(spec, 8.0)
	var sim: EngineSim = st[0]
	var started: float = st[1]
	var samples: Array = st[2]
	_row(tag + "starts from rest", "%.2f s" % started if started > 0.0 else "never", "running within 3 s of the starter", "DEFINITION", started > 0.0 and started <= 3.0)
	if started <= 0.0 or samples.is_empty():
		return
	var mean := 0.0
	var lo := 1e9
	var hi := -1e9
	for r in samples:
		mean += r
		lo = minf(lo, r)
		hi = maxf(hi, r)
	mean /= samples.size()
	_row(tag + "does not stall at idle", "stalled" if st[3] else "ran 8 s", "keeps running for 8 s", "DEFINITION", not st[3])
	_row(tag + "idle holds the target", "%.0f rpm vs %.0f (%.1f%%)" % [mean, idle_target, 100.0 * (mean / idle_target - 1.0)], "mean within 10% of the idle target", "DEFINITION", absf(mean / idle_target - 1.0) <= 0.10)
	_row(tag + "idle is steady", "%.0f to %.0f rpm (%.0f%% wide)" % [lo, hi, 100.0 * (hi - lo) / idle_target], "peak to peak within 25% of the idle target", "DEFINITION", (hi - lo) <= 0.25 * idle_target)

	# 2. wide open in neutral: response, limiter, decel
	var peak := 0.0
	var t_to_90 := -1.0
	var t := 0.0
	var limited_max := 0.0
	for i in int(4.0 / DT):
		sim.step(DT, spec, 1.0, true, false, false, false, 1.0)
		t += DT
		peak = maxf(peak, sim.rpm)
		if t_to_90 < 0.0 and sim.rpm >= 0.9 * redline:
			t_to_90 = t
		if t > 1.5:
			limited_max = maxf(limited_max, sim.rpm)
	_row(tag + "revs up promptly", "90%% of redline in %.2f s" % t_to_90 if t_to_90 > 0.0 else "never reached", "90% of redline within 1.5 s of full throttle in neutral", "DEFINITION", t_to_90 > 0.0 and t_to_90 <= 1.5)
	_row(tag + "respects the redline", "%.0f rpm vs %.0f" % [limited_max, redline], "no more than 3% over the redline", "DEFINITION", limited_max <= redline * 1.03)
	var t_down := -1.0
	var undershoot := 1e9
	t = 0.0
	for i in int(8.0 / DT):
		sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
		t += DT
		if t_down < 0.0 and sim.rpm <= 3000.0:
			t_down = t
		if t > 4.0:
			undershoot = minf(undershoot, sim.rpm)
	_row(tag + "comes back down", "%.2f s to 3,000 rpm; lowest after 4 s %.0f rpm" % [t_down, undershoot], "3,000 rpm within 4 s of closing the throttle; never below half the idle target", "DEFINITION", t_down > 0.0 and t_down <= 4.0 and undershoot >= 0.5 * idle_target and sim.running)

	# 3. the torque curve, held rpm, wide open (crank torque)
	var points := []
	var lowest := maxf(idle_target * 2.0, 3000.0)
	for k in 9:
		var rpm := lerpf(lowest, redline * 0.97, float(k) / 8.0)
		var s2 := _spec(id)
		var e := _sim(s2, 1.0 / 4800.0)
		var guard := 0
		while (not e.running or e.rpm < s2.idle_target_rpm * 1.5) and guard < 40 * 4800:
			e.step(e.physics_dt, s2, 0.0, true, true, false, false, 1.0)
			guard += 1
		var acc := 0.0
		var n := 0
		for i in int(2.5 / e.physics_dt):
			e.omega = rpm * TAU / 60.0
			e.rpm = rpm
			e.step(e.physics_dt, s2, 1.0, true, false, true, false, 1.0)
			if i > int(1.0 / e.physics_dt):
				acc += e.torque
				n += 1
		points.append([rpm, acc / maxf(n, 1)])
	var min_t := 1e9
	var max_t := -1e9
	var peak_rpm := 0.0
	var peak_hp := 0.0
	var peak_hp_rpm := 0.0
	var max_step := 0.0
	for k in points.size():
		min_t = minf(min_t, points[k][1])
		if points[k][1] > max_t:
			max_t = points[k][1]
			peak_rpm = points[k][0]
		var hp: float = points[k][1] * points[k][0] * TAU / 60.0 / 745.7
		if hp > peak_hp:
			peak_hp = hp
			peak_hp_rpm = points[k][0]
		if k > 0:
			max_step = maxf(max_step, absf(points[k][1] / maxf(points[k - 1][1], 1e-6) - 1.0))
	_row(tag + "makes torque everywhere", "lowest %.1f N.m over %.0f to %.0f rpm" % [min_t, points[0][0], points[-1][0]], "positive at every rpm from twice idle to the redline", "PHYSICS", min_t > 0.0)
	_row(tag + "torque curve is smooth", "largest step %.0f%% between %.0f-rpm points" % [100.0 * max_step, (points[1][0] - points[0][0])], "no step over 20% between adjacent points", "DEFINITION", max_step <= 0.20)
	_row(tag + "torque is usable", "lowest is %.0f%% of the peak" % (100.0 * min_t / max_t), "above 40% of the peak torque everywhere from twice idle", "DEFINITION", min_t >= 0.4 * max_t)
	if MANUAL_FIGURES.has(id):
		var m: Array = MANUAL_FIGURES[id]
		_row(tag + "peak torque matches the manual", "%.1f N.m at %.0f rpm vs %.1f at %.0f" % [max_t, peak_rpm, m[2], m[3]], "within 10% of the figure (valve sizes and lift are estimates)", "MANUAL", absf(max_t / m[2] - 1.0) <= 0.10)
		_row(tag + "torque peak is where the manual puts it", "%.0f rpm vs %.0f" % [peak_rpm, m[3]], "within 25% of that rpm", "MANUAL", absf(peak_rpm / m[3] - 1.0) <= 0.25)
		_row(tag + "peak power matches the manual", "%.1f hp at %.0f rpm vs %.1f at %.0f" % [peak_hp, peak_hp_rpm, m[0], m[1]], "within 10% of the figure", "MANUAL", absf(peak_hp / m[0] - 1.0) <= 0.10)

	# 4. gearing: top-gear rpm at 100 km/h
	var top: float = spec.gear_ratios[spec.gear_ratios.size() - 1]
	var overall := spec.primary_ratio * top * spec.final_drive
	var rpm_100 := (100.0 / 3.6) / EngineSim.tire_radius_m(spec) * overall * 60.0 / TAU
	_row(tag + "top gear is a cruising gear", "%.0f rpm at 100 km/h" % rpm_100, "between 5,000 and 11,000 rpm at 100 km/h in top gear", "DEFINITION", rpm_100 >= 5000.0 and rpm_100 <= 11000.0)

	# 5. a clutch upshift (3 to 4) at wide open throttle: drive must come back promptly
	var s3 := _spec(id)
	var e3 := _sim(s3)
	var guard3 := 0
	while (not e3.running or e3.rpm < s3.idle_target_rpm * 1.5) and guard3 < 40 * 2400:
		e3.step(DT, s3, 0.0, true, true, false, false, 1.0)
		guard3 += 1
	var ratio3: float = s3.primary_ratio * float(s3.gear_ratios[2]) * s3.final_drive
	e3.speed = 0.5 * redline * TAU / 60.0 / ratio3 * EngineSim.tire_radius_m(s3)
	e3.gear.gear = 3
	e3.clutch_engage = 1.0
	var tt := 0.0
	var shift_at := 1.0
	var locked := -1.0
	var changed := false
	while tt < 6.0:
		var thr := 1.0
		var pulled := false
		if tt >= shift_at and tt < shift_at + 0.15:
			pulled = true
			thr = 0.0
		if tt >= shift_at + 0.075 and not changed:
			changed = true
			e3.gear.gear = 4
		e3.step(DT, s3, thr, true, false, pulled, false, 1.0)
		tt += DT
		var slip: float = absf((e3.omega - e3.gearbox_input_omega * s3.primary_ratio) * 60.0 / TAU)
		if changed and locked < 0.0 and tt > shift_at + 0.15 and e3.clutch_engage > 0.95 and slip < 100.0:
			locked = tt - shift_at
	_row(tag + "clutch upshift recovers", "drive back %.2f s after the lever" % locked if locked > 0.0 else "not within 5 s", "within 1.0 s of starting the shift (lever 0.15 s plus the 0.6 s engage time)", "DEFINITION", locked > 0.0 and locked <= 1.0)

	# 6. no cricket: the intake and exhaust feeds carry no tone at the physics step rate (see tests/unit/audio/blowdown_hold_test.gd)
	var s4 := _spec(id)
	var e4 := _sim(s4)
	e4.audio_enabled = true
	var g4 := 0
	while (not e4.running or e4.rpm < s4.idle_target_rpm * 1.5) and g4 < 40 * 2400:
		e4.step(DT, s4, 0.0, true, true, false, false, 1.0)
		g4 += 1
	for i in 2400:
		e4.step(DT, s4, 0.0, true, false, false, false, 1.0)
	e4.take_blowdown()
	for i in 4800:
		e4.step(DT, s4, 0.0, true, false, false, false, 1.0)
	var flow := e4.take_blowdown()
	var near := 0.0
	for off in [-300.0, -200.0, -100.0, 100.0, 200.0, 300.0]:
		near += _goertzel(flow, 2400.0 + off, 44100.0)
	near /= 6.0
	var over := _goertzel(flow, 2400.0, 44100.0) - near
	_row(tag + "no step-rate tone in the exhaust flow", "%.1f dB over its neighbours at 2,400 Hz" % over, "under 10 dB (half the emitted rate: 2,400 steps/s emit two values per step)", "DEFINITION", over < 10.0)


func _init() -> void:
	await process_frame
	var ids := ["honda_cbr250rr_mc14"]
	for a in OS.get_cmdline_user_args():
		if a.contains(","):
			ids = a.split(",")
		elif Presets.PRESETS.has(a):
			ids = [a]
	for id in ids:
		_check_bike(id)
	print("")
	print("%-54s | %-52s | %-62s | %-10s | %s" % ["check", "measured", "normal means", "basis", ""])
	for r in _rows:
		print("%-54s | %-52s | %-62s | %-10s | %s" % [r[0], r[1], r[2], r[3], "PASS" if r[4] else "FAIL"])
	print("bike_normal_test: %s (%d failures of %d checks)" % ["PASSED" if _fails == 0 else "FAILED", _fails, _rows.size()])
	quit(1 if _fails > 0 else 0)
