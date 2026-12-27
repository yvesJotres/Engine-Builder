extends SceneTree

# Direct gas-to-audio and tailpipe turbulence tests.
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL ", label)
		failures += 1


# Run the same firing rate at two pulse strengths above steady tail flow.
func measure_outlet(amplitude: float, area: float) -> Dictionary:
	var source := ExhaustSound.new()
	source.outlet_area_m2 = area
	var flow := PackedFloat32Array()
	for i in 8820:
		flow.append(0.1 + amplitude * sin(TAU * 500.0 * i / ExhaustSound.RATE))
	source.push(flow)
	var power := Vector2.ZERO
	var orders: Array[int] = [2, 4, 5]
	var projections := PackedVector2Array()
	projections.resize(orders.size())
	for i in flow.size():
		var pressure := source.excite()
		if i >= 4410:
			power += Vector2(pressure * pressure, source.outlet_noise * source.outlet_noise)
			for j in orders.size():
				var phase := TAU * 500.0 * orders[j] * i / ExhaustSound.RATE
				projections[j] += pressure * Vector2(cos(phase), sin(phase))
	var harmonics := {}
	for j in orders.size():
		harmonics[orders[j]] = sqrt(2.0) * projections[j].length() / 4410.0
	return {"pressure": sqrt(power.x / 4410.0), "noise": sqrt(power.y / 4410.0), "harmonics": harmonics}


func run_engine(style: String, feedback: bool, spark: bool, preset := "kawasaki_zx25r_se") -> PackedVector2Array:
	var spec := DynoRunner.spec_for(preset)
	spec.muffler_style = style
	var layout := ExhaustLayout.build(spec)
	var sim := EngineSim.new()
	sim.exhaust_solver = feedback
	sim.set_audio_layout(layout, spec.cylinders)
	var sound := EngineSound.new()
	sound.setup(spec, layout)
	sound._layers.enabled = false
	sound.rpm = 6000.0
	var result := PackedVector2Array()
	for i in 24:
		sim.omega = sound.rpm * TAU / 60.0
		sim.rpm = sound.rpm
		sim.running = true
		sim.step(1.0 / 60.0, spec, 0.7, spark, false, true, false, 1.0)
		check(sim.uses_pipe_sound(), "gas propagation active")
		var flow := sim.take_blowdown()
		check(flow.size() >= 734 and flow.size() <= 736, "audio rate follows simulation time")
		check(sim.exhaust.take_flow().is_empty(), "tail samples consumed once")
		sound.push_flow(flow)
		result.append_array(sound.render(flow.size()))
		sim.take_intake_flow()
	var energy := 0.0
	for sample in result:
		energy += sample.x * sample.x
	check(is_finite(energy) and energy > 0.00001, "audible gas signal")
	print(preset, " ", style, " feedback=", feedback, " ignition=", spark, " samples=", result.size(), " RMS=", sqrt(energy / result.size()))
	sound.free()
	return result


