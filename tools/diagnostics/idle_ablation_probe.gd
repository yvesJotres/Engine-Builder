extends SceneTree

# t_09aa4923 round-3 idle ablation: idle_rough_probe.gd logic with spec overrides, 12 s window.
# Usage: godot --headless --path . -s res://tools/diagnostics/idle_ablation_probe.gd -- <preset> [key=value ...]

func _init() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var name: String = args[0] if args.size() > 0 else "honda_cbr1000rrr_sp"
	var spec: EngineSpec = DynoRunner.spec_for(name)
	for i in range(1, args.size()):
		var kv: PackedStringArray = args[i].split("=")
		if kv[1] == "true" or kv[1] == "false":
			spec.set(kv[0], kv[1] == "true")
		else:
			spec.set(kv[0], float(kv[1]))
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
	for frame in int(12.0 * 60.0):
		for i in 2400 / 60:
			sim.step(sim.physics_dt, spec, 0.0, true, false, false, false, 1.0)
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
	print("IDLE %s overrides=[%s] last-6s mean %.0f rpm std %.0f min %.0f max %.0f toggles %d stalled_at %.2f" % [
		name, " ".join(args.slice(1)), mean, spread, lo, hi, toggles, stalled_at])
	quit(0)
