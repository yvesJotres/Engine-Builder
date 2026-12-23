extends SceneTree
# temporary: start, idle 12 s, blip, idle 6 s


func _init() -> void:
	await process_frame
	var id := OS.get_cmdline_user_args()[0]
	var spec := DynoRunner.spec_for(id)
	for kv in OS.get_cmdline_user_args().slice(1):
		spec.set(kv.split("=")[0], str_to_var(kv.split("=")[1]))
	var sim := EngineSim.new()
	sim.fuel.set_kind(spec.fuel)
	sim.audio_enabled = false
	sim.set_audio_layout(ExhaustLayout.build(spec), spec.cylinders)
	var dt := 1.0 / 120.0
	var t := 0.0
	var on := 0.0
	var stats := [[0.0, 0, 1e9, 0.0], [0.0, 0, 1e9, 0.0]]
	var stall := ""
	var log_t := 0.0
	var start_t := -1.0
	while t < 34.0:
		var starter := start_t < 0.0
		var thr := 0.6 if start_t >= 0.0 and t - start_t > 12.0 and t - start_t < 12.4 else 0.0
		sim.step(dt, spec, thr, true, starter, false, false, 1.0)
		t += dt
		if starter:
			if t > 12.0:
				stall = "no start"
				break
			on = on + dt if sim.running and sim.rpm > 800.0 else 0.0
			if on > 0.15:
				start_t = t
			continue
		var s := t - start_t
		if OS.has_environment("IDLE_LOG") and t >= log_t and s < 9.0:
			log_t = t + 0.25
			var c = sim.cylinders[0]
			print("  %.2f rpm %.0f resid %.2f burnscale %s lambda %.2f fresh %.1f mg pport %.0f spark %s air %s" % [s, sim.rpm, c.last_residual_fraction, str(c.get("_burn_scale")), c.last_lambda, c.last_fresh_kg * 1e6, sim.manifold_p if "manifold_p" in sim else 0.0, str(sim.ecu.get("spark_advance")), str(sim.ecu.get("idle_air"))])
		if not sim.running:
			stall = "STALL at %.1f s" % s
			break
		if s > 18.5:
			break
		var k := 0 if s > 4.0 and s < 12.0 else (1 if s > 12.4 else -1)
		if k >= 0:
			stats[k][0] += sim.rpm
			stats[k][1] += 1
			stats[k][2] = minf(stats[k][2], sim.rpm)
			stats[k][3] = maxf(stats[k][3], sim.rpm)
	print("IDLE %-24s target %.0f mean %.0f min %.0f max %.0f | after blip min %.0f | %s" % [id, spec.idle_target_rpm, stats[0][0] / maxf(stats[0][1], 1), stats[0][2], stats[0][3], stats[1][2], stall])
	quit()
