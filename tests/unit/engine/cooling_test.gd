extends SceneTree

# Radiator, thermostat, fan and oil circuit (cooling.gd) on the R1M preset.
# Run: godot --headless --path . -s res://tests/unit/engine/cooling_test.gd

const Cooling := preload("res://scripts/sim/cooling.gd")
var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func run(sim: EngineSim, spec: EngineSpec, seconds: int, label: String, throttle := 0.0, ride_ms := -1.0, held_rpm := 0.0) -> void:
	for i in seconds * 60:
		if ride_ms >= 0.0:
			sim.speed = ride_ms # held road speed
		if held_rpm > 0.0:
			sim.omega = held_rpm * TAU / 60.0 # held crank speed, as a road load would hold it
		sim.step(1.0 / 60.0, spec, throttle, true, not sim.running and i < 180, false, false, 1.0)
	print("%-22s coolant %.1f C  oil %.1f C  wall %.0f K  fan %s  running %s" % [label, sim.coolant_c, sim.oil_c, sim._thermal.wall_k, sim.radiator_fan_on, sim.running])


func _init() -> void:
	var core := [256.0, 218.0, 22.0]
	var slow := Cooling.core_conductance(core, 3.0, 7000.0)
	var fast := Cooling.core_conductance(core, 15.0, 7000.0)
	check(slow > 0.0 and fast > slow, "more air, more heat: %.0f then %.0f W/K" % [slow, fast])
	check(fast < 1.18 * 15.0 * 0.256 * 0.218 * 1006.0, "never more than the air can carry")
	check(Cooling.core_conductance(core, 10.0, 0.0) == 0.0, "no water, no heat")
	var moved := Cooling.exchange_j(120.0, 6600.0, 80.0, 8400.0, 150.0, 1.0e6)
	check(absf((120.0 - moved / 6600.0) - (80.0 + moved / 8400.0)) < 1.0e-6, "oil and coolant meet at one temperature")

	var spec := DynoRunner.spec_for("yamaha_yzf_r1m")
	check(spec.radiator_sized() and spec.thermal_balance_enabled() and spec.oil_thermal_enabled(), "the R1M preset has its cooling system")
	check(spec.problem() == "" if spec.has_method("problem") else true, "the preset is valid")
	var ambient := spec.ambient_temp_k - 273.15
	var sim := EngineSim.new()
	sim.audio_enabled = false
	sim.set_oil_temperature(ambient, spec)
	run(sim, spec, 1, "cold start")
	check(sim.running and sim.coolant_c < ambient + 5.0 and sim.cylinders[0].wall_temp_k < 340.0, "a cold bike is cold all through")
	run(sim, spec, 60, "cold idle 1 min")
	check(sim.running and sim.coolant_c > ambient + 2.0 and not sim.radiator_fan_on, "it warms at idle, fan off")
	for minute in 19:
		run(sim, spec, 60, "idle %d min" % (minute + 2)) if minute % 6 == 5 else run_quiet(sim, spec, 60)
	check(sim.coolant_c > 75.0 and sim.coolant_c < 110.0, "a long idle levels off: %.1f C" % sim.coolant_c)
	run(sim, spec, 180, "ride 100 km/h", 0.15, 27.8, 5500.0)
	check(sim.coolant_c > 70.0 and sim.coolant_c < 105.0 and sim.oil_c < 130.0, "riding air holds it: %.1f C" % sim.coolant_c)
	var before := sim.coolant_c
	for i in 120:
		sim.step(1.0 / 60.0, spec, 0.0, false, false, false, false, 1.0)
	print("%-22s coolant %.1f C  oil %.1f C" % ["2 s after shutdown", sim.coolant_c, sim.oil_c])
	check(sim.coolant_c > before - 5.0, "hot shutdown soaks, it does not drop")

	sim = EngineSim.new()
	sim.audio_enabled = false
	sim.set_oil_temperature(spec.oil_temp_c, spec)
	run(sim, spec, 180, "WOT 3 min, 200 km/h", 1.0, 55.6, 11000.0)
	check(sim.coolant_c < 130.0 and sim.oil_c < 160.0, "flat out stays believable: coolant %.1f oil %.1f" % [sim.coolant_c, sim.oil_c])
	run(sim, spec, 120, "stopped at 6000 rpm", 0.1, 0.0, 6000.0)
	check(sim.radiator_fan_on, "with no ride air the fan comes on")
	print("PASS cooling_test" if _fails == 0 else "FAIL cooling_test %d" % _fails)
	quit(1 if _fails > 0 else 0)


func run_quiet(sim: EngineSim, spec: EngineSpec, seconds: int) -> void:
	for i in seconds * 60:
		sim.step(1.0 / 60.0, spec, 0.0, true, false, false, false, 1.0)
