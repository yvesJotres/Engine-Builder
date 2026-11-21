extends SceneTree

# t_64c477db Q2: seat-overlap sweep at closed throttle. Varies exhaust centreline
# (duration held) so seat overlap = evc - ivo sweeps ~16.5..66.5 deg; the HRC-2024
# fit (52.9 deg) is the factory anchor. idle_ablation_probe.gd protocol: starter
# spin-up, 12 s closed-throttle window, last-6s rpm stats, stall detection.
# Also dumps the idle charge ledger (fresh mg, residual fraction, overlap push-back).
# Measurement only. Run: godot --headless --path . -s res://tools/diagnostics/overlap_idle_sweep.gd -- [preset]

func _init() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var name: String = args[0] if args.size() > 0 else "honda_cbr1000rrr_sp"
	print("preset=%s overlap sweep: exhaust_centre_deg varied, durations held at shipped values" % name)
	print("ecl_deg overlap_seat_deg mean_rpm std_rpm min_rpm max_rpm toggles stalled_at fresh_mg resid_frac ovpush_mg")
	# shipped anchor first, then the sweep, then the HRC-2024 factory fit anchor
	var points: Array[Dictionary] = [
		{"label": "shipped", "ov": {}},
		{"label": "ecl230", "ov": {"exhaust_centre_deg": 230.0}},
		{"label": "ecl240", "ov": {"exhaust_centre_deg": 240.0}},
		{"label": "ecl260", "ov": {"exhaust_centre_deg": 260.0}},
		{"label": "ecl270", "ov": {"exhaust_centre_deg": 270.0}},
		{"label": "ecl280", "ov": {"exhaust_centre_deg": 280.0}},
		{"label": "hrc2024", "ov": {"intake_centre_deg": 465.0, "intake_duration_deg": 272.4, "intake_duration_050_deg": 238.95,
			"exhaust_centre_deg": 250.5, "exhaust_duration_deg": 262.44, "exhaust_duration_050_deg": 230.21}},
	]
	for pt in points:
		var spec := EngineSpec.new()
		for k in Presets.PRESETS[name]:
			if k in spec:
				spec.set(k, Presets.PRESETS[name][k])
		for k in pt["ov"]:
			spec.set(k, pt["ov"][k])
		var overlap := spec.exhaust_close_deg() - spec.intake_open_deg()
		var sim := EngineSim.new()
		sim.audio_enabled = false
		sim.physics_dt = 1.0 / 2400.0
		sim.fuel.set_kind(spec.fuel)
		var target := spec.idle_target_rpm
		var guard := 0
		while (not sim.running or sim.rpm < target * 1.5) and guard < 40 * 2400:
			sim.step(sim.physics_dt, spec, 0.0, true, true, false, false, 1.0)
			guard += 1
		var samples: Array[float] = []
		var toggles := 0
		var prev_overrun := false
		var stalled_at := -1.0
		var t := 0.0
		var ov_prev := 0.0
		var ov_peak := 0.0
		for frame in int(12.0 * 60.0):
			for i in 2400 / 60:
				sim.step(sim.physics_dt, spec, 0.0, true, false, false, false, 1.0)
				if sim.cylinders.size() > 0:
					var ov: float = sim.cylinders[0]._overlap_out
					if ov < ov_prev - 1e-12:
						ov_peak = maxf(ov_peak, ov_prev)
					ov_prev = ov
			t += 1.0 / 60.0
			var ov := sim.ecu.overrun()
			if ov != prev_overrun:
				toggles += 1
			prev_overrun = ov
			if sim.rpm < 100.0 and stalled_at < 0.0 and t > 1.0:
				stalled_at = t
			if frame >= int(6.0 * 60.0):
				samples.append(sim.rpm)
		var mean := 0.0
		for v in samples:
			mean += v
		mean /= maxf(float(samples.size()), 1.0)
		var variance := 0.0
		var lo := 1e9
		var hi := -1e9
		for v in samples:
			variance += (v - mean) * (v - mean)
			lo = minf(lo, v)
			hi = maxf(hi, v)
		var spread := sqrt(variance / maxf(float(samples.size()), 1.0))
		var fresh := 0.0
		var resid := 0.0
		for c in sim.cylinders:
			fresh += c.last_fresh_kg
			resid += c.last_residual_fraction
		fresh = fresh / maxf(float(sim.cylinders.size()), 1.0) * 1e6
		resid /= maxf(float(sim.cylinders.size()), 1.0)
		print("%.1f %.2f %.0f %.0f %.0f %.0f %d %.2f %.1f %.3f %.2f # %s" % [
			spec.exhaust_centre_deg, overlap, mean, spread, lo, hi, toggles, stalled_at, fresh, resid, ov_peak * 1e6, pt["label"]])
	quit(0)
