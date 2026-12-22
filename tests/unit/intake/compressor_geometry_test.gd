extends SceneTree

# Geometry-driven compressor (Turbo.compressor_geometry / update_geometry and the native twin). Hand-calculated values:
#   D2 = 60 mm, sigma = 0.9, eta = 0.75, T01 = 300 K, p01 = 101325 Pa, cp = 1005, gamma = 1.4, R = 287.
#   omega = 10,000 rad/s  ->  U2 = 10000 * 0.030 = 300 m/s.
#   Zero flow, radial blades: c_theta2 = 0.9 * 300 = 270 m/s, w = U2 * c_theta2 = 81,000 J/kg.
#   PR = (1 + 0.75 * 81000 / (1005 * 300)) ^ 3.5 = 1.201493 ^ 3.5 = 1.9012.
#   Choke (inducer 1500 mm2): m_max = A p01 sqrt(gamma/(R T01)) (2/(gamma+1))^3 = 1.5e-3 * 236.4 = 0.3546 kg/s.
# Also: a radial wheel's work does not depend on flow, a backswept wheel's falls with flow (Euler work, slip), the shaft energy
# changes by (turbine - compressor power) dt, and script and native agree. Run: godot --headless --path . -s res://tests/unit/intake/compressor_geometry_test.gd

const SPEC_KEYS := ["electric_compressor", "mechanical_blower", "compressor_map_id", "max_boost_ratio", "compressor_battery_wh", "compressor_power_w",
	"compressor_charge_w", "boost_spool_time", "compressor_inertia_kgm2", "wastegate_type", "wastegate_pressure_ratio",
	"turbine_efficiency", "intake_area_scale", "throttle_bore_mm", "throttle_count", "manifold_volume_scale",
	"compressor_exducer_mm", "compressor_exit_blade_height_mm", "compressor_backsweep_deg", "compressor_slip_factor",
	"compressor_efficiency", "compressor_inducer_area_mm2", "compressor_count", "intercooler_effectiveness", "intercooler_pressure_drop"]

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _spec(backsweep: float, count: int) -> EngineSpec:
	var s := EngineSpec.new()
	s.compressor_exducer_mm = 60.0
	s.compressor_exit_blade_height_mm = 5.0
	s.compressor_backsweep_deg = backsweep
	s.compressor_slip_factor = 0.9
	s.compressor_efficiency = 0.75
	s.compressor_inducer_area_mm2 = 1500.0
	s.compressor_count = count
	s.compressor_inertia_kgm2 = 0.00005
	s.wastegate_type = "none"
	return s