func check_reversion_wave() -> void:
	var spec := DynoRunner.spec_for("kawasaki_zx25r_se")
	# The correction is opt-in and no shipped preset enables it any more (it made the overrun as loud as firing once its
	# WOT-tuned handover was removed); the module is still tested on the SE's pipes.
	spec.exhaust_reversion_wave = true
	var layout := ExhaustLayout.build(spec)
	check(not EngineSpec.new().exhaust_reversion_wave, "the reversion correction is off by default")
	for rate: float in [4800.0, 7200.0, 10800.0, 14400.0, 28800.0]:
		var wave := EngineSim.ReversionWave.new()
		var dt := 1.0 / rate
		check(wave.configure(layout, spec.cylinders, dt), "valid reversion path")
		check(wave._kernel.size() <= 21, "bounded kernel at %d Hz" % rate)
		var n := int(rate * 0.05)
		for i in n:
			wave.advance(0.001, dt)
		check(not wave._samples.is_empty() and wave._samples.count(0.0) == wave._samples.size(),
				"no extra pressure on positive blowdown")
		wave.add_to(PackedFloat32Array())
		for i in n:
			wave.advance(-0.001 if i * dt < 0.002 else 0.0, dt)
		var flow := PackedFloat32Array()
		flow.resize(wave._samples.size())
		wave.add_to(flow)
		check(wave._samples.is_empty() and absi(flow.size() - 2205) <= 1, "one audio stream at %d Hz" % rate)
		var signed := 0.0
		var magnitude := 0.0
		for i in flow.size():
			if i < 88:
				check(flow[i] == 0.0, "no pulse before pipe transit")
			signed += flow[i]
			magnitude += absf(flow[i])
		check(magnitude > 0.00001 and absf(signed) < 0.005 * magnitude,
				"pulse adds detail without net volume at %d Hz" % rate)
	var original := EngineSim.ReversionWave.new()
	original.configure(layout, spec.cylinders, 1.0 / 4800.0)
	layout.pipes[0].pts[0] += Vector3(0.0, 0.0, 10.0)
	var longer := EngineSim.ReversionWave.new()
	longer.configure(layout, spec.cylinders, 1.0 / 4800.0)
	check(longer._travel > original._travel and longer._gain < original._gain, "longer path delays and attenuates reversion")

	var sim := EngineSim.new()
	var control := EngineSim.new()
	var baseline := DynoRunner.spec_for("kawasaki_zx25r_se")
	baseline.exhaust_reversion_wave = false
	for engine in [sim, control]:
		engine.exhaust_solver = false # the correction stands in for the coupled pipes
		engine.set_audio_layout(layout, spec.cylinders)
		engine.omega = 1500.0 * TAU / 60.0
		engine.rpm = 1500.0
		engine.running = true
	var changed := false
	for i in 10:
		sim.step(1.0 / 60.0, spec, 0.0, true, false, true, false, 1.0)
		control.step(1.0 / 60.0, baseline, 0.0, true, false, true, false, 1.0)
		var flow := sim.take_blowdown()
		var raw := control.take_blowdown()
		check(flow.size() == raw.size() and sim.torque == control.torque and sim.rpm == control.rpm,
				"reversion changes neither the gas clock nor engine physics")
		changed = changed or flow != raw
	check(changed and control._reversion == null, "idle correction needs the preset option")
	sim.audio_enabled = false
	sim.step(1.0 / 60.0, spec, 0.0, true, false, true, false, 1.0)
	check(sim._reversion == null and sim.take_blowdown().is_empty(), "muting discards wave history")
	sim.audio_enabled = true
	sim.step(1.0 / 60.0, spec, 0.0, true, false, true, false, 1.0)
	check(sim._reversion != null and absi(sim.take_blowdown().size() - 735) <= 1, "resume without stale samples")
	sim.exhaust_solver = true
	sim.step(1.0 / 60.0, spec, 0.0, true, false, true, false, 1.0)
	check(sim._reversion == null, "coupled exhaust keeps its own pressure solution")


func check_slip_on() -> void:
	var spec := DynoRunner.spec_for("kawasaki_ninja_300")
	var layout := ExhaustLayout.build(spec)
	check(is_equal_approx(layout.insert_area_m2, PI * 0.014 ** 2), "28 mm insert")
	check(is_equal_approx(layout.sleeve_m, 0.3), "300 mm sleeve")
	check(is_equal_approx(layout.insert_length_m, 0.068), "68 mm V-TUV105 insert length")
	var silencer := EngineSim.SlipOnFlow.new()
	check(silencer.configure(layout), "factory pipes with slip-on")
	check(silencer.advance(0.0) == 0.0, "no flow at rest")
	spec.slip_on_outlet_mm = 40.0
	var wide := EngineSim.SlipOnFlow.new()
	check(wide.configure(ExhaustLayout.build(spec)), "wider outlet")
	var difference := 0.0
	for i in 8820:
		var flow := 0.003 + 0.001 * sin(TAU * 150.0 * i / ExhaustSound.RATE)
		difference += absf(silencer.advance(flow) - wide.advance(flow))
	check(is_finite(difference) and difference > 0.1, "outlet inertance changes pulse response")
	var steady := 0.0
	for i in 22050:
		steady = silencer.advance(0.003)
	check(absf(steady - 0.003) < 1e-5, "steady volume flow conserved")
	spec.muffler_style = "short"
	check(ExhaustLayout.build(spec).insert_area_m2 == 0.0, "swapping silencers removes the insert")

	var source := ExhaustSound.new()
	source.outlet_area_m2 = layout.insert_area_m2
	var samples := PackedFloat32Array([0.0, 0.001, 0.001, -0.001, 0.0])
	source.push(samples)
	var previous := 0.0
	for sample in samples:
		check(is_equal_approx(source.excite(), (sample - previous) * ExhaustSound.PRESSURE_SCALE),
				"slip-on radiates signed flow acceleration")
		previous = sample


