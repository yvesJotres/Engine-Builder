extends SceneTree

# The pipe's length, bore and joins must act on the gas as the wave equations say, and reach the engine's torque.
# Echo of a small pulse, plane waves: a join of equal pipes 2 into 1 returns (A - 2A)/(A + 2A) = -1/3, an area step
# returns (A1 - A2)/(A1 + A2), an open end -1 (Benson; Winterbone & Pearson). The echo's delay is 2 L / c.
# Run: godot --headless --path . -s res://tests/unit/exhaust/pipe_geometry_test.gd
const DT := 1.0 / 48000.0
const PULSE_S := 0.0016
var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL " + msg)


func _pipe(cyl: int, length: float, area_mm2: float, feeders: Array[int] = []) -> ExhaustLayout.Pipe:
	var p := ExhaustLayout.Pipe.new()
	var r := sqrt(area_mm2 * 1.0e-6 / PI) * ExhaustLayout.M
	p.cyl = cyl
	p.pts = PackedVector3Array([Vector3.ZERO, Vector3(length * ExhaustLayout.M, 0.0, 0.0)])
	p.radii = PackedFloat32Array([r, r])
	p.feeders = feeders
	return p


# Share of a pressure pulse that comes back to a shut valve, and when its middle arrives, s after it left.
func _echo(pipes: Array[ExhaustLayout.Pipe]) -> Vector2:
	var layout := ExhaustLayout.new()
	layout.pipes = pipes
	var gas := ExhaustGas.new()
	gas.build(layout)
	var c := sqrt(1.3 * Cylinder.R * 300.0)
	var back := 2.0 * pipes[0].length_m() / c
	var sent := 0.0
	var got := 0.0
	var when := 0.0
	for i in int((back + 2.0 * PULSE_S) / DT):
		var t := i * DT
		var m := 0.001 * pow(sin(PI * t / PULSE_S), 2.0) if t < PULSE_S else 0.0
		gas.apply_valve(0, m, m * 1.3 * Cylinder.R / 0.3 * 300.0)
		gas.advance(DT)
		var p := gas.port_pressure(0) - Cylinder.P0
		if t < PULSE_S * 1.4:
			sent += p
		elif t > back - 0.4 * PULSE_S:
			got += p
			when += p * t
	return Vector2(got / sent / 2.0, when / got - PULSE_S * 0.5) # the shut valve doubles what arrives


# The engine hands over its flow 4,800 times a second. A 600 Hz note must not come out of the pipe with copies of itself around
# 4,800 Hz. Returns the louder copy against the note, dB, as sound (which goes with the rate of change of the flow).
func _step_rate_copy() -> float:
	var layout := ExhaustLayout.new()
	layout.pipes = [_pipe(0, 1.0, 573.0)]
	var gas := ExhaustGas.new()
	gas.build(layout)
	gas.record_audio = true
	for i in 1440: # 0.3 s
		var m := 0.01 * (1.0 + 0.3 * sin(TAU * 600.0 * i / 4800.0))
		gas.apply_valve(0, m, m * 1.3 * Cylinder.R / 0.3 * 700.0)
		gas.advance(1.0 / 4800.0)
	var flow := gas.take_flow()
	var level := {}
	for hz: float in [600.0, 4200.0, 5400.0]:
		var sum := Vector2.ZERO
		for i in 8820:
			sum += flow[flow.size() - 8820 + i] * (1.0 - cos(TAU * i / 8820.0)) * Vector2.from_angle(TAU * hz * i / 44100.0)
		level[hz] = sum.length() * hz
	return 20.0 * log(maxf(level[4200.0], level[5400.0]) / level[600.0]) / log(10.0)


func _torque(id: String, rpm: float, primary_length: float, bore: float) -> float:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[id]:
		spec.set(key, Presets.PRESETS[id][key])
	spec.header_primary_mm *= bore
	var layout := ExhaustLayout.build(spec)
	for p in layout.pipes:
		if p.kind == "primary":
			for k in p.pts.size():
				p.pts[k] = p.pts[0] + (p.pts[k] - p.pts[0]) * primary_length
	var sim := EngineSim.new()
	sim.fuel.set_kind(spec.fuel)
	sim.physics_dt = 1.0 / 1200.0
	sim.audio_enabled = false
	sim.set_audio_layout(layout, spec.cylinders)
	var sum := 0.0
	for i in 960:
		sim.rpm = rpm
		sim.omega = rpm * TAU / 60.0
		sim.step(sim.physics_dt, spec, 1.0, true, i < 120, true, false, 1.0)
		if i >= 600:
			sum += sim.torque / 360.0
	return sum


func _init() -> void:
	await process_frame
	var join := _echo([_pipe(0, 1.0, 573.0), _pipe(1, 3.0, 573.0), _pipe(-1, 3.0, 573.0, [0, 1])])
	var step := _echo([_pipe(0, 1.0, 573.0), _pipe(-1, 3.0, 1375.0, [0])])
	var open_end := _echo([_pipe(0, 1.0, 573.0)])
	var longer := _echo([_pipe(0, 2.0, 573.0)])
	print("echo: 2 into 1 %.2f (-0.33)  step %.2f (-0.41)  open %.2f (-1)  delay 1 m %.2f ms, 2 m %.2f ms" % [join.x, step.x, open_end.x, open_end.y * 1e3, longer.y * 1e3])
	check(absf(join.x + 0.333) < 0.06, "a 2 into 1 join returns a third of the wave, upside down")
	check(absf(step.x + 0.412) < 0.07, "a wider pipe returns part of the wave, upside down")
	check(open_end.x < -0.85 and open_end.x > -1.05, "an open end returns nearly the whole wave, upside down")
	check(absf(longer.y / open_end.y - 2.0) < 0.1, "twice the length, twice the delay")
	var copy := _step_rate_copy()
	print("copy of a 600 Hz note at the engine's step rate: %.1f dB" % copy)
	check(copy < -20.0, "the engine's step rate is not heard") # held flat, or timed wrongly, the copies are as loud as the note
	if EngineSim._pipe_answers:
		var stock := _torque("kawasaki_zx25r_se", 16000.0, 1.0, 1.0)
		var long_pipe := _torque("kawasaki_zx25r_se", 16000.0, 2.0, 1.0)
		var twin := _torque("yamaha_mt07", 9000.0, 1.0, 1.0)
		var narrow := _torque("yamaha_mt07", 9000.0, 1.0, 0.8)
		print("torque: SE 16,000 rpm %.2f, primaries x2 %.2f   MT-07 9,000 rpm %.2f, bore x0.8 %.2f" % [stock, long_pipe, twin, narrow])
		check(long_pipe < stock * 0.95, "primaries tuned far below 16,000 rpm cost torque there")
		check(narrow < twin * 0.97, "a narrow primary chokes a big twin at high rpm")
	print("pipe_geometry_test: %s" % ("PASS" if fails == 0 else "FAILED (%d)" % fails))
	quit(0 if fails == 0 else 1)
