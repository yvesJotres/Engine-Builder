extends SceneTree

# docs/engine_physics/09: four-stroke friction is the Patton-Nitschke-Heywood model as revised by Sandoval and Heywood, from the engine's own size.
var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL " + msg)


func _init() -> void:
	var spec := EngineSpec.new()
	spec.bore_mm = 62.0
	spec.stroke_mm = 41.4
	spec.displacement_cc = 249.7
	spec.cylinders = 2
	spec.idle_target_rpm = 1400.0
	var idle := EngineFriction.fmep_pa(spec, 1400.0, 40000.0) / 1e5
	var high := EngineFriction.fmep_pa(spec, 13000.0, 100000.0) / 1e5
	check(high > idle, "friction rises with speed (%.2f to %.2f bar)" % [idle, high])
	check(EngineFriction.fmep_pa(spec, 5000.0, 100000.0) > EngineFriction.fmep_pa(spec, 5000.0, 40000.0), "a fuller charge presses the rings harder")
	# The published auxiliary term alone (eq. 11: oil pump, water pump, idle alternator) is 0.132 bar at 1,400 rpm.
	check(idle > 0.132 and idle < 2.0, "idle friction holds at least its pumps (%.2f bar)" % idle)
	check(is_finite(EngineFriction.fmep_pa(spec, 0.0, 101325.0)), "a stopped crank gives a finite friction")
	# Charging: the torque at idle times the crank speed is the electrical load over the alternator's efficiency.
	spec.electrical_load_w = 125.0
	var power := EngineFriction.alternator_torque_nm(spec, 1400.0) * 1400.0 * TAU / 60.0
	check(absf(power - 125.0 / EngineFriction.ALTERNATOR_EFFICIENCY) < 0.01, "the crank makes the electricity it uses (%.1f W)" % power)
	check(EngineFriction.alternator_torque_nm(spec, 0.0) == 0.0, "a stopped alternator takes nothing")
	print("FMEP idle %.2f bar, 13,000 rpm %.2f bar" % [idle, high])
	print("RESULT: ", "PASS" if fails == 0 else "FAIL")
	quit(0 if fails == 0 else 1)
