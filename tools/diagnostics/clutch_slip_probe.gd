extends SceneTree

# Does the clutch slip under full throttle? Starts the bike in a gear at a given speed with the clutch engaged and holds wide-open throttle for a while, then reports
# the mean and worst slip of the clutch (engine rpm against the input shaft's rpm times the primary ratio) and how long the clutch was at its torque limit.
# Diagnostic only. Run: godot --headless --path . -s res://tools/diagnostics/clutch_slip_probe.gd -- honda_cbr250rr_2020 3 12

func _init() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var preset := args[0]
	var gear := int(args[1])
	var seconds := float(args[2]) if args.size() > 2 else 8.0
	var spec := EngineSpec.new()
	for k in Presets.PRESETS[preset]:
		spec.set(k, Presets.PRESETS[preset][k])
	var sim := EngineSim.new()
	sim.physics_dt = 1.0 / 2400.0
	sim.fuel.set_kind(spec.fuel)
	var g := 0
	while (not sim.running or sim.rpm < spec.idle_target_rpm * 1.5) and g < 40 * 2400:
		sim.step(sim.physics_dt, spec, 0.0, true, true, false, false, 1.0)
		g += 1
	# a road speed that puts the engine near 6,000 rpm in this gear, clutch engaged
	var ratio: float = spec.primary_ratio * float(spec.gear_ratios[gear - 1]) * spec.final_drive
	sim.speed = 6000.0 * TAU / 60.0 / ratio * EngineSim.tire_radius_m(spec)
	sim.gear.gear = gear
	sim.clutch_engage = 1.0
	sim.clutch_pull = 0.0
	var cap := sim.clutch_capacity(spec)
	var steps := int(seconds / sim.physics_dt)
	var slip_sum := 0.0
	var slip_max := 0.0
	var at_limit := 0
	var n := 0
	var rpm_at := {}
	for i in steps:
		sim.step(sim.physics_dt, spec, 1.0, true, false, false, false, 1.0)
		var slip_rpm: float = (sim.omega - sim.gearbox_input_omega * spec.primary_ratio) * 60.0 / TAU
		if sim.rpm > 2000.0:
			slip_sum += slip_rpm
			slip_max = maxf(slip_max, slip_rpm)
			if absf(sim._gearbox_transfer) >= cap * 0.98:
				at_limit += 1
			n += 1
		var sec := int(float(i) * sim.physics_dt)
		if not rpm_at.has(sec):
			rpm_at[sec] = [sim.rpm, slip_rpm, sim.speed * 3.6]
	print("%s gear %d, clutch capacity %.1f N.m: mean slip %.0f rpm, worst %.0f rpm, at the torque limit %.1f%% of steps; engine rpm / slip rpm / km/h by second: %s"
			% [preset, gear, cap, slip_sum / maxf(n, 1), slip_max, 100.0 * float(at_limit) / maxf(n, 1), str(rpm_at.keys().map(func(k): return "%d:%.0f/%.0f/%.0f" % [k, rpm_at[k][0], rpm_at[k][1], rpm_at[k][2]]))])
	quit(0)
