extends SceneTree

# Fixed-speed comparison, not a measured engine validation or a mobile benchmark.
func _init() -> void:
	for id in ["honda_cbr150r", "honda_cbr250rr", "kawasaki_zx25r"]:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		for speed in [3000.0, 6000.0, 10000.0]:
			for throttle in [0.25, 1.0]:
				for pipe in [false, true]:
					var sim := EngineSim.new()
					sim.exhaust_solver = pipe
					sim.audio_enabled = false
					sim.set_audio_layout(ExhaustLayout.build(spec), spec.cylinders)
					var pressure := 0.0
					var torque := 0.0
					var elapsed := 0
					var peak := 0
					for frame in 3600:
						sim.rpm = speed
						sim.omega = speed * TAU / 60.0
						sim.running = true
						var start := Time.get_ticks_usec()
						sim.step(1.0 / 2400.0, spec, throttle, true, false, true, false, 1.0)
						var cost := Time.get_ticks_usec() - start
						if frame >= 1200:
							elapsed += cost
							peak = maxi(peak, cost)
							torque += sim.torque
							pressure += sim.backpressure_pa()
					print("%s %.0f throttle %.2f pipe %s torque %.2f Nm pressure %.1f kPa mean %.2f ms/frame max %.3f ms/step" % [id, speed, throttle, pipe, torque/2400.0, pressure/2400000.0, elapsed/60000.0, peak/1000.0])
	quit()
