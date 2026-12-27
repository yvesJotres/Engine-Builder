extends SceneTree

# The gas solver must carry sound the way a real pipe does: high notes reach the outlet, a packed silencer takes out what a measured one
# takes out, and steady flow makes no note of its own.
# Run: godot --headless --path . -s tests/unit/exhaust/exhaust_native_test.gd
const DT := 1.0 / 44100.0
const CP_T := 1.3 * 287.0 / 0.3 * 300.0 # J per kg of gas at 300 K
var failures := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		print("FAIL " + what)
		failures += 1


func _pipe(length: float, radius: float, pack := 0.0) -> ExhaustLayout.Pipe:
	var p := ExhaustLayout.Pipe.new()
	p.pts = PackedVector3Array([Vector3.ZERO, Vector3(length * ExhaustLayout.M, 0.0, 0.0)])
	p.radii = PackedFloat32Array([radius * ExhaustLayout.M, radius * ExhaustLayout.M])
	p.pack_m = pack
	return p


func _layout(pipes: Array[ExhaustLayout.Pipe]) -> ExhaustLayout:
	var layout := ExhaustLayout.new()
	for i in pipes.size():
		pipes[i].cyl = 0 if i == 0 else -1
		if i > 0:
			pipes[i].feeders = [i - 1]
	layout.pipes = pipes
	return layout


# Loudest outflow of a short burst when it first reaches the open end.
func _burst(length: float, hz: float) -> float:
	var gas := ExhaustGas.new()
	gas.build(_layout([_pipe(length, 0.0175)]))
	var peak := 0.0
	for i in int((length / ExhaustGas.ambient_sound_speed() + 6.0 / hz) / DT):
		var t := i * DT
		var m := 1.0e-4 * sin(TAU * hz * t) * pow(sin(PI * hz * t / 6.0), 2.0) if t < 6.0 / hz else 0.0
		gas.apply_valve(0, m, m * CP_T)
		gas.advance(DT)
		peak = maxf(peak, absf(gas.tail_volume_flow()))
	return peak


# Pressure behind a 25.7 cm silencer after one pulse, before anything returns from the far end.
func _behind(pack: float) -> PackedFloat32Array:
	var gas := ExhaustGas.new()
	gas.build(_layout([_pipe(3.0, 0.0245), _pipe(0.2572, 0.0245, pack), _pipe(0.3, 0.0245), _pipe(4.0, 0.0245)]))
	var out := PackedFloat32Array()
	for i in int(0.0235 / DT):
		var t := i * DT
		var m := 3.8e-4 * (1.0 - cos(TAU * t / 0.0004)) if t < 0.0004 else 0.0
		gas.apply_valve(0, m, m * CP_T)
		gas.advance(DT)
		out.append(gas.station_pressure(2) - ExhaustGas.P0)
	return out


func _level(x: PackedFloat32Array, hz: float) -> float:
	var sum := Vector2.ZERO
	for i in x.size():
		sum += x[i] * Vector2.from_angle(TAU * hz * i * DT)
	return sum.length()


# How far an 800 K pipe cools in 5 s with no flow, K.
func _cools(pack: float) -> float:
	var gas := ExhaustGas.new()
	gas.build(_layout([_pipe(0.4, 0.0245, pack)]))
	gas.set_wall_temperature(800.0)
	for i in 12000:
		gas.advance(1.0 / 2400.0)
	return 800.0 - gas.max_wall_temperature()


# Rms of what is left of a steady outflow's changes from sample to sample, against the flow itself.
func _buzz(id: String, can: String) -> float:
	var spec := DynoRunner.spec_for(id)
	if can != "":
		spec.muffler_style = can
		spec.catalytic_converter = false
	var gas := ExhaustGas.new()
	gas.build(ExhaustLayout.build(spec))
	for i in 4800:
		for c in spec.cylinders:
			gas.apply_valve(c, 0.002, 0.002 * CP_T * 2.5)
		gas.advance(1.0 / 2400.0)
		if i == 4000:
			gas.take_flow()
	var flow := gas.take_flow()
	var sum := 0.0
	for i in range(1, flow.size()):
		sum += pow(flow[i] - flow[i - 1], 2.0)
	return sqrt(sum / flow.size()) / absf(gas.tail_volume_flow())


func _init() -> void:
	await process_frame
	for hz: float in [1000.0, 2000.0]:
		var loss := 20.0 * log(_burst(1.0, hz) / _burst(3.0, hz)) / log(10.0) / 2.0
		print("%.0f Hz loses %.2f dB per metre of pipe" % [hz, loss])
		check(loss < 3.0, "a %.0f Hz note survives the pipe" % hz) # 6 cm cells lost 73 dB per metre at 2 kHz
	# Lee, dissertation, Ohio State University (2005), fig. 7.18a: 4.9 cm core, 16.44 cm case, 25.72 cm long, 100 kg/m3 of glass fibre
	var plain := _behind(0.0)
	var packed := _behind(0.0822)
	var measured := {250.0: 15.0, 500.0: 20.0, 1000.0: 27.0, 1500.0: 34.0}
	for hz: float in measured:
		var loss := 20.0 * log(_level(plain, hz) / _level(packed, hz)) / log(10.0)
		print("packed silencer at %.0f Hz: %.1f dB, measured %.0f dB" % [hz, loss, measured[hz]])
		check(absf(loss - measured[hz]) < 7.0, "the packed silencer absorbs like the measured one at %.0f Hz" % hz)
	var bare := _cools(0.0)
	var wrapped := _cools(0.0822)
	print("an 800 K pipe cools %.1f K in 5 s bare, %.1f K wrapped in fibre" % [bare, wrapped])
	check(wrapped < 0.25 * bare, "the fibre keeps the core hot")
	# each of these once sang by itself: a chamber without its catalyst's drag, a sudden step in bore, and an open pipe with lagging wall heat
	for id: String in ["honda_cbr150r", "kawasaki_ninja_300", "honda_cbr1000rrr_sp"]:
		for can: String in ["", "stock", "chambered", "none"]:
			var buzz := _buzz(id, can)
			check(buzz < 1.0e-4, "%s %s: a steady flow makes no note of its own (%s)" % [id, can, String.num_scientific(buzz)])
	print("exhaust_native_test: %s" % ("PASSED" if failures == 0 else "FAILED (%d problems)" % failures))
	quit(0 if failures == 0 else 1)
