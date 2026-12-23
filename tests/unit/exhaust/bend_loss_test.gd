extends SceneTree

# A bend costs the pressure the handbook gives, and only a bend does: the coefficient, how a drawn pipe is split into bends, and the
# steady pressure drop the gas solver makes of it. Run: godot --headless --path . -s res://tests/unit/exhaust/bend_loss_test.gd

const M := ExhaustLayout.M
const RADIUS := 0.02 * M
const T_GAS := 600.0
const MDOT := 0.05

var failures := 0


func check(ok: bool, what: String) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		failures += 1


# straight, arc of `angles[i]` degrees at `bend_r` metres, straight, ... : one pipe in a plane
func pipe_of(angles: Array, bend_r: float, straight_m: float) -> ExhaustLayout.Pipe:
	var pipe := ExhaustLayout.Pipe.new()
	pipe.kind = "primary"
	pipe.cyl = 0
	var at := Vector3.ZERO
	var heading := 0.0
	pipe.pts.append(at)
	at += Vector3(cos(heading), sin(heading), 0) * straight_m * M
	pipe.pts.append(at)
	for angle in angles:
		var steps := 24
		for i in steps:
			var turn := deg_to_rad(angle) / steps
			at += Vector3(cos(heading + turn * 0.5), sin(heading + turn * 0.5), 0) * bend_r * M * absf(turn)
			heading += turn
			pipe.pts.append(at)
		at += Vector3(cos(heading), sin(heading), 0) * straight_m * M
		pipe.pts.append(at)
	for i in pipe.pts.size():
		pipe.radii.append(RADIUS)
	return pipe


func total(pipe: ExhaustLayout.Pipe) -> float:
	var sum := 0.0
	for k in pipe.bend_k():
		sum += k
	return sum


# mean gauge pressure at the start of the pipe under a steady flow of gas as hot as the wall
func inlet_pa(pipe: ExhaustLayout.Pipe) -> float:
	var layout := ExhaustLayout.new()
	layout.pipes.append(pipe)
	var gas := ExhaustGas.new()
	gas.build(layout)
	gas.record_audio = false
	var cp := ExhaustGas.GAMMA * ExhaustGas.R / (ExhaustGas.GAMMA - 1.0)
	var sum := 0.0
	for i in 12000: # 1.2 s, the last 0.2 s averaged
		gas.set_wall_temperature(T_GAS)
		gas.apply_valve(0, MDOT, MDOT * cp * T_GAS)
		gas.advance(1.0e-4)
		if i >= 10000:
			sum += (gas.station_pressure(0) - ExhaustGas.P0) / 2000.0
	return sum


func _init() -> void:
	# Idelchik diagram 6-1: 90 degrees at R/D 1, 2 and 4 is 0.21, 0.148, 0.105; at R/D 0.5 it is a mitred corner, 1.19
	for row in [[90.0, 1.0, 0.21], [90.0, 2.0, 0.1485], [90.0, 4.0, 0.105], [90.0, 0.5, 1.188], [30.0, 1.0, 0.0945], [180.0, 1.0, 0.2940]]:
		var k := ExhaustLayout.bend_loss(row[0], row[1])
		check(absf(k - row[2]) < 0.002, "%.0f degrees at R/D %.1f: %.3f (handbook %.3f)" % [row[0], row[1], k, row[2]])
	check(total(pipe_of([], 0.06, 0.5)) == 0.0, "a straight pipe has no bend loss")
	var one := total(pipe_of([90.0], 0.06, 0.4))
	check(absf(one - ExhaustLayout.bend_loss(90.0, 1.5)) < 0.01, "a drawn 90 degree arc reads as one bend (%.3f)" % one)
	var s_bend := total(pipe_of([45.0, -45.0], 0.06, 0.01))
	check(absf(s_bend - 2.0 * ExhaustLayout.bend_loss(45.0, 1.5)) < 0.02, "an S reads as two bends (%.3f)" % s_bend)
	var cat := pipe_of([90.0], 0.06, 0.4)
	cat.channel_m = 0.001
	check(total(cat) == 0.0, "a catalyst's channels are straight")

	var bent := pipe_of([90.0, 90.0, 90.0], 0.04, 0.3)
	var straight := pipe_of([], 0.04, bent.length_m())
	var drop := inlet_pa(bent) - inlet_pa(straight)
	var rho := ExhaustGas.P0 / (ExhaustGas.R * T_GAS)
	var speed := MDOT / (rho * PI * 0.02 * 0.02)
	var mu := 1.716e-5 * pow(T_GAS / 273.15, 1.5) * (273.15 + 110.4) / (T_GAS + 110.4)
	var re := rho * speed * 0.04 / mu
	var expected := total(bent) * 11.5 / pow(re, 0.19) * 0.5 * rho * speed * speed
	check(absf(drop / expected - 1.0) < 0.1, "three bends cost %.0f Pa in the solver, %.0f Pa by the handbook (Re %.0f)" % [drop, expected, re])
	for id in Presets.names(): # the layout the calibration dyno uses, built without a bike round it
		for pipe in ExhaustLayout.build(DynoRunner.spec_for(id)).pipes:
			if pipe.kind == "mid":
				check(total(pipe) < 0.5, "%s: the mid pipe is a sweep, not a kink (%.2f)" % [id, total(pipe)])
	print("bend_loss_test: %s" % ["PASSED" if failures == 0 else "FAILED"])
	quit(mini(failures, 1))