func check_garage() -> void:
	var path := EngineSound.GaragePath.new()
	path.configure(Vector3(5, 2.5, 6), Vector3(2, 0.5, 3), Vector3(3, 0.5, 3), 1.0, 1.0)
	check(path.propagate(1.0) == 1.0, "direct path")
	var floor_distance := sqrt(2.0)
	var floor_delay := roundi((floor_distance - 1.0) * 44100.0 / 343.0)
	for i in range(1, floor_delay):
		check(path.propagate(0.0) == 0.0, "no premature reflection")
	check(is_equal_approx(path.propagate(0.0), 0.90 / floor_distance), "floor image pressure")
	path.reset()
	for i in 1024:
		check(path.propagate(0.0) == 0.0, "reset clears echoes")
	path.configure(Vector3(5, 2.5, 6), Vector3(2, 0.5, 3), Vector3(3, 0.5, 3), 1.0, 0.3)
	check(path.propagate(1.0) == 0.0, "farther source arrives later")
	for i in range(1, roundi(0.7 * 44100.0 / 343.0)):
		check(path.propagate(0.0) == 0.0, "no early direct sound")
	check(path.propagate(0.0) == 1.0, "relative source travel time")


func check_insert_playback_headroom() -> void:
	var limiter := EngineSound.PlaybackLimiter.new()
	var delay: int = EngineSound.PlaybackLimiter.DELAY
	var ceiling := EngineSound.MAX_SAMPLE
	for i in delay:
		var pressure := -0.42 if i % 2 == 0 else 0.51
		check(limiter.process(pressure, ceiling) == 0.0, "limiter delays the playback signal")
	for i in delay:
		var pressure := -0.42 if i % 2 == 0 else 0.51
		check(is_equal_approx(limiter.process(0.0, ceiling), pressure), "pass safe samples without distortion")
	for i in delay * 8:
		var peak := 1.84 if i % 137 == 71 else 0.37
		var sample := -peak if i % 2 == 0 else peak
		check(absf(limiter.process(sample, ceiling)) <= ceiling + 1e-6, "instantaneous peak stays within 3D playback headroom")
	limiter.reset()
	for i in delay:
		check(limiter.process(0.0, ceiling) == 0.0, "reset clears the lookahead buffer")


# The opening passes a low note whole and a note far above c / a at the level of the air's own resistance.
func check_mouth() -> void:
	for note: Array in [[200.0, 0.98, 1.0], [12000.0, 0.3, 0.75]]:
		var power := Vector2.ZERO
		var mouths := [ExhaustSound.new(), ExhaustSound.new()]
		mouths[1].outlet_radius_m = 0.028
		var flow := PackedFloat32Array()
		for i in 8820:
			flow.append(0.001 * sin(TAU * note[0] * i / ExhaustSound.RATE))
		for k in 2:
			mouths[k].push(flow)
			for i in 8820:
				power[k] += pow(mouths[k].excite(), 2.0)
		var passed := sqrt(power.y / power.x)
		check(passed > note[1] and passed <= note[2], "a 56 mm mouth passes %.2f of a %.0f Hz note" % [passed, note[0]])


