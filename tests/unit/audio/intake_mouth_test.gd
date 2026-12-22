extends SceneTree

# The intake sound is radiated at the intake mouth, so the valve-side pulsation reaches the listener only as far as the throttle lets it.
# Hand values for the R1M-like spec: throttle bore 45 mm x 4, so inlet = 4 x pi x 0.0225^2 = 6.362e-3 m2 (intake_area_scale 1):
#   wide open: plate = inlet x (1 - cos 90 deg) = inlet -> coupling 1.0 (the open-throttle sound is unchanged)
#   30 percent: plate = inlet x (1 - cos 27 deg) = 0.1090 inlet -> 0.109
#   closed: only the bypass, 1.0e-5 m2 / 6.362e-3 = 0.00157 (about -56 dB)
# And end to end: with the throttle closed the played intake flow of a bike decelerating at 8,000 rpm is far quieter than wide open.
# Run: godot --headless --path . -s res://tests/unit/audio/intake_mouth_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _rms(a: PackedFloat32Array) -> float:
	var s := 0.0
	for v in a:
		s += v * v
	return sqrt(s / maxf(a.size(), 1))


# Drive the mouth directly, without an exhaust or any RPM-driven layers.
func _mouth_pressure(hz: float, cylinders: int, scale: float) -> float:
	var spec := EngineSpec.new()
	spec.cylinders = cylinders
	spec.sound_intake = scale
	var sound := EngineSound.new()
	sound.setup(spec)
	sound._layers.enabled = false
	var flow := PackedFloat32Array()
	for i in 4410:
		flow.append(0.001 + 0.0002 * sin(TAU * hz * i / EngineSound.RATE))
	sound.push_intake_flow(flow)
	sound.render(2205)
	sound.render(2205)
	var pressure := sound.output_rms
	sound.free()
	return pressure


func _init() -> void:
	await process_frame
	var low := _mouth_pressure(200.0, 1, 1.0)
	var high := _mouth_pressure(400.0, 1, 1.0)
	check(_mouth_pressure(0.0, 4, 1.0) < 1e-8, "steady air draw does not make a tone")
	check(low > 0.0 and high > 1.7 * low and high < 2.1 * low, "mouth pressure follows flow acceleration")
	check(is_equal_approx(_mouth_pressure(200.0, 4, 1.0), 4.0 * low), "sum the cylinders before radiation")
	check(_mouth_pressure(400.0, 4, 0.0) == 0.0, "intake slider mutes the mouth")
	var spec := EngineSpec.new()
	spec.throttle_bore_mm = 45.0
	spec.throttle_count = 4
	spec.intake_area_scale = 1.0
	check(absf(EngineSim.intake_mouth_coupling(spec, 1.0, 0.0) - 1.0) < 1e-9, "wide open: coupling 1")
	check(absf(EngineSim.intake_mouth_coupling(spec, 0.3, 0.0) - 0.1090) < 0.001, "30 percent: coupling %.4f, hand value 0.109" % EngineSim.intake_mouth_coupling(spec, 0.3, 0.0))
	var closed := EngineSim.intake_mouth_coupling(spec, 0.0, 1.0e-5)
	check(absf(closed - 0.00157) < 0.0001, "closed: coupling %.5f, hand value 0.00157" % closed)

	# end to end on the R1M: closed-throttle intake flow far below wide open, at the same held rpm
	var rpm := 8000.0
	var levels := {}
	for throttle in [0.0, 1.0]:
		var s := EngineSpec.new()
		for k in Presets.PRESETS["yamaha_yzf_r1m"]:
			s.set(k, Presets.PRESETS["yamaha_yzf_r1m"][k])
		var sim := EngineSim.new()
		sim.physics_dt = 1.0 / 2400.0
		sim.fuel.set_kind(s.fuel)
		sim.audio_enabled = true
		var g := 0
		while (not sim.running or sim.rpm < s.idle_target_rpm * 1.5) and g < 40 * 2400:
			sim.step(sim.physics_dt, s, 0.0, true, true, false, false, 1.0)
			g += 1
		sim.take_intake_flow()
		for i in 2400:
			sim.omega = rpm * TAU / 60.0
			sim.rpm = rpm
			sim.step(sim.physics_dt, s, throttle, true, false, true, false, 1.0)
		levels[throttle] = _rms(sim.take_intake_flow())
	check(levels[1.0] > 0.0, "wide open plays an intake flow")
	check(levels[0.0] < levels[1.0] * 0.1, "closed throttle intake flow %s is not below 10 percent of wide open %s" % [String.num_scientific(levels[0.0]), String.num_scientific(levels[1.0])])
	print("intake_mouth_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(1 if _fails > 0 else 0)
