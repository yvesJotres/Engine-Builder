extends SceneTree

# Does the idle air change the engine's power off idle? Wide-open crank torque at held rpm for two idle_air_scale values.
# Run: godot --headless --path . -s res://tools/diagnostics/air_scale_torque.gd -- preset=kawasaki_zx25r scales=1.0,0.7


func _init() -> void:
	await process_frame
	var preset_id := "kawasaki_zx25r"
	var scales := [1.0, 0.7]
	for a in OS.get_cmdline_user_args():
		var parts := a.split("=", true, 1)
		if parts.size() == 2 and parts[0] == "preset":
			preset_id = parts[1]
		elif parts.size() == 2 and parts[0] == "scales":
			scales = []
			for s in parts[1].split(","):
				scales.append(float(s))
	print("%s: wide-open crank torque, N·m" % preset_id)
	print("%8s %s" % ["rpm", " ".join(scales.map(func(s): return "%9s" % ("scale " + str(s))))])
	for rpm in [3000.0, 6000.0, 9000.0, 12000.0, 15000.0]:
		var row := []
		for scale in scales:
			var spec := EngineSpec.new()
			for key in Presets.PRESETS[preset_id]:
				spec.set(key, Presets.PRESETS[preset_id][key])
			spec.idle_air_scale *= scale
			var sim := EngineSim.new()
			sim.physics_dt = 1.0 / 2400.0
			sim.fuel.set_kind(spec.fuel)
			var guard := 0
			while (not sim.running or sim.rpm < spec.idle_target_rpm * 1.5) and guard < 40 * 2400:
				sim.step(sim.physics_dt, spec, 0.0, true, true, false, false, 1.0)
				guard += 1
			var acc := 0.0
			var n := 0
			for i in int(5.0 / sim.physics_dt):
				sim.omega = rpm * TAU / 60.0
				sim.rpm = rpm
				sim.step(sim.physics_dt, spec, 1.0, true, false, true, false, 1.0)
				if i >= int(2.0 / sim.physics_dt):
					acc += sim.torque
					n += 1
			row.append(acc / n)
		print("%8.0f %s" % [rpm, " ".join(row.map(func(t): return "%9.2f" % t))])
	quit()
