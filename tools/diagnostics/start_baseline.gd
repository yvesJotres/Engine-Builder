extends SceneTree

# Baseline of how every preset starts, with each preset's own idle air and the default starter. Read-only: nothing is written.
# Run: godot --headless --path . -s tools/diagnostics/start_baseline.gd -- preset_a preset_b ...      (or "all")
# crank=<N.m> as an extra argument cranks with ignition on at that starter torque and prints the rpm every 0.1 s for 2 s.
# dry=1 as an extra argument cranks with ignition off (pure cranking speed, compression and friction only).

const HOLD_S := 1.0


func _init() -> void:
	var presets: Array = []
	var crank := -1.0
	var dry := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("crank="):
			crank = float(a.substr(6))
		elif a == "dry=1":
			dry = true
		elif a == "all":
			var d := DirAccess.open("res://assets/engines")
			for f in d.get_files():
				if f.ends_with(".json"):
					presets.append(f.get_basename())
		else:
			presets.append(a)
	presets.sort()
	for id in presets:
		if crank >= 0.0 or dry:
			_trace(id, crank, dry)
		else:
			_metrics(id)
	quit(0)


func _sim(spec: EngineSpec) -> EngineSim:
	var sim := EngineSim.new()
	sim.fuel.set_kind(spec.fuel)
	sim.physics_dt = 1.0 / 2400.0
	return sim


func _metrics(id: String) -> void:
	var spec := DynoRunner.spec_for(id)
	if OS.get_environment("FLY") != "":
		spec.flywheel_kg *= float(OS.get_environment("FLY")) # diagnostic: scale the flywheel mass
	var sim := _sim(spec)
	var t := 0.0
	var t_fire := -1.0
	var peak := 0.0
	var t_peak := 0.0
	var low_after := 1e9
	var settle := -1.0
	var inside := -1.0
	var target := spec.idle_target_rpm
	while t < 8.0:
		sim.step(sim.physics_dt, spec, 0.0, true, t < HOLD_S, false, false, 1.0)
		if t_fire < 0.0 and sim.running:
			t_fire = t
		if sim.rpm > peak:
			peak = sim.rpm
			t_peak = t
			low_after = 1e9
		elif t > t_peak:
			low_after = minf(low_after, sim.rpm)
		if t_fire >= 0.0 and settle < 0.0:
			if absf(sim.rpm - target) < 0.08 * target:
				if inside < 0.0:
					inside = t
				elif t - inside >= 0.5:
					settle = inside
			else:
				inside = -1.0
		t += sim.physics_dt
	print("%-26s target %5.0f | first firing (running) %.2f s | peak %5.0f at %.2f s | low %5.0f | settled %s | rpm at 8 s %5.0f" % [
		id, target, t_fire, peak, t_peak, low_after, ("%.2f s" % settle) if settle >= 0.0 else "never", sim.rpm])


func _trace(id: String, torque: float, dry: bool) -> void:
	var spec := DynoRunner.spec_for(id)
	if torque >= 0.0:
		spec.starter_torque_nm = torque
	var sim := _sim(spec)
	var line := "%-24s starter %s ignition %s rpm/0.1s:" % [id, "default" if torque < 0.0 else "%.0f N.m" % torque, "off" if dry else "on"]
	var t := 0.0
	var next := 0.0
	while t < 2.0:
		sim.step(sim.physics_dt, spec, 0.0, not dry, t < 1.5, false, false, 1.0)
		if t >= next:
			line += " %.0f" % sim.rpm
			next += 0.1
		t += sim.physics_dt
	print(line)
