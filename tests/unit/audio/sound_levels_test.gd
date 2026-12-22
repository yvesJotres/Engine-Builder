extends SceneTree

# The panel's sound levels reach the engine sound: a layer scale of 0 silences it, a scale of 2 doubles its tuned gain, and the
# intake level is stored for the mix. Exits 1 on any failure.
# Run: godot --headless --path . -s res://tests/unit/audio/sound_levels_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


# Total sound power of a steady jet, dB re 1e-12 W, from the pressure at the reference distance.
func _power_db(rms: float) -> float:
	var r := EngineSound.PHYSICAL_REF_M
	return 10.0 * log(4.0 * PI * r * r * rms * rms / (ExhaustSound.AIR_DENSITY * ExhaustSound.SOUND_SPEED) / 1.0e-12) / log(10.0)


# The gas noise against the plain 2 inch pipe measured in Gordon, NASA SP-189 paper 22, fig. 4 (read off the plot), as heard and not only on paper.
func _check_gas_noise() -> void:
	var area := PI * 0.0254 * 0.0254
	var bright := []
	for point in [[168.0, 70.0], [240.0, 80.0], [500.0, 99.0], [1000.0, 121.5]]:
		var u: float = point[0] * 0.3048
		var source := ExhaustSound.new()
		source.outlet_area_m2 = area
		var flow := PackedFloat32Array()
		flow.resize(88200)
		flow.fill(u * area)
		source.push(flow)
		var sum := 0.0
		var step := 0.0
		var last := 0.0
		for i in flow.size():
			var pressure := source.excite()
			check(pressure == 0.0, "a steady flow radiates no pulse")
			if i >= 8820:
				sum += source.outlet_noise * source.outlet_noise
				step += (source.outlet_noise - last) * (source.outlet_noise - last)
			last = source.outlet_noise
		var level := _power_db(sqrt(sum / (flow.size() - 8820)))
		print("gas at %.0f m/s: %.1f dB, measured %.1f" % [u, level, point[1]])
		check(absf(level - point[1]) < 2.5, "%.0f m/s makes %.1f dB, measured %.1f" % [u, level, point[1]])
		bright.append(step / sum)
	check(bright[0] < bright[1] and bright[1] < bright[2] and bright[2] < bright[3], "faster gas hisses higher")
	var back := ExhaustSound.new()
	back.outlet_area_m2 = area
	back.push(PackedFloat32Array([-0.1, -0.1, -0.1]))
	for i in 4:
		back.excite()
		check(back.outlet_noise == 0.0, "gas drawn back in, or a starved stream, makes no jet")


