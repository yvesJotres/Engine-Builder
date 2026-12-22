extends SceneTree


func _init() -> void:
	for id in ["honda_cbr150r", "honda_cbr250rr", "kawasaki_zx25r"]:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		var sim := EngineSim.new()
		sim.exhaust_solver = true
		sim.audio_enabled = false
		sim.set_audio_layout(ExhaustLayout.build(spec), spec.cylinders)
		for frame in 600:
			sim.step(1.0 / 60.0, spec, 0.0, true, frame < 90, false, false, 1.0)
			if frame >= 300:
				for cylinder in spec.cylinders:
					var pressure := sim.exhaust.port_pressure(cylinder)
					# Regression against the previously reported persistent 45 kPa idle collapse.
					if not (pressure > Cylinder.P0 * 0.7 and pressure < Cylinder.P0 * 1.3):
						printerr("FAIL: pressure > Cylinder.P0 * 0.7 and pressure < Cylinder.P0 * 1.3")
						quit(1)
						return
		if not (sim.running):
			printerr("FAIL: sim.running")
			quit(1)
			return
	# The pipes carry their own resistance: the estimated mean pressure must not be charged on top.
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["honda_cbr250rr"]:
		spec.set(key, Presets.PRESETS["honda_cbr250rr"][key])
	var speeds: Array[float] = []
	var piped := EngineSim.new()
	piped.audio_enabled = false
	piped.set_audio_layout(ExhaustLayout.build(spec), spec.cylinders)
	piped.backpressure_gauge_pa = 100000.0
	piped.rpm = 5000.0
	piped.omega = piped.rpm * TAU / 60.0
	piped.running = true
	piped.step(1.0 / 60.0, spec, 0.5, true, false, true, false, 1.0)
	if piped.backpressure_gauge_pa != 0.0:
		printerr("FAIL: the mean exhaust pressure is charged twice: %s Pa" % piped.backpressure_gauge_pa)
		quit(1)
		return
	# Exercise opening and closing the throttle through the coupled wave path.
	for id in ["honda_cbr150r", "honda_cbr250rr", "kawasaki_zx25r"]:
		var transient_spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			transient_spec.set(key, Presets.PRESETS[id][key])
		var sim := EngineSim.new()
		sim.exhaust_solver = true
		sim.audio_enabled = false
		sim.set_audio_layout(ExhaustLayout.build(transient_spec), transient_spec.cylinders)
		for frame in 300:
			var throttle := 1.0 if frame >= 120 and frame < 180 else 0.0
			sim.step(1.0 / 60.0, transient_spec, throttle, true, frame < 90, false, false, 1.0)
			if not (is_finite(sim.rpm) and is_finite(sim.torque)):
				printerr("FAIL: is_finite(sim.rpm) and is_finite(sim.torque)")
				quit(1)
				return
			for cylinder in transient_spec.cylinders:
				var pressure := sim.exhaust.port_pressure(cylinder)
				if not (is_finite(pressure) and pressure > 0.0):
					printerr("FAIL: is_finite(pressure) and pressure > 0.0")
					quit(1)
					return
	# If the solver is requested but unavailable, the atmospheric fallback keeps the mean loss.
	speeds.clear()
	for requested in [false, true]:
		var sim := EngineSim.new()
		sim.audio_enabled = false
		sim._build_cylinders(spec)
		sim.exhaust = null
		sim.exhaust_solver = requested
		sim.backpressure_gauge_pa = 100000.0
		sim.rpm = 5000.0
		sim.omega = sim.rpm * TAU / 60.0
		sim.running = true
		sim._advance(1.0 / 2400.0, spec, 0.5, true, false, true, false, 1.0)
		speeds.append(sim.rpm)
	if not (is_equal_approx(speeds[0], speeds[1])):
		printerr("FAIL: is_equal_approx(speeds[0], speeds[1])")
		quit(1)
		return
	print("live_exhaust_idle_test: PASS")
	quit()
