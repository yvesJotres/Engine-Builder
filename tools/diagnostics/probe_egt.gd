extends SceneTree

# Exhaust gas temperature the sim reports (what the exhaust sound is given) at held speeds and throttles.
# Run: godot --headless --path . -s tools/diagnostics/probe_egt.gd -- kawasaki_ninja_300


func _init() -> void:
	var spec := DynoRunner.spec_for(OS.get_cmdline_user_args()[0])
	print("rpm, throttle, EGT C, speed of sound in the pipe m/s (gamma 1.3, R 287)")
	for point in [[1400.0, 0.0], [1800.0, 0.12], [5000.0, 0.5], [8000.0, 1.0], [11000.0, 1.0]]:
		var sim := EngineSim.new()
		sim.fuel.set_kind(spec.fuel)
		var frames := 0
		while not sim.running and frames < 3600:
			sim.step(1.0 / 60.0, spec, 0.0, true, true, false, false, 1.0)
			frames += 1
		sim.physics_dt = 1.0 / 2400.0
		for i in int(4.0 * 2400.0):
			sim.omega = point[0] * TAU / 60.0
			sim.rpm = point[0]
			sim.step(sim.physics_dt, spec, point[1], true, false, false, false, 1.0)
		var t_c := sim.exhaust_temp_c()
		print("%5.0f  %.2f  %6.0f  %5.0f" % [point[0], point[1], t_c, sqrt(1.3 * 287.0 * (t_c + 273.15))])
	quit(0)
