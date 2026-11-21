extends SceneTree

# t_4054abd5 run83 — IDLE ROUGH quantification (Yves symptom 1).
# Crank -> closed throttle 20 s, gate-style. Logs rpm/overrun/air/trim trace,
# last-6-s rpm stats, per-cylinder net IMEP equality, overrun toggle count.
const DT := 1.0 / 60.0
const PRESETS := ["honda_cbr1000rrr_sp", "kawasaki_h2r"]

func _init() -> void:
	await process_frame
	for name in PRESETS:
		_probe(name)
	quit(0)

func _probe(name: String) -> void:
	var spec: EngineSpec = DynoRunner.spec_for(name)
	var sim := EngineSim.new()
	sim.audio_enabled = false
	sim.physics_dt = 1.0 / 2400.0
	sim.fuel.set_kind(spec.fuel)
	var target := spec.idle_target_rpm
	var guard := 0
	while (not sim.running or sim.rpm < target * 1.5) and guard < 40 * 2400:
		sim.step(sim.physics_dt, spec, 0.0, true, true, false, false, 1.0)
		guard += 1
	print("== %s idle target %.0f (cranked %.2f s to catch)" % [name, target, guard / 2400.0])
	var samples: Array[float] = []
	var imep_sum := [0.0, 0.0, 0.0, 0.0]
	var imep_n := [0, 0, 0, 0]
	var imep_sq := [0.0, 0.0, 0.0, 0.0]
	var toggles := 0
	var prev_overrun := false
	var t := 0.0
	var frames := int(20.0 * 60.0)
	for frame in frames:
		for i in 2400 / 60:
			sim.step(sim.physics_dt, spec, 0.0, true, false, false, false, 1.0)
		t += DT
		var ov := sim.ecu.overrun()
		if ov != prev_overrun:
			toggles += 1
		prev_overrun = ov
		if frame >= int(14.0 * 60.0):
			samples.append(sim.rpm)
			for ci in mini(4, sim.cylinders.size()):
				var v: float = sim.cylinders[ci].last_imep / 1e5 # bar
				imep_sum[ci] += v
				imep_sq[ci] += v * v
				imep_n[ci] += 1
		if frame % 15 == 0:
			print("t %5.2f rpm %7.0f overrun %s air %6.3f trim %6.2f fuel %7.2f g/s tq %7.1f" % [
				t, sim.rpm, ov, sim.ecu.air_factor(), sim.ecu.trim, sim.fuel_flow * 1000.0, sim.torque])
	var mean := 0.0
	for v in samples:
		mean += v
	mean /= samples.size()
	var variance := 0.0
	var lo := 1e9
	var hi := -1e9
	for v in samples:
		variance += (v - mean) * (v - mean)
		lo = minf(lo, v)
		hi = maxf(hi, v)
	var spread := sqrt(variance / samples.size())
	print("last-6s: mean %.0f rpm (%.1f%% off target), std %.0f rpm (%.1f%%), min %.0f max %.0f, overrun toggles %d/20s" % [
		mean, (mean - target) / target * 100.0, spread, spread / target * 100.0, lo, hi, toggles])
	for ci in 4:
		if imep_n[ci] > 0:
			var m: float = imep_sum[ci] / imep_n[ci]
			var sd: float = sqrt(maxf(imep_sq[ci] / imep_n[ci] - m * m, 0.0))
			print("cyl%d net IMEP mean %.3f bar, cycle-to-cycle std %.3f bar (n=%d)" % [ci + 1, m, sd, imep_n[ci]])
