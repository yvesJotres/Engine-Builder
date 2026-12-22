extends SceneTree


func _init() -> void:
	var fails := 0
	var valve := Cylinder.new()
	valve.setup(50.0, 31.8, 11.5)
	valve.flow_step_deg = 3.0
	valve.phi = 80.0
	valve.exhaust_mdot = 1.0
	valve._exhaust_flow_cycle[10] = 2.0
	if not is_equal_approx(valve.exhaust_half_step_delta(12.0), 2.0 / 3.0) or valve.exhaust_half_step_delta(3.0) != 0.0:
		print("FAIL split a resolved four-step ramp only")
		fails += 1
	valve._exhaust_flow_cycle[10] = 10.0
	if valve.exhaust_half_step_delta(12.0) > valve.exhaust_mdot:
		print("FAIL reconstructed a false flow reversal")
		fails += 1
	for count in [1, 2, 4, 8, 16]:
		var spec := EngineSpec.new()
		spec.cylinders = count
		var sim := EngineSim.new()
		var layout := ExhaustLayout.build(spec)
		sim.set_audio_layout(layout, count)
		if sim._runner_delays.size() != count:
			print("FAIL routing for ", count, " cylinders")
			fails += 1
			continue
		sim._build_cylinders(spec)
		for c in sim.cylinders:
			c.exhaust_mdot = 0.0
		# A fractional delay spreads one pulse over up to four gas steps.
		# Check area and time centroid independently against the geometry.
		for ci in count:
			var travel := 0.0
			var loss := 0.0
			var previous := -1
			for index in layout.pipes.size():
				var pipe := layout.pipes[index]
				if (pipe.kind == "primary" and pipe.cyl == ci) or previous in pipe.feeders:
					travel += pipe.length_m() / ExhaustIr.sound_speed(pipe.kind)
					if pipe.kind != "muffler" and pipe.kind != "catalyst":
						loss += pipe.length_m() * maxf(pipe.loss, 0.0)
					previous = index
			var expected := travel / sim._runner_dt
			var first := maxi(0, floori(expected) - 1)
			var area := 0.0
			var moment := 0.0
			sim.cylinders[ci].exhaust_mdot = 1.0
			for i in sim._runner_stride + 1:
				var value := sim._route_exhaust_flow()
				sim.cylinders[ci].exhaust_mdot = 0.0
				if (i < first or i > first + 3) and absf(value) > 0.00001:
					print("FAIL stray pulse ", count, " at ", i)
					fails += 1
				area += value
				moment += i * value
			if absf(area - exp(-0.2 * loss)) > 0.00001 or absf(moment - expected * area) > 0.00001:
				print("FAIL pulse gain or delay ", count, " cylinder ", ci)
				fails += 1
		sim.cylinders[0].exhaust_mdot = 1.0
		sim._route_exhaust_flow()
		sim.set_audio_layout(layout, count)
		sim.cylinders[0].exhaust_mdot = 0.0
		for i in sim._runner_stride:
			if absf(sim._route_exhaust_flow()) > 0.00001:
				print("FAIL stale pulse ", count)
				fails += 1
	var spec := EngineSpec.new()
	spec.cylinders = 2
	var sim := EngineSim.new()
	var layout := ExhaustLayout.build(spec)
	sim.set_audio_layout(layout, 2)
	var original := sim._runner_delays[0]
	var primary := layout.pipes[0]
	primary.pts[0] += Vector3(0, 0, 10.0)
	sim.set_audio_layout(layout, 2)
	if sim._runner_delays[0] <= original:
		print("FAIL longer runner does not delay pulse")
		fails += 1
	# For a physical IR the runner stage supplies volume flow with the
	# common transit time removed. Keep the path difference and use the
	# flowing gas temperature even while the instrument is holding hot EGT.
	sim._build_cylinders(spec)
	sim._configure_runner_delays(sim._runner_dt, 2, true)
	var times := []
	for ci in [0, 1]:
		var c: Cylinder = sim.cylinders[ci]
		c.exhaust_temp = 1200.0
		c.temp = 600.0 if ci == 0 else 300.0
		c.exhaust_mdot = 1.0
		var area := 0.0
		var moment := 0.0
		for i in sim._runner_stride:
			var q := sim._route_exhaust_flow()
			c.exhaust_mdot = 0.0
			area += q
			moment += i * q
		if absf(area - sim._runner_gain[ci] * Cylinder.R * c.temp / Cylinder.P0) > 0.00001:
			print("FAIL runner volume flow ", ci)
			fails += 1
		times.append(moment / maxf(area, 0.00001))
	var difference := (primary.length_m() - layout.pipes[1].length_m()) / ExhaustIr.sound_speed("primary")
	if minf(times[0], times[1]) >= 2.0 or absf(times[0] - times[1] - difference / sim._runner_dt) > 0.00001:
		print("FAIL physical IR path difference ", times)
		fails += 1
	sim.set_audio_layout(ExhaustLayout.new(), 2)
	if not sim._runner_delays.is_empty():
		print("FAIL invalid layout fallback")
		fails += 1
	for config in [[1, false], [2, false], [4, false], [4, true], [8, false], [16, false]]:
		var sp := EngineSpec.new()
		sp.cylinders = config[0]
		sp.crossplane = config[1]
		var routed := EngineSim.new()
		var baseline := EngineSim.new()
		# The layout feeds two things now: the audio routing, and the pipe geometry that Backpressure turns into the
		# engine's pumping torque. This test is about the first one - hooking audio up must not move the bike - so the
		# geometry term is switched off on both engines here. The geometry term has its own test
		# (tests/unit/exhaust/backpressure_test.gd), which pins what it costs.
		routed.backpressure_enabled = false
		baseline.backpressure_enabled = false
		routed.exhaust_solver = false # sound only: the pipes' waves do move the engine, and that is tested elsewhere
		routed.set_audio_layout(ExhaustLayout.build(sp), sp.cylinders)
		for frame in 12:
			var throttle: float = [0.0, 0.6, 1.0, 0.0][int(frame / 3)]
			for engine in [routed, baseline]:
				engine.rpm = 3000.0
				engine.omega = 3000.0 * TAU / 60.0
				engine.running = true
				engine.step(1.0 / 60.0, sp, throttle, true, false, true, false, 1.0)
			if absf(routed.torque - baseline.torque) > 0.00001:
				print("FAIL audio routing changed physics ", config)
				fails += 1
			for sample in routed.take_blowdown():
				if not is_finite(sample):
					print("FAIL non-finite output ", config)
					fails += 1
			baseline.take_blowdown()
			routed.take_intake_flow()
			baseline.take_intake_flow()
		routed.audio_enabled = false
		routed.step(1.0 / 60.0, sp, 0.0, true, false, true, false, 1.0)
		if not routed.take_blowdown().is_empty():
			print("FAIL muted output ", config)
			fails += 1
	print("RESULT: ", "PASS" if fails == 0 else "FAIL")
	quit(0 if fails == 0 else 1)
