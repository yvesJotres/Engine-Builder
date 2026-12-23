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
	var kick := func(_p: float, _t: float, _r: float) -> float:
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


# Peak swing of the valve pressure between 6 and 10 ms after a short draw: what is left of the wave after several periods.
func ring_left(cell: float) -> float:
	var pipe := IntakeRunnerGas.new(0.3, 6.6e-4, cell)
	pipe.reset(P, T)
	var pulse_left := [1.0e-3]
	var kick := func(_p: float, _t: float, _r: float) -> float:
		return 0.05 if pulse_left[0] > 0.0 else 0.0
	var h := 2.0e-5
	var time := 0.0
	var peak := 0.0
	while time < 0.010:
		pipe.advance(h, P, T, kick)
		pulse_left[0] -= h
		time += h
		if time > 0.006:
			peak = maxf(peak, absf(pipe.valve_pressure() - P))
	return peak


func _init() -> void:
	# rest
	var rest := IntakeRunnerGas.new(0.2, 6.6e-4)
	rest.reset(P, T)
	var m0 := rest.air_mass()
	var none := func(_p: float, _t: float, _r: float) -> float: return 0.0
	rest.advance(0.05, P, T, none)
	check(absf(rest.valve_pressure() - P) < 5.0, "a pipe at the reservoir state stays there, p = %.1f" % rest.valve_pressure())
	check(absf(rest.air_mass() - m0) < 1e-9, "a pipe at rest keeps its mass")

	# mass balance: what came in the bellmouth minus what the valve took is what the pipe gained
	var pipe := IntakeRunnerGas.new(0.2, 6.6e-4)
	pipe.reset(P, T)
	var before := pipe.air_mass()
	var draw := func(_p: float, _t: float, _r: float) -> float: return 0.05
	pipe.advance(0.01, P, T, draw)
	var gained := pipe.air_mass() - before
	var booked := pipe.bellmouth_kg - pipe.drawn_kg
	check(absf(gained - booked) < 1e-9 * maxf(before, 1.0), "mass balance: gained %.9f booked %.9f" % [gained, booked])
	check(pipe.drawn_kg > 0.0 and pipe.bellmouth_kg > 0.0, "the draw pulls air in through the bellmouth")

	# hot gas standing in the pipe (pushed back in overlap) over a cold reservoir at lower pressure must blow out of the open end, not ignore it
	var hot := IntakeRunnerGas.new(0.125, 6.6e-4)
	hot.reset(P, 900.0)
	hot.advance(2.0e-4, 0.5 * P, T, none)
	check(hot.bellmouth_kg < 0.0, "hot gas leaves toward a lower pressure, bellmouth %.9f kg" % hot.bellmouth_kg)

	# a warm pipe drawn on for many pipe volumes fills with the reservoir's cold air: what enters carries the reservoir's temperature
	var warm := IntakeRunnerGas.new(0.2, 6.6e-4)
	warm.reset(P, 900.0)
	var pull := func(_p: float, _t: float, _r: float) -> float: return 0.02
	warm.advance(0.05, P, T, pull)
	check(absf(warm.valve_temperature() - T) < 15.0, "fresh air replaces the hot gas, valve end at %.0f K" % warm.valve_temperature())

	# a small cylinder on a wide-open valve: it fills and settles, without the flow reversing step after step (that pumped the
	# cylinder's heat away: hot gas out, cold gas back)
	var stiff := IntakeRunnerGas.new(0.2, 6.6e-4)
	stiff.reset(P, T)
	var v_cyl := 4.0e-5
	var p_cyl := [40000.0]
	var orifice := func(pp: float, _t: float, rise: float) -> float:
		var dp: float = pp - (p_cyl[0] + rise)
		return signf(dp) * 6.0e-4 * sqrt(2.0 * 1.2 * absf(dp))
	var flips := 0
	var last_taken := 0.0
	for i in 40:
		var taken := stiff.advance(1.0e-4, P, T, orifice, T, Callable(), v_cyl)
		p_cyl[0] += IntakeRunnerGas.GAMMA * IntakeRunnerGas.R * T * taken / v_cyl
		if i > 0 and taken * last_taken < 0.0 and absf(taken) > 2.0e-7:
			flips += 1
		last_taken = taken
	check(flips <= 6, "a filling cylinder does not chatter, %d reversals in 40 steps" % flips)

	# quarter-wave
	var length := 0.3
	var a := sqrt(IntakeRunnerGas.GAMMA * IntakeRunnerGas.R * T)
	var expect := a / (4.0 * length)
	var f1 := ring_frequency(length, 0.01)
	var f2 := ring_frequency(length, 0.005)
	print("quarter-wave expected %.1f Hz, cell 10 mm %.1f Hz, cell 5 mm %.1f Hz" % [expect, f1, f2])
	check(f1 > 0.0 and absf(f1 - expect) / expect < 0.08, "closed-open ring within 8%% of a/4L: %.1f vs %.1f" % [f1, expect])
	check(f2 > 0.0 and absf(f2 - f1) / maxf(f2, 1.0) < 0.02, "halving the cell moves the ring under 2%%: %.1f vs %.1f" % [f1, f2])

	# the wave must survive on cells the game can afford: the coarse run keeps what the fine run keeps
	var coarse := ring_left(0.02)
	var fine := ring_left(0.005)
	print("wave left after 6-10 ms: 20 mm cells %.0f Pa, 5 mm cells %.0f Pa" % [coarse, fine])
	check(fine > 0.0 and coarse > 0.8 * fine, "20 mm cells keep at least 80%% of the 5 mm wave: %.0f vs %.0f Pa" % [coarse, fine])

	print("PASS intake_runner_gas_test" if _fails == 0 else "FAIL intake_runner_gas_test %d" % _fails)
	quit(1 if _fails > 0 else 0)
