extends SceneTree

# A cycle that does not burn leaves air and fuel in the cylinder, not burnt gas: the next charge can still light.
# Both paths, every step of 12 cycles with the spark missing on some: the same state in must give the same state out.
# Run: godot --headless --path . -s res://tests/unit/engine/misfire_test.gd
const SKIP := ["_kept_air", "_kept_fuel"] # scratch values of the script path
var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL " + msg)


func _cylinder() -> Cylinder:
	var c := Cylinder.new()
	c.setup(58.0, 58.7, 11.3)
	return c


func _step(c: Cylinder, native: bool, pm: float, spark: bool, cut: bool, tank: FuelTank) -> void:
	Cylinder.use_native = native
	c.advance(3.0, 3.0 / 9000.0, pm, 310.0, 340.0, true, tank, 1.0, spark, cut, Cylinder.P0, 900.0)


func _init() -> void:
	await process_frame
	var a := _cylinder()
	var tank := FuelTank.new()
	var burnt_gas := {} # share of burnt gas in the charge after a lit cycle and after a missed one
	for n in 240 * 12:
		var cycle := n / 240
		_step(a, false, 60000.0, cycle != 8, false, tank)
		if n % 240 == 239:
			burnt_gas[cycle] = a.last_residual_fraction
	check(burnt_gas[9] < burnt_gas[8] * 0.5, "after a missed burn the leftover is air and fuel: burnt share %.3f, after a lit cycle %.3f" % [burnt_gas[9], burnt_gas[8]])

	# A charge with too much burnt gas does not light, and the fuel-cut cycle after it still gets finite numbers.
	for native in [false, true]:
		if native and Cylinder._native_state_size < Cylinder.STATE_SIZE:
			continue
		var c := _cylinder()
		c.start_at(Cylinder.INTAKE_CLOSE - 1.0)
		c._residual_kg = 0.6 * c.mass
		c._left_air = 0.0
		for n in 240 * 3:
			_step(c, native, 40000.0, true, n >= 240, tank)
			if n == 20: # before the exhaust valve lets the charge out
				check(c.burn_energy == 0.0 and c.fuel_unburnt_kg > 0.0, "60 %% burnt gas does not light, native %s" % native)
		check(is_finite(c.temp) and is_finite(c.mass) and is_finite(c._burn_scale), "finite after a misfire and a fuel cut, native %s" % native)

	if Cylinder.native_available and Cylinder._native_state_size >= Cylinder.STATE_SIZE:
		a = _cylinder()
		var b := _cylinder()
		var tank_b := FuelTank.new()
		var names := []
		for p in a.get_property_list():
			if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.type in [TYPE_FLOAT, TYPE_INT, TYPE_BOOL] and not p.name in SKIP and not String(p.name).begins_with("_native") and not String(p.name).begins_with("_cfg"):
				names.append(p.name)
		var bad := {}
		for n in 240 * 12:
			for key in names:
				b.set(key, a.get(key))
			tank_b.mass_kg = tank.mass_kg
			var pm := 25000.0 if (n / 960) % 2 == 0 else 95000.0
			var spark := (n / 240) % 5 != 3
			_step(a, false, pm, spark, (n / 240) % 7 == 6, tank)
			_step(b, true, pm, spark, (n / 240) % 7 == 6, tank_b)
			for key in names:
				var x := float(a.get(key))
				var y := float(b.get(key))
				if absf(x - y) > 1.0e-9 * maxf(absf(x), absf(y)) + 1.0e-18:
					bad[key] = "%s script %s native %s at step %d" % [key, x, y, n]
		check(bad.is_empty(), "script and native agree: %s" % str(bad.values().slice(0, 5)))
	else:
		print("SKIP native: the library is older than the script")
	Cylinder.use_native = true
	print("misfire_test: %s" % ("PASS" if fails == 0 else "FAILED (%d)" % fails))
	quit(0 if fails == 0 else 1)
