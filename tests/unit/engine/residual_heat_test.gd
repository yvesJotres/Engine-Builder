extends SceneTree

# Burnt gas keeps its own heat, once. Two cases, on both solver paths:
#  - closing the intake and adding fuel must not change the gas temperature (the residual mixed in during the stroke already);
#  - gas that overlap pushed into the port comes back at its own temperature, not at the manifold's.
# Run: godot --headless --path . -s res://tests/unit/engine/residual_heat_test.gd
var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL " + msg)


func _step(back_kg: float) -> float:
	var c := Cylinder.new()
	c.setup(62.0, 41.3, 11.5)
	c.start_at(450.0)
	c.pressure = 0.5 * Cylinder.P0
	c.mass *= 0.5
	c._u *= 0.5
	c.set("_back_kg", back_kg)
	c.set("_back_temp", 800.0)
	c.advance(1.0, 1.0 / 6000.0, Cylinder.P0, Cylinder.T0, 700.0, false, FuelTank.new(), 1.0, false)
	check(back_kg == 0.0 or float(c.get("_back_kg")) < back_kg, "returned gas leaves the port store")
	return c.enthalpy_in_j


func _close_jump() -> float:
	var c := Cylinder.new()
	c.setup(62.0, 41.3, 11.5)
	c.start_at(Cylinder.INTAKE_CLOSE - 1.0)
	c._residual_kg = 0.3 * c.mass
	c._residual_temp = 900.0
	var before := c.temp
	c.advance(2.0, 1.0 / 6000.0, Cylinder.P0, Cylinder.T0, 700.0, true, FuelTank.new(), 1.0, true)
	return c.temp - before


func _init() -> void:
	await process_frame
	for native in ([false, true] if Cylinder.native_available else [false]):
		Cylinder.use_native = native
		var hot := _step(1.0e-3)
		var cold := _step(0.0)
		check(hot > cold, "gas returning at 800 K brings more heat than manifold air (%.4f vs %.4f J, native %s)" % [hot, cold, native])
		var jump := _close_jump()
		check(absf(jump) < 15.0, "intake closing adds no heat (%.1f K, native %s)" % [jump, native])
	print("residual_heat_test: ", "PASS" if fails == 0 else "FAIL")
	quit(0 if fails == 0 else 1)
