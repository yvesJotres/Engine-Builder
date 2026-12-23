extends SceneTree
# temporary: why cut_pop / limiter_backfire / live idle / itb node tests moved. Prints gas state per cycle.
const DT := 1.0 / 60.0


func _load(id: String) -> EngineSpec:
	var s := EngineSpec.new()
	for k in Presets.PRESETS[id]:
		s.set(k, Presets.PRESETS[id][k])
	if "seats" in OS.get_cmdline_user_args(): # 0.87 seat/head over the bench head's 33.7/36
		s.intake_valve_mm *= 0.87 * 36.0 / 33.7
		s.exhaust_valve_mm *= 0.87 * 36.0 / 33.7
	return s


func _sim(spec: EngineSpec, solver: bool) -> EngineSim:
	var sim := EngineSim.new()
	sim.audio_enabled = false
	if solver:
		sim.exhaust_solver = true
	sim.set_audio_layout(ExhaustLayout.build(spec), spec.cylinders)
	return sim


func _row(tag: String, sim: EngineSim) -> void:
	var c: Cylinder = sim.cylinders[0]
	print("%s rpm %.0f egt %.0f K resid %.3f fresh %.1f mg lambda %.3f unburnt %.3f mg pops %d" % [tag, sim.rpm, c.exhaust_temp,
		EngineMetrics.residual_fraction(sim), c.last_fresh_kg * 1e6, c.last_lambda, c.fuel_unburnt_kg * 1e6, sim.backfire_count])


func _init() -> void:
	await process_frame
	var spec := _load("honda_cbr1000rrr_sp")
	spec.quickshifter = true
	var sim := _sim(spec, false)
	for i in 180:
		sim.step(DT, spec, 0.0, true, true, false, false, 1.0)
	sim.gear.gear = 0
	sim.clutch_pull = 1.0
	var red := spec.redline_rpm
	spec.redline_rpm = 22000.0
	for i in 1200:
		sim.step(DT, spec, 1.0, true, false, false, false, 1.0)
	spec.redline_rpm = red
	_row("hot", sim)
	var thr := 0.45
	for a in OS.get_cmdline_user_args():
		if a.begins_with("thr="):
			thr = float(a.substr(4))
	for i in 60:
		sim.step(DT, spec, thr, true, false, false, false, 1.0)
	_row("before shift", sim)
	print("trigger ", sim.ecu.trigger_quickshifter(spec))
	for i in 40:
		sim.step(DT, spec, 1.0, true, false, false, false, 1.0)
		if i < 3:
			_row("  cut %d T %.0f limiter %s" % [i, sim.cylinders[0].temp, sim.intake.limiter_cut], sim)
	for i in 120:
		sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
	for i in 300:
		var b := sim.backfire_count
		sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
		if i % 100 == 0 or i == 299:
			_row("  idle %d" % i, sim)
	for id in ["honda_cbr150r", "honda_cbr250rr", "kawasaki_zx25r"]:
		var sp := _load(id)
		var s := _sim(sp, true)
		var lo := 1e9
		var hi := 0.0
		var rlo := 1e9
		var rhi := 0.0
		for f in 600:
			s.step(DT, sp, 0.0, true, f < 90, false, false, 1.0)
			if f >= 300:
				rlo = minf(rlo, s.rpm)
				rhi = maxf(rhi, s.rpm)
				for c in sp.cylinders:
					var p := s.exhaust.port_pressure(c) / Cylinder.P0
					lo = minf(lo, p)
					hi = maxf(hi, p)
		print("%s idle port %.3f to %.3f atm, rpm %.0f to %.0f" % [id, lo, hi, rlo, rhi])
	quit()
