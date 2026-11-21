extends SceneTree

# Boost against time at full throttle from a held engine speed: what the turbo model builds at each rpm and how fast, and the crank torque
# that goes with it. The engine is held at the rpm (as the audio lab's sweep does), so this is the boost model alone, not the car accelerating.
# Run: godot --headless --path . -s res://tools/diagnostics/boost_probe.gd -- preset=bugatti_centodieci rpms=1500,2000,3000,4000,6000


func _init() -> void:
	await process_frame
	var preset_id := "bugatti_centodieci"
	var rpms := [1500.0, 2000.0, 3000.0, 4000.0, 6000.0]
	for a in OS.get_cmdline_user_args():
		var parts := a.split("=", true, 1)
		if parts.size() == 2 and parts[0] == "preset":
			preset_id = parts[1]
		elif parts.size() == 2 and parts[0] == "rpms":
			rpms = []
			for r in parts[1].split(","):
				rpms.append(float(r))
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[preset_id]:
		spec.set(key, Presets.PRESETS[preset_id][key])
	print("%s: max boost %.2f, spool time %.2f s, compressor map '%s', electric %s" % [preset_id, spec.max_boost_ratio, spec.boost_spool_time, spec.compressor_map_id, str(spec.electric_compressor)])
	print("%6s | boost after: %s | %s" % ["rpm", "  0.25 s   0.5 s     1 s     2 s     4 s", "torque N.m at 4 s (naturally aspirated at the same rpm in brackets)"])
	for rpm in rpms:
		var row := []
		var torque := 0.0
		for trial in 2:
			var sim := EngineSim.new()
			sim.physics_dt = 1.0 / 2400.0
			sim.fuel.set_kind(spec.fuel)
			var s := spec
			if trial == 1:
				s = spec.duplicate()
				s.max_boost_ratio = 1.0 # the same engine with no boost, for the torque beside it
			var guard := 0
			while (not sim.running or sim.rpm < s.idle_target_rpm * 1.5) and guard < 40 * 2400:
				sim.step(sim.physics_dt, s, 0.0, true, true, false, false, 1.0)
				guard += 1
			var samples := {}
			var acc := 0.0
			var n := 0
			var steps := int(4.0 / sim.physics_dt)
			for i in steps:
				sim.omega = rpm * TAU / 60.0
				sim.rpm = rpm
				sim.step(sim.physics_dt, s, 1.0, true, false, true, false, 1.0)
				var t := float(i + 1) * sim.physics_dt
				for mark in [0.25, 0.5, 1.0, 2.0, 4.0]:
					if absf(t - mark) < sim.physics_dt * 0.5:
						samples[mark] = sim.intake.boost_ratio
				if t > 3.0:
					acc += sim.torque
					n += 1
			if trial == 0:
				for mark in [0.25, 0.5, 1.0, 2.0, 4.0]:
					row.append("%6.2f " % samples.get(mark, NAN))
				torque = acc / maxf(n, 1)
			else:
				row.append("%7.0f (%.0f)" % [torque, acc / maxf(n, 1)])
		print("%6.0f | %s | %s" % [rpm, " ".join(row.slice(0, 5)), row[5]])
	quit()
