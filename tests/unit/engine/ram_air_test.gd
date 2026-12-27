extends SceneTree

# Riding speed raises the airbox pressure and temperature on bikes with a ram duct, and only there.


class Probe extends EngineSim:
	var fixed := 0.0

	func _ride_speed() -> float:
		return fixed


var _fails := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL ", what)


func _supply(id: String, v: float, inlet := "stock") -> Array:
	var spec := DynoRunner.spec_for(id)
	spec.intake_display = inlet
	var sim := Probe.new()
	sim.audio_enabled = false
	sim.fixed = v
	for i in 30:
		sim.step(1.0 / 60.0, spec, 1.0, true, i < 30, false, false, 1.0)
	return [sim.intake.supply_pa, sim._intake_charge_k(), spec.ram_air_recovery]


func _run() -> void:
	for id in ["kawasaki_zx25r", "kawasaki_zx25r_se", "kawasaki_h2r", "yamaha_yzf_r6", "yamaha_yzf_r1m", "honda_cbr1000rrr_sp", "ducati_panigale_v4"]:
		_check(_supply(id, 0.0)[2] > 0.0, id + " has a ram duct")
	var still := _supply("kawasaki_zx25r", 0.0)
	var fast := _supply("kawasaki_zx25r", 60.0)
	var q := 0.5 * 1.2 * 60.0 * 60.0
	_check(absf(fast[0] - still[0] - still[2] * q) < 2.0, "pressure rise %.0f Pa" % (fast[0] - still[0]))
	_check(absf(fast[1] - still[1] - 3600.0 / 2010.0) < 0.01, "temperature rise %.2f K" % (fast[1] - still[1]))
	var open := _supply("yamaha_yzf_r1m", 60.0, "velocity_stack")
	_check(absf(open[0] - EngineAir.P0) < 1.0 and absf(open[1] - EngineAir.T0) < 0.01, "open stacks have no ram pressure or temperature rise")
	var plain := _supply("yamaha_mt07", 60.0)
	_check(absf(plain[0] - EngineAir.P0) < 1.0 and absf(plain[1] - EngineAir.T0) < 0.01, "no duct, no rise")
	for id in ["kawasaki_zx25r", "yamaha_yzf_r6", "yamaha_mt07"]:
		var bike := Drivetrain.new()
		bike.airbox = AABB(Vector3(-1.4, 2.9, -1.4), Vector3(2.8, 1.0, 1.2))
		bike._running_gear = BikeRunningGear.new()
		bike._head = Vector3(0.0, 5.8, 3.6)
		load("res://scripts/model/bike/ram_duct.gd").build(bike, id, StandardMaterial3D.new())
		var mouth := bike.get_node_or_null("RamMouth1") as MeshInstance3D
		_check((mouth != null) == (id != "yamaha_mt07"), id + " duct drawn only where referenced")
		_check(mouth == null or mouth.get_aabb().position.z > BikeForks.steer_point(bike, -0.15).z, id + " mouth ahead of the steering head")
		bike.free()
	print("RESULT: ", "PASS" if _fails == 0 else "FAIL %d" % _fails)
	quit(mini(_fails, 1))
