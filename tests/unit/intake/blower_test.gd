extends SceneTree

# A crank-driven blower with a rated impeller speed (the H2R): boost follows the crank speed squared in work terms, not the throttle or a
# spool time; script and native agree; and the crank pays for the compression. Exits 1 on any failure.
# Run: godot --headless --path . -s res://tests/unit/intake/blower_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _h2r() -> EngineSpec:
	var s := EngineSpec.new()
	for k in Presets.PRESETS["kawasaki_h2r"]:
		s.set(k, Presets.PRESETS["kawasaki_h2r"][k])
	return s


func _dict(s: EngineSpec) -> Dictionary:
	var d := {}
	for k in ["mechanical_blower", "max_boost_ratio", "supercharger_drive_ratio", "supercharger_rated_rpm", "boost_spool_time", "throttle_bore_mm", "throttle_count", "cylinders"]:
		d[k] = s.get(k)
	return d


# Boost after one short step at this crank speed and throttle, from the script or the native intake.
func _boost(s: EngineSpec, rpm: float, throttle: float, native: bool) -> float:
	var air: Object = IntakeNative.new() if native else EngineAir.new()
	if native:
		air.setup(_dict(s), {})
		air.manifold_update(0.001, throttle, 0.05, rpm, true, 0.0)
	else:
		air.setup(s)
		air.manifold_update(0.001, throttle, 0.05, s, rpm, true, 0.0)
	return air.boost_ratio


class FreeBlower extends EngineSim:
	func _compressor_power_w(_spec: EngineSpec) -> float:
		return 0.0


# Mean crank torque over the last half second at a held 12,000 rpm, full throttle, and what the blower's compression costs there.
func _held(sim: EngineSim) -> Dictionary:
	var spec: EngineSpec = DynoRunner.spec_for("kawasaki_h2r")
	sim.fuel.set_kind(spec.fuel)
	sim.running = true
	var out := {"nm": 0.0, "cost": 0.0}
	for i in 1200:
		sim.omega = 12000.0 * TAU / 60.0
		sim.rpm = 12000.0
		sim.step(1.0 / 1200.0, spec, 1.0, true, false, true, false, 1.0)
		if i >= 600:
			out.nm += sim.torque / 600.0
			out.cost += sim._compressor_power_w(spec) / (12000.0 * TAU / 60.0) / 600.0
	return out


func _init() -> void:
	await process_frame
	var s := _h2r()
	check(s.supercharger_drive_ratio == 9.2 and s.supercharger_blades == 12, "the H2R uses Kawasaki's 9.2x drive and 12 blades")
	for native in [false, true]:
		var tag := "native" if native else "script"
		check(absf(_boost(s, 14000.0, 1.0, native) - 2.4) < 1e-6, "%s: 2.4 at the rated speed" % tag)
		check(absf(_boost(s, 15000.0, 1.0, native) - 2.4) < 1e-6, "%s: 2.4 is the most it makes" % tag)
		# half the speed is a quarter of the isentropic work: (1 + (2.4^(2/7) - 1) / 4)^3.5
		var half := pow(1.0 + (pow(2.4, 2.0 / 7.0) - 1.0) / 4.0, 3.5)
		check(absf(_boost(s, 7000.0, 1.0, native) - half) < 1e-6, "%s: half speed gives %.4f, got %.4f" % [tag, half, _boost(s, 7000.0, 1.0, native)])
		check(_boost(s, 7000.0, 0.1, native) == _boost(s, 7000.0, 1.0, native), "%s: the throttle is after the blower" % tag)
		check(_boost(s, 0.0, 1.0, native) == 1.0, "%s: no boost at rest" % tag)
	for rpm in range(0, 15001, 500):
		check(absf(_boost(s, rpm, 0.7, true) - _boost(s, rpm, 0.7, false)) < 1e-9, "script and native agree at %d rpm" % rpm)
	# without a rated speed the blower keeps the old throttle-following boost
	var old := _h2r()
	old.supercharger_rated_rpm = 0.0
	old.boost_spool_time = 0.0
	check(_boost(old, 1000.0, 1.0, false) > 1.05, "no rated speed: boost still follows the throttle")
	# the crank pays: the power is the isentropic work of the air it moves
	var sim := EngineSim.new()
	sim._carb_air_kg_s = 0.2
	sim.intake.boost_ratio = 2.4
	var want := 0.2 * GasProperties.cp_air(Cylinder.T0) * Cylinder.T0 * (pow(2.4, 2.0 / 7.0) - 1.0)
	check(absf(sim._compressor_power_w(s) - want) < 1.0, "compression power %.0f W, expected %.0f" % [sim._compressor_power_w(s), want])
	sim.intake.boost_ratio = 1.0
	check(sim._compressor_power_w(s) == 0.0, "no boost costs nothing")
	check(IntakeNative.new().has_method(&"has_geared_blower"), "the library carries the blower model's marker")
	var paying := _held(EngineSim.new())
	var free := _held(FreeBlower.new())
	check(paying.cost > 5.0 and absf(free.nm - paying.nm - paying.cost) < 1.0, "the crank loses the blower's %.1f Nm, lost %.1f" % [paying.cost, free.nm - paying.nm])
	print("blower_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(1 if _fails > 0 else 0)
