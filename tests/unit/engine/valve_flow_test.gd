extends SceneTree

# Valve flow (Cylinder.flow_coefficient, docs/engine_physics/06): the measured bench curve, and the stagnation state at the valve.
#  [ref]  flow coefficient on seat area against El-Adawy et al. 2017 fig 5, mean of both rigs, 33.7 mm seats
#  [hand] the 1D runner hands the valve p0 = p (1 + (g-1)/2 M^2)^(g/(g-1)) of its moving gas, and the plain pressure of still gas
#  [ind]  native kernel and GDScript agree on a backflowing step
# Run: godot --headless --path . -s res://tests/unit/engine/valve_flow_test.gd   (exit 1 on failure)

const NATIVE_TOL := 1.0e-9
const RICARDO := [0.09, 0.18, 0.265, 0.34, 0.415, 0.485, 0.54, 0.58, 0.60] # lifts 1 to 9 mm
const FEV := [0.105, 0.195, 0.28, 0.36, 0.425, 0.475, 0.51, 0.545, 0.555]

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _bench() -> void:
	for i in RICARDO.size():
		var seat := Cylinder.flow_coefficient((i + 1) * 0.001, 0.0337)
		var gap := PI * (i + 1) * cos(PI / 4.0) * (33.7 + (i + 1) * 0.5) / (PI / 4.0 * 33.7 * 33.7) # open 45 deg seat gap over the seat area
		check(absf(seat - minf((RICARDO[i] + FEV[i]) * 0.5, gap)) < 0.002,
			"%d mm lift: %.3f, rigs %.3f and %.3f, seat gap %.3f" % [i + 1, seat, RICARDO[i], FEV[i], gap])
	check(Cylinder.flow_coefficient(0.0, 0.0337) == 0.0, "a shut valve passes nothing")
	check(Cylinder.flow_coefficient(0.020, 0.0337) == Cylinder.VALVE_FLOW[-1], "held at the last measured point above it")


func _stagnation() -> void:
	for speed: float in [0.0, 100.0]:
		var pipe := IntakeRunnerGas.new(0.2, 1.0e-3, 0.02)
		pipe.reset(101325.0, 300.0)
		var last: int = pipe._ru.size() - 1
		pipe._ru[last] = pipe._rho[last] * speed
		pipe._re[last] += 0.5 * pipe._rho[last] * speed * speed
		var seen: Array[float] = []
		var valve := func(p: float, t: float, _rise: float) -> float:
			seen.append_array([p, t])
			return 0.0
		pipe._step(1.0e-9, 101325.0, 300.0, valve, 300.0, 1.0e-3)
		var t0: float = seen[1] - speed * speed / (2.0 * 1004.5)
		var want := 101325.0 * pow(seen[1] / t0, 3.5)
		print("stagnation: %.0f m/s, the valve sees %.0f Pa, hand %.0f Pa" % [speed, seen[0], want])
		check(absf(seen[0] - want) < 60.0 and absf(t0 - 300.0) < 0.2, "%.0f m/s: valve sees %s Pa at %s K" % [speed, str(seen[0]), str(seen[1])])


# One backflowing step from the same state: cylinder above the port, valve half way through its opening, exhaust shut.
# The mass the cylinder loses is the flow through the port, so it stands in for the flow readout the cylinder no longer keeps.
func _step(native: bool) -> Dictionary:
	Cylinder.use_native = native
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["honda_cbr150r"]:
		spec.set(key, Presets.PRESETS["honda_cbr150r"][key])
	var c := Cylinder.new()
	c.setup(spec.bore_mm, spec.stroke_mm, spec.compression_ratio, spec.reciprocating_kg(), spec.rod_over_crank_radius())
	c.set_cams(spec)
	c.start_at((c.intake_open + c.intake_close) * 0.5)
	c.flow_step_deg = Cylinder.STEP_DEG
	c.temp = 300.0
	c.pressure = 120000.0
	c.mass = c.pressure * c.volume(c.phi) / (Cylinder.R * c.temp)
	c._u = c.mass * GasProperties.u(0.0, c.temp)
	c.port_p = 90000.0
	c.runner_q = 0.0
	var mass_before := c.mass
	var tank := FuelTank.new()
	tank.set_kind(spec.fuel)
	c.advance(2.0, 1.0 / 6000.0, Cylinder.P0, 300.0, 720.0, true, tank, 1.0, false, false, Cylinder.P0, 300.0)
	Cylinder.use_native = true
	return {"mass": c.mass, "temp": c.temp, "pressure": c.pressure, "port_p": c.port_p, "runner_q": c.runner_q, "mass_change": c.mass - mass_before}


func _steps() -> void:
	var gd := _step(false)
	check(gd["mass_change"] < 0.0, "the step backflows (the cylinder loses %s kg)" % str(gd["mass_change"]))
	if not Cylinder.native_available:
		print("SKIP native: the CylinderKernel library is not loaded")
		return
	var nat := _step(true)
	for key in gd:
		var a: float = gd[key]
		var b: float = nat[key]
		check(absf(a - b) <= NATIVE_TOL * maxf(1.0, maxf(absf(a), absf(b))) or absf(a - b) <= NATIVE_TOL * absf(gd["mass"]), "backflow step %s: gdscript %s native %s" % [key, str(a), str(b)])
	print("backflow step: the cylinder loses %s kg on gdscript, %s kg on native" % [str(gd["mass_change"]), str(nat["mass_change"])])

func _init() -> void:
	await process_frame
	_bench()
	_stagnation()
	_steps()
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)
