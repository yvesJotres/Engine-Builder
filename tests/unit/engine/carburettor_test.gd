extends SceneTree

# The carburettor's fuel metering (scripts/fuel/carburettor.gd): the mixture follows from the jet equation, not from a lambda map.
# Exits 1 on any failure. Run: godot --headless --path . -s res://tests/unit/engine/carburettor_test.gd

const AREA := PI / 4.0 * 0.028 * 0.028 # one 28 mm barrel
const RHO_F := 745.0
const AFR := 14.7
const DT := 1.0 / 2400.0

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _needle() -> PackedFloat64Array:
	# jetting lambda from idle to wide open, as the default lambda map's redline column runs
	return PackedFloat64Array([1.0, 0.92, 0.89, 0.87, 0.87, 0.86, 0.85, 0.85, 0.85, 0.85, 0.85])


func _carb(float_mm: float, pump_ml: float) -> Carburettor:
	var c := Carburettor.new()
	c.configure(AREA, AFR, RHO_F, float_mm * 0.001, pump_ml * 1.0e-6, _needle())
	return c


# Settles the carburettor at a steady throttle and air flow: the plate flow through the sim's own throttle law is not needed, the
# test hands the flow in. Returns lambda after the film has settled.
func _settle(c: Carburettor, s: float, plate_flow: float, supply_pa := EngineAir.P0, temp_k := EngineAir.T0, seconds := 10.0) -> float:
	var lam := 0.0
	for i in int(seconds / DT):
		lam = c.step(DT, s, plate_flow, 0.0, 0.0, supply_pa * 0.97, supply_pa, temp_k)
	return lam


