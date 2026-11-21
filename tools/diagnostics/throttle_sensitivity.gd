extends SceneTree

# Diagnostic only (nothing here may become a constant): how the engine at full throttle and held rpm responds to the total throttle
# area. It shows whether a preset's missing throttle size matters before anyone derives one. Not a fit to any dyno.
# Run: godot --headless --path . -s res://tools/diagnostics/throttle_sensitivity.gd -- preset=bugatti_centodieci rpm=6000 counts=1,2,4,8


func _init() -> void:
	await process_frame
	var preset_id := "bugatti_centodieci"
	var rpm := 6000.0
	var counts := [1, 2, 4, 8]
	var overrides := {} # key:value pairs applied on top of the preset, diagnostic only
	for a in OS.get_cmdline_user_args():
		var p := a.split("=", true, 1)
		if p.size() == 2 and p[0] == "preset":
			preset_id = p[1]
		elif p.size() == 2 and p[0] == "rpm":
			rpm = float(p[1])
		elif p.size() == 2 and p[0] == "set":
			for kv in p[1].split(","):
				var q := kv.split(":")
				overrides[q[0]] = float(q[1])
		elif p.size() == 2 and p[0] == "counts":
			counts = []
			for c in p[1].split(","):
				counts.append(int(c))
	print("%s at %.0f rpm, full throttle; throttle bore %.0f mm in the spec" % [preset_id, rpm, float(Presets.PRESETS[preset_id].get("throttle_bore_mm", 30.0))])
	print("%7s | %9s | %10s | %8s | %7s" % ["count", "area cm2", "manifold kPa", "boost", "N.m"])
	for count in counts:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[preset_id]:
			spec.set(key, Presets.PRESETS[preset_id][key])
		for k in overrides:
			spec.set(k, overrides[k])
		spec.throttle_count = count
		var sim := EngineSim.new()
		sim.physics_dt = 1.0 / 2400.0
		sim.fuel.set_kind(spec.fuel)
		var guard := 0
		while (not sim.running or sim.rpm < spec.idle_target_rpm * 1.5) and guard < 40 * 2400:
			sim.step(sim.physics_dt, spec, 0.0, true, true, false, false, 1.0)
			guard += 1
		var acc := 0.0
		var pr := 0.0
		var n := 0
		var steps := int(4.0 / sim.physics_dt)
		for i in steps:
			sim.omega = rpm * TAU / 60.0
			sim.rpm = rpm
			sim.step(sim.physics_dt, spec, 1.0, true, false, true, false, 1.0)
			if float(i) * sim.physics_dt > 3.0:
				acc += sim.torque
				pr += sim.intake.pressure
				n += 1
		var area: float = PI * pow(spec.throttle_bore_mm * 0.0005, 2.0) * count * 10000.0
		print("%7d | %9.1f | %10.1f | %8.2f | %7.0f" % [count, area, pr / maxf(n, 1) / 1000.0, sim.intake.boost_ratio, acc / maxf(n, 1)])
	quit(0)
