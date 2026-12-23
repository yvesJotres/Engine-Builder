extends SceneTree

# Oil heat balance (OilThermal): C dT/dt = P - G (T - Ta).
#  1. Exact step: the closed form agrees with a fine explicit integration of the same ODE.
#  2. Steady state: with constant power the oil settles at Ta + P/G; with no power it cools to the air.
#  3. Energy: heat stored plus heat lost to the air equals the heat put in.
#  4. In the simulator: a spec that supplies capacity and conductance warms the oil from a cold start under load, and a spec that does not keeps the older warm-up.
# Run: godot --headless --path . -s res://tests/unit/sim/oil_thermal_test.gd

const OilThermal := preload("res://scripts/sim/oil_thermal.gd")
var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	var c := 9000.0 # J/K
	var g := 70.0 # W/K
	var ta := 25.0
	var p := 4200.0
	var closed := OilThermal.step(25.0, p, c, g, ta, 30.0)
	var t := 25.0
	var lost := 0.0
	for i in 300000:
		var q := g * (t - ta)
		lost += q * 1.0e-4
		t += (p - q) * 1.0e-4 / c
	check(absf(closed - t) < 0.01, "closed form %.4f against explicit integration %.4f" % [closed, t])
	var energy_in := p * 30.0
	check(absf(energy_in - (t - 25.0) * c - lost) < 0.001 * energy_in, "energy in equals stored plus lost to the air")
	var settled := 25.0
	for i in 5000: # many time constants (C/G is 129 s)
		settled = OilThermal.step(settled, p, c, g, ta, 1.0)
	check(absf(settled - (ta + p / g)) < 1.0e-6, "settles at ambient plus P/G: %.3f against %.3f" % [settled, ta + p / g])
	var cooled := 90.0
	for i in 5000:
		cooled = OilThermal.step(cooled, 0.0, c, g, ta, 1.0)
	check(absf(cooled - ta) < 1.0e-6, "with no power the oil cools to the air")
	check(is_equal_approx(OilThermal.step(50.0, 1000.0, c, 0.0, ta, 10.0), 50.0 + 1000.0 * 10.0 / c), "no cooler: all the heat stays")
	var spec := EngineSpec.new()
	check(not spec.oil_thermal_enabled(), "a spec without capacity and conductance keeps the older warm-up")
	spec.oil_heat_capacity_j_k = c
	spec.oil_cooler_conductance_w_k = g
	check(spec.oil_thermal_enabled(), "a spec with both is on")
	# A cold engine must still start and idle: the ZX-25R SE stalled before the cold fast idle.
	var cold_spec := EngineSpec.new()
	for key in Presets.PRESETS["kawasaki_zx25r_se"]:
		cold_spec.set(key, Presets.PRESETS["kawasaki_zx25r_se"][key])
	var cold := EngineSim.new()
	cold.audio_enabled = false
	cold.set_oil_temperature(27.0, cold_spec)
	for frame in 600:
		cold.step(1.0 / 60.0, cold_spec, 0.0, true, frame < 120, false, false, 1.0)
	check(cold.running and cold.oil_c > 27.0 and cold.oil_c < 60.0, "a cold engine idles and its oil warms")
	print("PASS oil_thermal_test" if _fails == 0 else "FAIL oil_thermal_test %d" % _fails)
	quit(1 if _fails > 0 else 0)