func _init() -> void:
	await process_frame

	# Heywood: with no float head, the jets hold the jetted lambda at every slide position and air flow, because air and fuel both go as
	# the square root of the venturi depression.
	var c := _carb(0.0, 0.0)
	for s in [1.0, 0.6, 0.3]:
		for flow in [0.005, 0.02, 0.05]:
			c.reset()
			var lam := _settle(c, s, flow)
			check(absf(lam - c.needle_lambda(s)) < 1.0e-6, "slide %.1f, flow %.3f kg/s: lambda %.6f should equal the needle's %.6f" % [s, flow, lam, c.needle_lambda(s)])

	# Heywood: the mixture follows the square root of the air density. Hot air is thinner and runs richer, air at altitude too.
	c.reset()
	var std := _settle(c, 1.0, 0.03)
	c.reset()
	var hot := _settle(c, 1.0, 0.03, EngineAir.P0, 330.0)
	check(absf(hot / std - sqrt(300.0 / 330.0)) < 1.0e-6, "hot air: lambda ratio %.6f, expected sqrt(rho ratio) %.6f" % [hot / std, sqrt(300.0 / 330.0)])
	c.reset()
	var high := _settle(c, 1.0, 0.03, 0.8 * EngineAir.P0)
	check(absf(high / std - sqrt(0.8)) < 1.0e-6, "thin air: lambda ratio %.6f, expected %.6f" % [high / std, sqrt(0.8)])

	# the float level below the jet exit starves the main jet at low venturi depression: the mixture leans as the flow falls and the
	# main circuit shuts off once the depression is under rho_f * g * h
	var head := _carb(5.0, 0.0)
	var lam_hi := _settle(head, 1.0, 0.05)
	head.reset()
	var lam_lo := _settle(head, 1.0, 0.01)
	check(lam_lo > lam_hi, "a float head leans the mixture at low flow, got %.3f at low and %.3f at high flow" % [lam_lo, lam_hi])
	check(lam_hi > std, "and costs some richness even at high flow, got %.4f against %.4f" % [lam_hi, std])
	head.reset()
	_settle(head, 1.0, 0.0005, EngineAir.P0, EngineAir.T0, 1.0)
	check(head.main_kg_s == 0.0, "the main jet is dry below the fuel head, flow %f kg/s" % head.main_kg_s)

	# idle circuit: with the throttle shut the air is the bypass air, choked at idle, and the pilot jet is sized to give the idle lambda at
	# the vacuum where the choke begins; a deeper vacuum feeds more fuel than air
	var bypass_area := 2.4e-6
	var air := EngineAir.new()
	var choke_pr := pow(2.0 / (EngineAir.GAMMA + 1.0), EngineAir.GAMMA / (EngineAir.GAMMA - 1.0))
	var lam_at := {}
	for pr in [choke_pr, 0.3]:
		var idle := _carb(0.0, 0.0)
		air.pressure = pr * EngineAir.P0
		var bypass_flow := air._orifice(bypass_area)
		var lam_idle := 0.0
		for i in int(10.0 / DT):
			lam_idle = idle.step(DT, 0.0, 0.0, bypass_flow, bypass_area, air.pressure, EngineAir.P0, EngineAir.T0)
		check(idle.main_kg_s == 0.0, "no main fuel with the slide shut")
		lam_at[pr] = lam_idle
	check(absf(lam_at[choke_pr] - 1.0) < 1.0e-6, "idle lambda %.6f at the choke vacuum should be the needle's idle lambda" % lam_at[choke_pr])
	check(lam_at[0.3] < lam_at[choke_pr], "a deeper idle vacuum runs richer: %.3f against %.3f" % [lam_at[0.3], lam_at[choke_pr]])

	# wall film: fuel is conserved, a quick opening runs lean until the film builds, and the accelerator pump covers it
	var snap_flow := 0.03
	var lean := _carb(0.0, 0.0)
	var steady := _settle(lean, 0.2, 0.005)
	var fuel_total := 0.0
	var first := lean.step(DT, 1.0, snap_flow, 0.0, 0.0, 0.97 * EngineAir.P0, EngineAir.P0, EngineAir.T0)
	check(first > lean.needle_lambda(1.0) * 1.2, "a snap opening runs lean for a moment: lambda %.3f, steady %.3f" % [first, lean.needle_lambda(1.0)])
	var metered := lean.main_kg_s + lean.pilot_kg_s + lean.pump_kg_s
	var film_before := lean.film_kg
	var delivered := lean.to_cylinder_kg_s
	for i in 100:
		var film_start := lean.film_kg
		lean.step(DT, 1.0, snap_flow, 0.0, 0.0, 0.97 * EngineAir.P0, EngineAir.P0, EngineAir.T0)
		var fuel_in := lean.main_kg_s + lean.pilot_kg_s + lean.pump_kg_s
		check(absf(fuel_in - lean.to_cylinder_kg_s - (lean.film_kg - film_start) / DT) <= 1.0e-12 * maxf(fuel_in, 1.0e-9), "fuel is conserved through the wall film")
		if i == 0:
			break
	check(metered > delivered and film_before > 0.0, "the film holds back part of the fuel")
	var settled := _settle(lean, 1.0, snap_flow)
	check(absf(settled - lean.needle_lambda(1.0)) < 1.0e-6, "the film settles to the jetted lambda, got %.6f" % settled)
	var pumped := _carb(0.0, 0.12)
	_settle(pumped, 0.2, 0.005)
	var first_pumped := pumped.step(DT, 1.0, snap_flow, 0.0, 0.0, 0.97 * EngineAir.P0, EngineAir.P0, EngineAir.T0)
	check(first_pumped < first, "the accelerator pump leans the snap less: %.3f against %.3f" % [first_pumped, first])
	var pumped_later := 0.0
	for i in int(10.0 / DT):
		pumped_later = pumped.step(DT, 1.0, snap_flow, 0.0, 0.0, 0.97 * EngineAir.P0, EngineAir.P0, EngineAir.T0)
	check(absf(pumped_later - pumped.needle_lambda(1.0)) < 1.0e-6 and pumped.pump_kg < 1.0e-12, "the pump runs dry and the mixture returns to the jetted lambda")

	# in the simulator: the two-stroke carburettors run on this model, and injected engines do not
	var sim := EngineSim.new()
	var rd := EngineSpec.new()
	for key in Presets.PRESETS["yamaha_rd350"].keys():
		rd.set(key, Presets.PRESETS["yamaha_rd350"][key])
	sim.fuel.set_kind(rd.fuel)
	sim.physics_dt = 1.0 / 2400.0
	for i in 60:
		for j in 40:
			sim.step(sim.physics_dt, rd, 0.0, true, true, false, false, 1.0)
	check(sim.carb.venturi_area_m2 > 0.0, "the RD350's carburettor is configured from its bore")
	check(sim.carb.lambda_now != 1.0 or sim.carb.film_kg > 0.0, "the RD350 meters its fuel through the carburettor while cranking")

	print("carburettor_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(0 if _fails == 0 else 1)
