extends SceneTree

# The idle at a closed throttle, second by second: rpm, the idle-air valve's log-multiplier, the spark trim and the manifold
# pressure, to see which control loop is moving when the idle hunts. Cranked from cold as idle_hold_test does.
# Run: godot --headless --path . -s res://tools/diagnostics/idle_probe.gd -- preset=kawasaki_zx25r seconds=24


func _init() -> void:
	await process_frame
	var preset_id := "kawasaki_zx25r"
	var seconds := 24.0
	var air_scale := 1.0
	var manual_air := -1.0
	for a in OS.get_cmdline_user_args():
		var parts := a.split("=", true, 1)
		if parts.size() == 2 and parts[0] == "preset":
			preset_id = parts[1]
		elif parts.size() == 2 and parts[0] == "seconds":
			seconds = float(parts[1])
		elif parts.size() == 2 and parts[0] == "air_scale":
			air_scale = float(parts[1])
		elif parts.size() == 2 and parts[0] == "manual_air":
			manual_air = float(parts[1]) # hold the idle air at this factor: the spark loop works alone
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[preset_id]:
		spec.set(key, Presets.PRESETS[preset_id][key])
	spec.idle_air_scale *= air_scale # experiment: the preset's idle air, scaled
	var sim := EngineSim.new()
	sim.physics_dt = 1.0 / 2400.0
	sim.fuel.set_kind(spec.fuel)
	sim.ecu.manual_air = manual_air
	var guard := 0
	while (not sim.running or sim.rpm < spec.idle_target_rpm * 1.5) and guard < 40 * 2400:
		sim.step(sim.physics_dt, spec, 0.0, true, true, false, false, 1.0)
		guard += 1
	print("%s: idle target %.0f rpm, caught at %.2f s" % [preset_id, spec.idle_target_rpm, guard / 2400.0])
	print("%6s %7s %8s %8s %10s" % ["t s", "rpm", "air_log", "trim deg", "manifold"])
	var rpms: Array[float] = []
	var airs: Array[float] = []
	var steps := int(seconds * 60.0)
	for frame in steps:
		for i in 2400 / 60:
			sim.step(sim.physics_dt, spec, 0.0, true, false, false, false, 1.0)
		rpms.append(sim.rpm)
		airs.append(sim.ecu._air_log)
		if frame % 15 == 0:
			var pm: float = sim.intake.manifold_pressure if "manifold_pressure" in sim.intake else NAN
			print("%6.2f %7.0f %8.3f %8.2f %10.0f" % [frame / 60.0, sim.rpm, sim.ecu._air_log, sim.ecu.trim, pm])
	# from 8 s on: mean and swing of rpm and of the air valve, and the lag from the air valve's swing to the rpm's
	var from := int(8.0 * 60.0)
	var r_mean := 0.0
	var a_mean := 0.0
	for i in range(from, steps):
		r_mean += rpms[i]
		a_mean += airs[i]
	r_mean /= (steps - from)
	a_mean /= (steps - from)
	var r_amp := 0.0
	var a_amp := 0.0
	for i in range(from, steps):
		r_amp = maxf(r_amp, absf(rpms[i] - r_mean))
		a_amp = maxf(a_amp, absf(airs[i] - a_mean))
	var best_lag := 0
	var best := -INF
	for lag in range(0, 200):
		var acc := 0.0
		for i in range(from, steps - 200):
			acc += (airs[i] - a_mean) * (rpms[i + lag] - r_mean)
		if acc > best:
			best = acc
			best_lag = lag
	# the speed averaged over half a second: the ripple inside each firing cycle is real and is not the idle hunting
	var avg: Array[float] = []
	for i in steps:
		var acc := 0.0
		var cnt := 0
		for j in range(maxi(0, i - 29), i + 1):
			acc += rpms[j]
			cnt += 1
		avg.append(acc / cnt)
	var av_amp := 0.0
	var av_mean := 0.0
	for i in range(from, steps):
		av_mean += avg[i]
	av_mean /= (steps - from)
	for i in range(from, steps):
		av_amp = maxf(av_amp, absf(avg[i] - av_mean))
	print("AVERAGED (0.5 s): mean %.0f, swing +-%.0f rpm (%.1f%% of target)" % [av_mean, av_amp, 100.0 * av_amp / spec.idle_target_rpm])
	# settling: the last moment the (averaged) idle was more than 3% off its target, and the largest overshoot after the first second
	var last_out := 0.0
	var peak_dev := 0.0
	for i in steps:
		var dev := absf(avg[i] - spec.idle_target_rpm) / spec.idle_target_rpm
		if dev > 0.03:
			last_out = i / 60.0
		if i >= 60:
			peak_dev = maxf(peak_dev, dev)
	var w_lo := 1e9
	var w_hi := -1e9
	for i in range(mini(120, steps), mini(600, steps)): # the window bike_normal_test judges: 2 s to 10 s after the catch
		w_lo = minf(w_lo, rpms[i])
		w_hi = maxf(w_hi, rpms[i])
	print("WINDOW 2-10 s: %.0f to %.0f rpm (%.0f%% of target wide)" % [w_lo, w_hi, 100.0 * (w_hi - w_lo) / spec.idle_target_rpm])
	print("SETTLE: last more than 3%% off the target at %.2f s; largest deviation after 1 s %.1f%%" % [last_out, peak_dev * 100.0])
	print("from 8 s: rpm mean %.0f, swing +-%.0f; air_log mean %.3f, swing +-%.3f; rpm follows the air valve by %.2f s" % [r_mean, r_amp, a_mean, a_amp, best_lag / 60.0])
	quit()
