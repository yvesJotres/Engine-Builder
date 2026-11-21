extends SceneTree

# Turbine pressure ratio from the energy balance. Hand value (air 0.1 kg/s, boost 2.5, compressor efficiency 0.75, turbine efficiency 0.7,
# exhaust at 1,100 K):
#   rise = 300 x (2.5^(0.4/1.4) - 1) / 0.75 = 119.7 K;  P_comp = 0.1 x 1005 x 119.7 = 12,030 W
#   m_exh = 0.1 x (1 + 1/14.7) = 0.10680 kg/s;  cp_burnt(1100 K) = 1217 J/(kg K), gamma_e = 1217 / (1217 - 287.05) = 1.3086
#   x = 12030 / (0.10680 x 0.7 x 1217 x 1100) = 0.1202;  PR = (1 - x)^(-gamma_e/(gamma_e-1)) = 0.8798^(-4.240) = 1.721
# Run: godot --headless --path . -s res://tests/unit/sim/turbine_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	var rise := 300.0 * (pow(2.5, 0.4 / 1.4) - 1.0) / 0.75
	var p_comp := 0.1 * 1005.0 * rise
	check(absf(p_comp - 12030.0) < 30.0, "compressor power %.0f W, hand value 12,030" % p_comp)
	var pr := Turbine.pressure_ratio(p_comp, 0.1 * (1.0 + 1.0 / 14.7), 1100.0, 0.7)
	check(absf(pr - 1.721) < 0.01, "turbine pressure ratio %.4f, hand value 1.721" % pr)
	check(Turbine.pressure_ratio(0.0, 0.1, 1100.0, 0.7) == 1.0, "no compressor power: ratio exactly 1")
	check(Turbine.pressure_ratio(p_comp, 0.1, 1100.0, 0.7) > Turbine.pressure_ratio(p_comp, 0.1, 1300.0, 0.7), "hotter gas needs a lower ratio for the same power")
	check(Turbine.pressure_ratio(p_comp, 0.1, 1100.0, 0.5) > pr, "a less efficient turbine needs a higher ratio")
	check(Turbine.pressure_ratio(1.0e9, 0.1, 1100.0, 0.7) < 1.0e5, "an impossible demand is capped, not infinite")
	print("turbine_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(1 if _fails > 0 else 0)