# The same pulses play at the same level whatever the engine is doing, and pulses ten times as strong play ten times as loud.
func _check_playback_balance() -> void:
	var player := EngineSound.new()
	player.setup(EngineSpec.new())
	player._layers.enabled = false
	var flow := PackedFloat32Array()
	for i in 4410:
		flow.append(0.0002 * sin(TAU * 150.0 * i / EngineSound.RATE))
	var levels: Array[float] = []
	var pressure: Array[float] = []
	for phase in ["cranking", "firing", "coast"]:
		player.drive.running = phase != "cranking"
		player.drive.decel_fuel_cut = phase == "coast"
		player.push_flow(flow)
		player.render(flow.size()) # allow gain and DC rejection to settle
		player.push_flow(flow)
		var total := 0.0
		for frame in player.render(flow.size()):
			total += frame.x * frame.x
		levels.append(sqrt(total / flow.size()))
		pressure.append(player.output_rms)
	check(absf(levels[1] - levels[0]) <= 0.02 * levels[1], "cranking and firing share one level")
	# A fuel cut plays the same pulses at the same gain: a quieter coast has to come from the sim's smaller pulses, not a gain step.
	check(absf(levels[2] - levels[1]) <= 0.02 * levels[1], "fuel cut plays the same pulses at the firing gain")
	check(pressure.min() > 0.0 and pressure.max() < 1.01 * pressure.min(), "playback gain does not change measured pressure")
	check(is_equal_approx(levels[1], pressure[1] / EngineSound.FULL_SCALE_PA) or absf(levels[1] * EngineSound.FULL_SCALE_PA - pressure[1]) < 0.02 * pressure[1], "the output is the pressure on one fixed scale")
	for i in flow.size():
		flow[i] *= 10.0
	player.push_flow(flow)
	player.render(flow.size())
	player.push_flow(flow)
	var loud := 0.0
	for frame in player.render(flow.size()):
		loud += frame.x * frame.x
	check(absf(sqrt(loud / flow.size()) - 10.0 * levels[1]) < 0.2 * levels[1], "ten times the pressure is ten times as loud")
	player.master_gain = 2.0
	player.push_flow(flow)
	player.render(flow.size())
	player.push_flow(flow)
	var raised := 0.0
	for frame in player.render(flow.size()):
		raised += frame.x * frame.x
	check(absf(sqrt(raised / loud) - 2.0) < 0.02, "the volume scales the output")
	check(is_equal_approx(snappedf(player.output_rms, 1e-5), snappedf(10.0 * pressure[1], 1e-5)) or absf(player.output_rms - 10.0 * pressure[1]) < 0.02 * player.output_rms, "the volume leaves the dash meter's pressure alone")
	for i in flow.size():
		flow[i] *= 100.0
	player.push_flow(flow)
	var peak := 0.0
	for frame in player.render(flow.size()):
		peak = maxf(peak, absf(frame.x))
	check(peak > 0.1 and peak <= EngineSound.MAX_SAMPLE + 1e-6, "an overload is held under the ceiling (%.3f)" % peak)
	player.free()


func _init() -> void:
	_check_gas_noise()
	_check_playback_balance()
	var spec := EngineSpec.new()
	spec.sound_knock = 0.0
	spec.sound_turbo = 2.0
	spec.sound_intake = 0.0
	var sound := EngineSound.new()
	sound.setup(spec)
	var gains: Array = sound._layers._gains
	var names: Array = sound._layers._names
	var tuned: Array = sound._layers._tuned
	var knock := names.find("knock")
	check(knock >= 0 and gains[knock] == 0.0, "knock off at level 0")
	check(sound._layers._names.find("turbo") < 0 or is_equal_approx(gains[names.find("turbo")], tuned[names.find("turbo")] * 2.0), "turbo doubled when its level is 2")
	check(sound._intake_scale == 0.0, "intake level is stored, got %s" % str(sound._intake_scale))

	# a live change from the panel reaches the sound without a setup
	spec.sound_knock = 1.5
	sound.apply_levels(spec)
	gains = sound._layers._gains
	check(is_equal_approx(gains[knock], tuned[knock] * 1.5), "a live knock level of 1.5 scales the tuned gain")

	sound.free()
	# the sound context takes the valve count and the load from the spec and the sim
	var sim := EngineSim.new()
	var context := SoundContext.new()
	spec.valves_per_cylinder = 2
	context.update_from(sim, spec, 0.5)
	check(context.valves_per_cylinder == 2, "the valve count comes from the spec, got %d" % context.valves_per_cylinder)
	check(context.engine_load >= 0.0 and context.engine_load <= 1.0, "load is 0 to 1, got %s" % str(context.engine_load))
	# A mechanical blower must not be classified as a turbo: it has no wastegate or diverter valve.
	var blower_spec := EngineSpec.new()
	blower_spec.max_boost_ratio = 2.4
	blower_spec.mechanical_blower = true
	context.update_from(sim, blower_spec, 1.0)
	check(context.blower and not context.turbo, "mechanical blower is not a turbo")
	check(is_finite(context.compressor_speed_rpm), "compressor speed is a live context field")
	print("sound_levels_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(0 if _fails == 0 else 1)
