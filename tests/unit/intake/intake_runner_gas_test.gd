extends SceneTree

# The 1D intake runner (IntakeRunnerGas): at rest it stays at rest, it conserves mass, and a closed-open pipe rings at the
# quarter-wave frequency a/(4L) (docs/engine_physics/06 section 6.5) whatever the cell size.
# Run: godot --headless --path . -s tests/unit/intake/intake_runner_gas_test.gd

const IntakeRunnerGas := preload("res://scripts/intake/intake_runner_gas.gd")
const P := 101325.0
const T := 300.0

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func ring_frequency(length: float, cell: float) -> float:
	var pipe := IntakeRunnerGas.new(length, 6.6e-4, cell)
	pipe.reset(P, T)
	var pulse_left := [2.0e-4]
	var kick := func(_p: float, _t: float) -> float:
		return 0.5 if pulse_left[0] > 0.0 else 0.0
	# a short draw at the valve, then the valve is closed and the pipe rings
	var h := 2.0e-5
	var time := 0.0
	var ups: Array[float] = []
	var prev := 0.0
	while time < 0.03:
		pipe.advance(h, P, T, kick)
		pulse_left[0] -= h
		time += h
		var d := pipe.valve_pressure() - P
		if time > 4.0e-4 and prev < 0.0 and d >= 0.0:
			ups.append(time)
		prev = d
	if ups.size() < 3:
		return 0.0
	return float(ups.size() - 1) / (ups[ups.size() - 1] - ups[0])


func _init() -> void:
	# rest
	var rest := IntakeRunnerGas.new(0.2, 6.6e-4)
	rest.reset(P, T)
	var m0 := rest.air_mass()
	var none := func(_p: float, _t: float) -> float: return 0.0
	rest.advance(0.05, P, T, none)
	check(absf(rest.valve_pressure() - P) < 5.0, "a pipe at the reservoir state stays there, p = %.1f" % rest.valve_pressure())
	check(absf(rest.air_mass() - m0) < 1e-9, "a pipe at rest keeps its mass")

	# mass balance: what came in the bellmouth minus what the valve took is what the pipe gained
	var pipe := IntakeRunnerGas.new(0.2, 6.6e-4)
	pipe.reset(P, T)
	var before := pipe.air_mass()
	var draw := func(_p: float, _t: float) -> float: return 0.05
	pipe.advance(0.01, P, T, draw)
	var gained := pipe.air_mass() - before
	var booked := pipe.bellmouth_kg - pipe.drawn_kg
	check(absf(gained - booked) < 1e-9 * maxf(before, 1.0), "mass balance: gained %.9f booked %.9f" % [gained, booked])
	check(pipe.drawn_kg > 0.0 and pipe.bellmouth_kg > 0.0, "the draw pulls air in through the bellmouth")

	# quarter-wave
	var length := 0.3
	var a := sqrt(IntakeRunnerGas.GAMMA * IntakeRunnerGas.R * T)
	var expect := a / (4.0 * length)
	var f1 := ring_frequency(length, 0.01)
	var f2 := ring_frequency(length, 0.005)
	print("quarter-wave expected %.1f Hz, cell 10 mm %.1f Hz, cell 5 mm %.1f Hz" % [expect, f1, f2])
	check(f1 > 0.0 and absf(f1 - expect) / expect < 0.08, "closed-open ring within 8%% of a/4L: %.1f vs %.1f" % [f1, expect])
	check(f2 > 0.0 and absf(f2 - f1) / maxf(f2, 1.0) < 0.02, "halving the cell moves the ring under 2%%: %.1f vs %.1f" % [f1, f2])

	print("PASS intake_runner_gas_test" if _fails == 0 else "FAIL intake_runner_gas_test %d" % _fails)
	quit(1 if _fails > 0 else 0)