func _init() -> void:
	await process_frame
	var omega := 10000.0
	var radial := _spec(0.0, 1)
	# not given / partial / full
	check(not EngineSpec.new().compressor_geometry_given(), "a default spec must not claim geometry")
	var partial := _spec(0.0, 1)
	partial.compressor_slip_factor = 0.0
	check(not partial.compressor_geometry_given() and partial.validation_warning() != "", "a partial geometry set must warn and stay inactive")
	check(radial.compressor_geometry_given() and radial.validation_warning() == "", "a full radial set is valid: %s" % radial.validation_warning())

	# a crank-driven blower is not modelled by the geometry compressor: it must stay on its own model and warn
	var blower := _spec(0.0, 1)
	blower.mechanical_blower = true
	check(blower.validation_warning() != "" and not EngineAir.new().uses_compressor_geometry(blower), "a blower with geometry must warn and stay off the geometry path")

	# hand value: zero flow
	var r := Turbo.compressor_geometry(omega, 0.0, radial, 300.0, 101325.0)
	check(absf(r["work"] - 81000.0) < 1.0, "zero-flow work %.1f, hand value 81000" % r["work"])
	check(absf(r["pr"] - 1.9012) < 0.002, "zero-flow PR %.4f, hand value 1.9012" % r["pr"])
	# radial blades: the work does not change with flow
	var rf := Turbo.compressor_geometry(omega, 0.1, radial, 300.0, 101325.0)
	check(absf(rf["work"] - 81000.0) < 1.0, "radial work with flow %.1f, expected 81000" % rf["work"])
	# backswept blades: the exit whirl falls as flow rises
	var back := _spec(30.0, 1)
	var b0 := Turbo.compressor_geometry(omega, 0.0, back, 300.0, 101325.0)
	var b1 := Turbo.compressor_geometry(omega, 0.1, back, 300.0, 101325.0)
	check(absf(b0["work"] - 81000.0) < 1.0 and b1["work"] < b0["work"] - 1000.0, "backswept work must fall with flow: %.0f -> %.0f" % [b0["work"], b1["work"]])
	# choke
	var ch := Turbo.compressor_geometry(omega, 0.5, radial, 300.0, 101325.0)
	check(ch["choked"] and absf(ch["flow"] - 0.3546) < 0.002, "choked flow %.4f, hand value 0.3546" % ch["flow"])
	var two := _spec(0.0, 2)
	var t2 := Turbo.compressor_geometry(omega, 0.7, two, 300.0, 101325.0)
	check(not t2["choked"] and absf(t2["flow"] - 0.7) < 1e-9, "two turbos share 0.7 kg/s without choking")

	# energy balance with no turbine power (wastegate none, exhaust at atmosphere): E drops by the compressor work
	var air := EngineAir.new()
	air.setup(radial)
	air.compressor_speed_rpm = omega * 60.0 / TAU
	air.compressor_flow_avg = 0.1
	var dt := 1e-4
	air.manifold_update(dt, 1.0, 0.1, radial, 4000.0, true, 0.0)
	var e0 := 0.5 * radial.compressor_inertia_kgm2 * omega * omega
	var w1 := air.compressor_speed_rpm * TAU / 60.0
	var e1 := 0.5 * radial.compressor_inertia_kgm2 * w1 * w1
	var expect := -0.1 * 81000.0 * dt
	check(absf((e1 - e0) - expect) < 0.02 * absf(expect), "shaft energy change %.4f J, expected %.4f J" % [e1 - e0, expect])
	# and with exhaust above atmosphere a stopped shaft spins up from rest
	var air2 := EngineAir.new()
	air2.setup(radial)
	radial.wastegate_type = "internal"
	radial.wastegate_pressure_ratio = 3.0
	air2.exhaust_pa = 150000.0
	for i in 2000:
		air2.manifold_update(1.0 / 2000.0, 1.0, 0.02, radial, 4000.0, true, 0.0)
	check(air2.compressor_speed_rpm > 1000.0 and air2.boost_ratio > 1.0, "a shaft at rest should spin up under exhaust pressure: %.0f rpm, boost %.3f" % [air2.compressor_speed_rpm, air2.boost_ratio])

	# script vs native, same run
	if not ClassDB.class_exists("IntakeNative"):
		print("SKIP native: IntakeNative is not registered")
	else:
		var sp := _spec(30.0, 2)
		sp.wastegate_type = "internal"
		sp.wastegate_pressure_ratio = 3.0
		var a := EngineAir.new()
		a.setup(sp)
		var d := {}
		for k in SPEC_KEYS:
			d[k] = sp.get(k)
		var n := IntakeNative.new()
		n.setup(d, {})
		a.exhaust_pa = 160000.0
		n.set_exhaust_pa(160000.0)
		var worst := 0.0
		for i in 3000:
			var drawn := 0.03 * a.pressure / EngineAir.P0
			a.manifold_update(1.0 / 1000.0, 1.0, drawn, sp, 5000.0, true, 0.0)
			n.manifold_update(1.0 / 1000.0, 1.0, drawn, 5000.0, true, 0.0)
			worst = maxf(worst, absf(a.boost_ratio - n.get_boost_ratio()))
			worst = maxf(worst, absf(a.compressor_speed_rpm - n.get_compressor_speed_rpm()) / maxf(a.compressor_speed_rpm, 1.0))
		check(worst < 1e-6, "script and native differ by %s" % String.num_scientific(worst))
		check(a.boost_ratio > 1.0, "parity run should build boost, got %.3f" % a.boost_ratio)
		print("parity worst difference %s, boost %.3f at %.0f rpm" % [String.num_scientific(worst), a.boost_ratio, a.compressor_speed_rpm])
	print("compressor_geometry_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(1 if _fails > 0 else 0)
