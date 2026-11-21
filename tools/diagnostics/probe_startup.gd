extends SceneTree

# The first seconds of a start: rpm, manifold pressure, the ECU's idle-air valve (log of the air multiplier) and spark trim, the starter held for hold_s then released.
# manual_air (third argument, optional) holds the idle air at that factor for the whole start, a diagnostic that takes the start boost out.
# idle_air_scale (fourth argument, optional) sets the spec's idle bypass factor, to find the one at which the engine idles at its target on its own.
# Run: godot --headless --path . -s tools/diagnostics/probe_startup.gd -- honda_cbr150r_k45r [hold_s] [manual_air or -1] [idle_air_scale]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var spec := DynoRunner.spec_for(args[0])
	var hold := float(args[1]) if args.size() > 1 else 5.0
	var sim := EngineSim.new()
	if args.size() > 2 and float(args[2]) > 0.0:
		sim.ecu.manual_air = float(args[2])
	if args.size() > 3:
		spec.idle_air_scale = float(args[3])
	sim.fuel.set_kind(spec.fuel)
	sim.physics_dt = 1.0 / 2400.0
	print("preset %s idle target %.0f rpm, starter held %.1f s" % [args[0], spec.idle_target_rpm, hold])
	print("t_s  rpm  manifold_kPa  idle_air_log  trim_deg  lambda")
	var t := 0.0
	var next := 0.0
	while t < 5.0:
		sim.step(sim.physics_dt, spec, 0.0, true, t < hold, false, false, 1.0)
		if t >= next:
			print("%.1f  %5.0f  %6.1f  %5.2f  %5.1f  %.2f" % [t, sim.rpm, sim.intake.pressure / 1000.0, sim.ecu._air_log, sim.ecu.trim, sim.o2_lambda()])
			next += 0.2
		t += sim.physics_dt
	quit(0)
