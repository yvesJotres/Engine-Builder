extends SceneTree

# Where the air and the torque go at a held rpm and wide-open throttle: manifold pressure, back-pressure, indicated vs shaft torque, air flow against the
# displacement's theoretical flow (volumetric efficiency). Diagnostic only; key=value after the preset override spec fields.
# Run: godot --headless --path . -s res://tools/diagnostics/breathing_probe.gd -- yamaha_mt07 8750 runner_bore_mm=35


func _init() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var preset := args[0]
	var rpm := float(args[1])
	var spec := EngineSpec.new()
	for k in Presets.PRESETS[preset]:
		spec.set(k, Presets.PRESETS[preset][k])
	for i in range(2, args.size()):
		var kv := args[i].split("=")
		spec.set(kv[0], float(kv[1]))
	var sim := EngineSim.new()
	sim.physics_dt = 1.0 / 7200.0
	sim.fuel.set_kind(spec.fuel)
	var g := 0
	while (not sim.running or sim.rpm < spec.idle_target_rpm * 1.5) and g < 40 * 7200:
		sim.step(sim.physics_dt, spec, 0.0, true, true, false, false, 1.0)
		g += 1
	var air := 0.0
	var tq := 0.0
	var man := 0.0
	var n := 0
	for i in 7200 * 3:
		sim.omega = rpm * TAU / 60.0
		sim.rpm = rpm
		sim.step(sim.physics_dt, spec, 1.0, true, false, true, false, 1.0)
		if i > 7200:
			air += sim._carb_air_kg_s
			tq += sim.torque
			man += sim.intake.pressure
			n += 1
	air /= n
	tq /= n
	man /= n
	var rho := 101325.0 / (287.0 * 300.0)
	var theoretical := rho * spec.displacement_cc * 1e-6 * rpm / 120.0
	print("%s at %.0f rpm WOT: manifold %.1f kPa, air %.2f g/s, volumetric efficiency %.2f (vs ambient density), shaft torque %.1f N.m = %.1f hp crank, backpressure gauge %.1f kPa, FMEP-friction included in torque"
			% [preset, rpm, man / 1000.0, air * 1000.0, air / theoretical, tq, tq * rpm * TAU / 60.0 / 745.7, sim.backpressure_gauge_pa / 1000.0])
	quit(0)
