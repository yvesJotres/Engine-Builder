extends SceneTree

# The intake port's dynamic-pressure loss (Cylinder.port_valve_flow, docs/engine_physics/06 section 6.6).
# The loss dp = K·m²/(2·rho·A²) sits in series with the valve and must oppose the flow in BOTH directions; before
# 2026-11-15 it was lagged one step and applied to inflow only, so backflow met no port loss at all.
#  [closed] the returned flow satisfies its own equation, m = valve_flow(port_p - dp(m)), forward, reverse and choked
#  [hand]   small pressure difference: two restrictions in series, 1/(CdA_eq)² = 1/(CdA)² + K/A_port²
#  [ind]    the loss lowers the flow in both directions, vanishes at equal pressure, and ignores the last step's flow
#  [ind]    native kernel and GDScript agree on a backflowing step
# Run: godot --headless --path . -s res://tests/unit/engine/intake_port_loss_test.gd   (exit 1 on failure)

const SOLVE_TOL := 1.0e-9
const NATIVE_TOL := 1.0e-9

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _loss(m: float, port_p: float, t_gas: float) -> float:
	return Cylinder.RUNNER_LOSS * m * absf(m) * Cylinder.R * t_gas / (2.0 * port_p * Cylinder.INTAKE_PORT_AREA * Cylinder.INTAKE_PORT_AREA)


func _closed() -> void:
	var worst := 0.0
	# [area m², port Pa, manifold K, cylinder Pa, cylinder K]: forward, reverse, near-equal, choked both ways, hot backflow
	for st in [[6.0e-4, 100000.0, 300.0, 90000.0, 320.0], [6.0e-4, 100000.0, 300.0, 120000.0, 300.0],
			[1.5e-3, 95000.0, 310.0, 60000.0, 350.0], [1.5e-3, 30000.0, 300.0, 101325.0, 1200.0],
			[2.4e-3, 91869.0, 286.0, 259195.0, 2150.0], [2.0e-3, 180000.0, 330.0, 60000.0, 400.0],
			[8.0e-4, 100000.0, 300.0, 100010.0, 900.0], [8.0e-4, 100000.0, 300.0, 99990.0, 320.0],
			[1.0e-5, 100000.0, 300.0, 50000.0, 320.0]]:
		var m := Cylinder.port_valve_flow(st[0], st[1], st[2], st[3], st[4])
		var back := Cylinder.mass_flow(st[0], st[1] - _loss(m, st[1], st[2] if m > 0.0 else st[4]), st[2], st[3], st[4])
		var err := absf(m - back) / maxf(absf(m), 1.0e-12)
		worst = maxf(worst, err)
		check(err <= SOLVE_TOL, "port %s Pa, cylinder %s Pa: flow %s does not satisfy its equation (%s), relative %s" % [str(st[1]), str(st[3]), str(m), str(back), str(err)])
	print("closed: worst relative residual %s" % String.num_scientific(worst))


func _hand() -> void:
	# 50 Pa across the pair at 100 kPa, 300 K: incompressible, so m = CdA_eq·sqrt(2·rho·dp)
	var area := 6.0e-4
	var p := 100000.0
	var dp := 50.0
	var rho := p / (Cylinder.R * 300.0)
	var cda := Cylinder.CD_VALVE * area
	var cda_eq := 1.0 / sqrt(1.0 / (cda * cda) + Cylinder.RUNNER_LOSS / (Cylinder.INTAKE_PORT_AREA * Cylinder.INTAKE_PORT_AREA))
	var want := cda_eq * sqrt(2.0 * rho * dp)
	var fwd := Cylinder.port_valve_flow(area, p, 300.0, p - dp, 300.0)
	var rev := Cylinder.port_valve_flow(area, p, 300.0, p + dp, 300.0)
	print("hand: series restriction %.6f kg/s, forward %.6f, reverse %.6f" % [want, fwd, rev])
	check(absf(fwd - want) / want < 0.005, "forward small-difference flow %s against the series form %s" % [str(fwd), str(want)])
	check(absf(-rev - want) / want < 0.005, "reverse small-difference flow %s against the series form %s" % [str(rev), str(-want)])


func _direction() -> void:
	var area := 6.0e-4
	var fwd0 := Cylinder.mass_flow(area, 100000.0, 300.0, 90000.0, 320.0)
	var fwd := Cylinder.port_valve_flow(area, 100000.0, 300.0, 90000.0, 320.0)
	var rev0 := Cylinder.mass_flow(area, 100000.0, 300.0, 120000.0, 300.0)
	var rev := Cylinder.port_valve_flow(area, 100000.0, 300.0, 120000.0, 300.0)
	print("direction: forward %.6f (no loss %.6f), reverse %.6f (no loss %.6f) kg/s" % [fwd, fwd0, rev, rev0])
	check(fwd > 0.0 and fwd < fwd0, "the loss lowers the inflow: %s against %s" % [str(fwd), str(fwd0)])
	check(rev < 0.0 and rev > rev0, "the loss lowers the backflow: %s against %s" % [str(rev), str(rev0)])
	check(Cylinder.port_valve_flow(area, 100000.0, 300.0, 100000.0, 500.0) == 0.0, "no flow at equal pressure")
	check(Cylinder.port_valve_flow(0.0, 100000.0, 300.0, 50000.0, 500.0) == 0.0, "no flow through a shut valve")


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
	_closed()
	_hand()
	_direction()
	_steps()
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)