func check_pressure_playback() -> void:
	var spec := DynoRunner.spec_for("kawasaki_zx25r_se")
	var player := EngineSound.new()
	player.setup(spec, ExhaustLayout.build(spec))
	player.rpm = 1500.0
	player.drive.running = true
	player._layers.enabled = false
	player.exh.outlet_area_m2 = 0.0 # the pulses alone
	player.exh.outlet_radius_m = 0.0 # and without the mouth's own roll-off, checked below
	var flow := PackedFloat32Array([0.001, 0.0011, 0.001, 0.0012])
	player.push_flow(flow)
	player.render(flow.size())
	var block := player.render(EngineSound.PlaybackLimiter.DELAY).slice(-flow.size()) # the overload guard looks ahead by its delay
	check(block[0] == Vector2.ZERO, "first sample establishes the starting flow")
	for i in range(1, flow.size()):
		var sample := (flow[i] - flow[i - 1]) * ExhaustSound.PRESSURE_SCALE / EngineSound.FULL_SCALE_PA
		check(is_equal_approx(block[i].x, sample) and block[i].x == block[i].y,
				"pressure conversion is linear and has no tuning or artificial stereo")
	check(player.output_guard_samples == 0, "normal pressure leaves headroom")
	player.push_flow(PackedFloat32Array([0.0013, 0.0015, 0.08, 0.0801]))
	player.exh.trim_pending(2)
	player.render(2)
	var resumed := player.render(EngineSound.PlaybackLimiter.DELAY)
	check(resumed[EngineSound.PlaybackLimiter.DELAY - 2] == Vector2.ZERO and resumed[EngineSound.PlaybackLimiter.DELAY - 1].x > 0.0 and player.output_guard_samples == 0,
			"a trimmed flow block re-primes the pressure derivative without a click")
	player.free()

	var intake := EngineSim.AirboxAcoustics.new()
	intake.configure(spec)
	var dt := 1.0 / 4800.0
	check(intake.advance(0.0, dt) == 0.0, "airbox needs throttle flow to make sound")
	check(intake.advance(0.002, dt) == 0.0, "a pulse needs time to travel the duct")
	var steady := 0.0
	for i in 24000: # the duct rings for seconds at this small a draw
		steady = intake.advance(0.002, dt)
	check(absf(steady - 0.002) < 0.00001, "steady duct flow balances throttle draw")
	# Exact line equations for this box and duct: +4.2 dB on the duct's resonance at 320 Hz, -18.7 dB between two at 450 Hz.
	for want: Vector2 in [Vector2(320.0, 4.2), Vector2(450.0, -18.7)]:
		var swing := Vector2.ZERO
		for i in 7200:
			var turn := TAU * want.x * i * dt
			var mouth := intake.advance(0.0224 + 0.002 * sin(turn), dt)
			if i >= 4800:
				swing += Vector2(cos(turn), sin(turn)) * mouth / 1200.0
		var db := linear_to_db(swing.length() / 0.002)
		check(absf(db - want.y) < 1.0, "duct passes %d Hz at %.1f dB, exact %.1f" % [int(want.x), db, want.y])


func _init() -> void:
	await process_frame
	check_mouth()
	check_pressure_playback()
	check_reversion_wave()
	check_insert_playback_headroom()
	check_slip_on()
	check_garage()
	run_engine("stock", false, true, "kawasaki_ninja_300")
	var quiet := measure_outlet(0.01, 0.0025)
	var loaded := measure_outlet(0.08, 0.0025)
	var clean := measure_outlet(0.08, 0.0)
	check(quiet.noise > 0.0 and loaded.noise > quiet.noise, "jet texture still rises with the pulse")
	check(loaded.noise < loaded.pressure * 0.65, "strong exhaust pressure remains above jet texture")
	check(clean.noise == 0.0 and clean.pressure == loaded.pressure, "gas noise leaves tailpipe pressure intact")
	var stock := run_engine("stock", false, true)
	check(stock != run_engine("short", false, true), "changing pipe geometry changes the waveform")
	check(stock != run_engine("stock", false, false), "cylinder combustion changes the waveform at the same target rpm")
	run_engine("stock", true, true)
	run_engine("stock", false, true, "yamaha_rd350")
	var player := EngineSound.new()
	player.setup(EngineSpec.new())
	player._layers.enabled = false
	player.rpm = 12000.0
	player.render(1024)
	check(player.output_rms == 0.0, "rpm alone cannot synthesize exhaust")
	var pulse := PackedFloat32Array([0.0, 0.0001, 0.0])
	player.push_flow(pulse)
	player.render(3)
	var block := player.render(EngineSound.PlaybackLimiter.DELAY).slice(-3)
	check(block[0] == Vector2.ZERO and block[1].x > 0.0 and block[2].x < 0.0, "flow acceleration radiates in the current block")
	player.clear_pending()
	player.render(512)
	check(player.output_rms == 0.0, "stall clears pressure and filter history")
	player.free()
	print("RESULT: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
