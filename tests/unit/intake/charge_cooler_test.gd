extends SceneTree

# Charge heating and the intercooler, script and native.
# Hand values, boost ratio 2.5, ambient 300 K, gamma 1.4:
#   isentropic outlet  T = 300 x 2.5^(0.4/1.4) = 300 x 1.29918 = 389.75 K  (the least heating any compressor gives)
#   efficiency 0.75    T = 300 x (1 + 0.29918 / 0.75) = 419.7 K
#   cooler 0.65        T = 419.7 - 0.65 x (419.7 - 300) = 341.9 K
#   pressure drop 10 % of the rise: supply = P0 x (1 + 1.5 x 0.9) = 2.35 P0
# With no boost the charge stays at exactly 300 K, which keeps every unboosted engine as it was.
# Run: godot --headless --path . -s res://tests/unit/intake/charge_cooler_test.gd

const KEYS := ["electric_compressor", "mechanical_blower", "compressor_map_id", "max_boost_ratio", "compressor_battery_wh", "compressor_power_w",
	"compressor_charge_w", "boost_spool_time", "compressor_inertia_kgm2", "wastegate_type", "wastegate_pressure_ratio",
	"turbine_efficiency", "intake_area_scale", "throttle_bore_mm", "throttle_count", "manifold_volume_scale",
	"compressor_exducer_mm", "compressor_exit_blade_height_mm", "compressor_backsweep_deg", "compressor_slip_factor",
	"compressor_efficiency", "compressor_inducer_area_mm2", "compressor_count", "intercooler_effectiveness", "intercooler_pressure_drop"]

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


# Runs both implementations at full throttle until the boost has settled; returns [script air, native].
func _run(boost: float, eta: float, eff: float, drop: float) -> Array:
	var spec := EngineSpec.new()
	spec.max_boost_ratio = boost
	spec.compressor_efficiency = eta
	spec.intercooler_effectiveness = eff
	spec.intercooler_pressure_drop = drop
	var air := EngineAir.new()
	air.setup(spec)
	var d := {}
	for k in KEYS:
		d[k] = spec.get(k)
	var nat := IntakeNative.new()
	nat.setup(d, {})
	for i in 6000:
		air.manifold_update(1.0 / 600.0, 1.0, 0.01, spec, 4000.0, true, 0.0)
		nat.manifold_update(1.0 / 600.0, 1.0, 0.01, 4000.0, true, 0.0)
	return [air, nat]


func _init() -> void:
	await process_frame
	if not ClassDB.class_exists("IntakeNative"):
		print("SKIP: IntakeNative is not registered")
		quit(2)
		return
	var r := _run(2.5, 0.0, 0.0, 0.0) # no efficiency given: the isentropic lower bound
	check(absf(r[0].charge_temp_k - 389.75) < 0.1, "isentropic outlet %.2f K, hand value 389.75" % r[0].charge_temp_k)
	check(absf(r[1].charge_temp_k - r[0].charge_temp_k) < 1e-9, "native and script agree: %.6f vs %.6f" % [r[1].charge_temp_k, r[0].charge_temp_k])
	r = _run(2.5, 0.75, 0.0, 0.0)
	check(absf(r[0].charge_temp_k - 419.7) < 0.1, "efficiency 0.75 outlet %.2f K, hand value 419.7" % r[0].charge_temp_k)
	r = _run(2.5, 0.75, 0.65, 0.0)
	check(absf(r[0].charge_temp_k - 341.9) < 0.1, "cooled outlet %.2f K, hand value 341.9" % r[0].charge_temp_k)
	check(absf(r[1].charge_temp_k - r[0].charge_temp_k) < 1e-9, "native and script agree with a cooler")
	var no_cooler := _run(2.5, 0.75, 0.0, 0.0)
	check(r[0].charge_temp_k < no_cooler[0].charge_temp_k, "a cooler lowers the charge temperature")
	check(r[0].pressure >= no_cooler[0].pressure * 0.99, "a cooler without a pressure drop keeps the manifold pressure (colder air, same supply)")
	r = _run(2.5, 0.75, 0.65, 0.1)
	check(absf(r[0].supply_pa / EngineAir.P0 - 2.35) < 0.01, "supply %.3f x P0 with a 10 percent drop, hand value 2.35" % (r[0].supply_pa / EngineAir.P0))
	check(absf(r[1].supply_pa - r[0].supply_pa) < 1e-6, "native and script agree on the supply pressure")
	# a boost of 1: the charge is exactly the ambient 300 K, with or without cooler numbers
	r = _run(1.0, 0.75, 0.65, 0.1)
	check(r[0].charge_temp_k == 300.0 and r[1].charge_temp_k == 300.0, "no boost: the charge stays at exactly 300 K")
	print("charge_cooler_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(1 if _fails > 0 else 0)
