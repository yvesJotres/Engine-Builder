extends SceneTree

# CarburettorNative (gdextension/src/carburettor_model.cpp) must match Carburettor (scripts/fuel/carburettor.gd) step for step, and the
# intake's plate and bypass flows must match between IntakeNative and EngineAir.
# Run: godot --headless --path . -s tests/unit/engine/carburettor_native_test.gd
const REL_TOL := 1.0e-9

var failures := 0


func _init() -> void:
	await process_frame
	if not ClassDB.class_exists("CarburettorNative"):
		print("SKIP: CarburettorNative is not loaded, nothing to compare")
		quit(2)
		return
	var needle := PackedFloat64Array([1.0, 0.92, 0.89, 0.87, 0.87, 0.86, 0.85, 0.85, 0.85, 0.85, 0.85])
	var gd := Carburettor.new()
	var nat := CarburettorNative.new()
	gd.configure(1.23e-3, 14.7, 745.0, 0.002, 1.2e-7, needle)
	nat.configure(1.23e-3, 14.7, 745.0, 0.002, 1.2e-7, needle)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var dt := 1.0 / 2400.0
	var s := 0.0
	for i in 20000:
		# a wandering throttle with snaps, flows from near zero to wide open, vacuum and supply that move
		if i % 1500 == 0:
			s = rng.randf()
		var plate := rng.randf() * 0.05 * (1.0 - cos(s * PI / 2.0)) if i % 7 != 0 else 0.0
		var bypass := rng.randf() * 0.0008
		var area := 2.4e-6 * rng.randf_range(0.5, 2.0)
		var supply := 101325.0 * rng.randf_range(0.8, 1.05)
		var manifold := supply * rng.randf_range(0.3, 1.0)
		var temp := rng.randf_range(260.0, 330.0)
		var a := gd.step(dt, s, plate, bypass, area, manifold, supply, temp)
		var b := nat.step(dt, s, plate, bypass, area, manifold, supply, temp)
		_check("lambda step %d" % i, a, b)
		_check("film step %d" % i, gd.film_kg, nat.get_film_kg())
		_check("pump step %d" % i, gd.pump_kg, nat.get_pump_kg())
		_check("main step %d" % i, gd.main_kg_s, nat.get_main_kg_s())
		_check("pilot step %d" % i, gd.pilot_kg_s, nat.get_pilot_kg_s())
		if failures > 10:
			break
	for x in [0.0, 0.05, 0.33, 0.5, 0.99, 1.0]:
		_check("needle %.2f" % x, gd.needle_lambda(x), nat.needle_lambda(x))

	# the intake exposes the air the throttle and the bypass passed
	var spec := EngineSpec.new()
	var air := EngineAir.new()
	var intake := IntakeNative.new()
	intake.setup({}, {})
	air.bypass_area = 2.4e-6
	intake.bypass_area = 2.4e-6
	for i in 4000:
		var th := 0.5 + 0.5 * sin(i * 0.01)
		air.manifold_update(dt, th, 0.01, spec, 5000.0, true, 20.0)
		intake.manifold_update(dt, th, 0.01, 5000.0, true, 20.0)
	_check("plate inflow", air.plate_inflow, intake.plate_inflow, 1.0e-6)
	_check("bypass inflow", air.bypass_inflow, intake.bypass_inflow, 1.0e-6)
	_check("supply pressure", air.supply_pa, intake.supply_pa, 1.0e-6)
	print("carburettor_native_test: %s" % ("PASSED" if failures == 0 else "FAILED (%d problems)" % failures))
	quit(0 if failures == 0 else 1)


func _check(label: String, a: float, b: float, tol := REL_TOL) -> void:
	if absf(a - b) > tol * maxf(1.0e-12, maxf(absf(a), absf(b))):
		failures += 1
		print("FAIL %s: gdscript %s native %s" % [label, str(a), str(b)])
