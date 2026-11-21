extends SceneTree

# The turbo loop at full throttle and a held rpm: charge temperature, turbine pressure ratio and crank torque, with and without the cooler
# and the turbine's back-pressure. Diagnostic only.
# Run: godot --headless --path . -s res://tools/diagnostics/charge_loop_probe.gd -- preset=amg_v6_w17 rpm=6000 cooler=0.65 drop=0.1

func _init() -> void:
	await process_frame
	var id := "amg_v6_w17"
	var rpm := 6000.0
	var cooler := 0.0
	var drop := 0.0
	for a in OS.get_cmdline_user_args():
		var p := a.split("=", true, 1)
		if p.size() == 2:
			match p[0]:
				"preset": id = p[1]
				"rpm": rpm = float(p[1])
				"cooler": cooler = float(p[1])
				"drop": drop = float(p[1])
	for variant in ["cooler off", "cooler on"]:
		var spec := EngineSpec.new()
		for k in Presets.PRESETS[id]:
			spec.set(k, Presets.PRESETS[id][k])
		if variant == "cooler on":
			spec.intercooler_effectiveness = cooler
			spec.intercooler_pressure_drop = drop
		else:
			spec.intercooler_effectiveness = 0.0
			spec.intercooler_pressure_drop = 0.0
		var sim := EngineSim.new()
		sim.physics_dt = 1.0 / 2400.0
		sim.fuel.set_kind(spec.fuel)
		var g := 0
		while (not sim.running or sim.rpm < spec.idle_target_rpm * 1.5) and g < 96000:
			sim.step(sim.physics_dt, spec, 0.0, true, true, false, false, 1.0)
			g += 1
		var acc := 0.0
		var n := 0
		for i in int(4.0 / sim.physics_dt):
			sim.omega = rpm * TAU / 60.0
			sim.rpm = rpm
			sim.step(sim.physics_dt, spec, 1.0, true, false, true, false, 1.0)
			if float(i) * sim.physics_dt > 3.0:
				acc += sim.torque
				n += 1
		print("%s %-10s boost %.2f charge %.0f K turbine PR %.2f (gauge %.0f kPa) manifold %.0f kPa torque %.0f N.m" % [id, variant, sim.intake.boost_ratio, sim.intake.charge_temp_k, sim.turbine_pr, sim.turbine_gauge_pa / 1000.0, sim.intake.pressure / 1000.0, acc / maxf(n, 1)])
	quit(0)
