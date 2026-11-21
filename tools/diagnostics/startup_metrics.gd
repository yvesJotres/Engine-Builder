extends SceneTree

# One line per configuration: how a start goes. t_fire: seconds from the starter engaging to the first rpm above FIRE_RPM; peak rpm and when; lowest rpm after the peak;
# settle: first time the speed stays within 8 percent of the idle target for 0.5 s.
# Run: godot --headless --path . -s tools/diagnostics/startup_metrics.gd -- honda_cbr150r_k45r idle_air_scale starter_torque_nm [hold_s]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var spec := DynoRunner.spec_for(args[0])
	spec.idle_air_scale = float(args[1])
	spec.starter_torque_nm = float(args[2])
	var hold := float(args[3]) if args.size() > 3 else 1.0
	var sim := EngineSim.new()
	sim.fuel.set_kind(spec.fuel)
	sim.physics_dt = 1.0 / 2400.0
	var t := 0.0
	var t_fire := -1.0
	var peak := 0.0
	var t_peak := 0.0
	var low_after := 1e9
	var settle := -1.0
	var inside_since := -1.0
	var target := spec.idle_target_rpm
	while t < 8.0:
		sim.step(sim.physics_dt, spec, 0.0, true, t < hold, false, false, 1.0)
		if t_fire < 0.0 and sim.rpm > 400.0:
			t_fire = t
		if sim.rpm > peak:
			peak = sim.rpm
			t_peak = t
			low_after = 1e9
		elif t > t_peak:
			low_after = minf(low_after, sim.rpm)
		if t_fire >= 0.0 and settle < 0.0:
			if absf(sim.rpm - target) < 0.08 * target:
				if inside_since < 0.0:
					inside_since = t
				elif t - inside_since >= 0.5:
					settle = inside_since
			else:
				inside_since = -1.0
		t += sim.physics_dt
	print("idle_air_scale %.2f starter %5.1f N.m: first firing %.2f s, peak %5.0f rpm at %.2f s, lowest after the peak %5.0f rpm, settled within 8%% at %s, rpm at 8 s %.0f" % [
		float(args[1]), float(args[2]), t_fire, peak, t_peak, low_after, ("%.2f s" % settle) if settle >= 0.0 else "never", sim.rpm])
	quit(0)
