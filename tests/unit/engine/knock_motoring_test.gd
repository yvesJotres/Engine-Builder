extends SceneTree


func _init() -> void:
	for stroke in ["four_stroke", "two_stroke"]:
		var speeds: Array[float] = []
		for advance in [0.0, 10.0]:
			var spec := EngineSpec.new()
			spec.stroke_type = stroke
			spec.ignition_offset_deg = advance
			var sim := EngineSim.new()
			sim.audio_enabled = false
			for i in 120:
				sim.step(1.0 / 1200.0, spec, 0.0, false, true, false, false, 1.0)
			if sim.knock_excess != 0.0 or sim._knocking:
				printerr("FAIL: knock while ignition is off: " + stroke)
				quit(1)
				return
			speeds.append(sim.rpm)
		if not is_equal_approx(speeds[0], speeds[1]):
			printerr("FAIL: ignition timing changed motoring speed: %s %s" % [stroke, speeds])
			quit(1)
			return
	print("knock_motoring_test: PASS")
	quit()
