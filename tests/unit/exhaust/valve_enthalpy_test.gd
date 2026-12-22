extends SceneTree

# The gas a four-stroke cylinder hands to the pipe must arrive at its own temperature. The cylinder counts enthalpy
# from 300 K and the pipe from 0 K; without the conversion 300 K gas arrived at 69 K.
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL ", label)
		failures += 1


# An engine held at 9,000 rpm, throttle shut, no spark: x the mean port temperature, y that of the gas leaving the cylinder.
func motored_k(preset: String, feedback: bool) -> Vector2:
	var spec := DynoRunner.spec_for(preset)
	var sim := EngineSim.new()
	sim.exhaust_solver = feedback
	sim.set_audio_layout(ExhaustLayout.build(spec), spec.cylinders)
	var port := 0.0
	var mass := 0.0
	var heat := 0.0
	for i in 4800:
		sim.omega = 9000.0 * TAU / 60.0
		sim.rpm = 9000.0
		sim.running = true
		sim.step(1.0 / 4800.0, spec, 0.0, false, false, true, false, 1.0)
		if i >= 2400:
			var cyl: Cylinder = sim.cylinders[0]
			port += sim.exhaust.port_temperature(0) / 2400.0
			if cyl.exhaust_mdot > 0.0:
				mass += cyl.exhaust_mdot
				heat += cyl.pipe_power()
	return Vector2(port, heat / maxf(mass * ExhaustGas.GAMMA * ExhaustGas.R / (ExhaustGas.GAMMA - 1.0), 1.0e-9))


func _init() -> void:
	var pipe_cp := ExhaustGas.GAMMA * ExhaustGas.R / (ExhaustGas.GAMMA - 1.0)
	var cyl := Cylinder.new()
	for t: float in [300.0, 1100.0]:
		cyl.exhaust_mdot = 0.02
		cyl.exhaust_power = 0.02 * GasProperties.h(1.0, t)
		var arrives := cyl.pipe_power() / (0.02 * pipe_cp)
		# exact at ambient; hot gas within the pipe's constant specific heat
		check(absf(arrives - t) < (0.5 if t == 300.0 else 0.1 * t), "gas at %.0f K arrives at %.0f K" % [t, arrives])
	# air is only drawn in at 300 K, compressed and let out again, so the pipe cannot settle far below that, nor above the gas it is fed
	for preset: String in ["kawasaki_zx25r_se", "kawasaki_zx25r", "honda_cbr150r"]:
		for feedback: bool in [false, true]:
			var k := motored_k(preset, feedback)
			print("%s feedback=%s motored port %.0f K, fed at %.0f K" % [preset, feedback, k.x, k.y])
			check(k.x > 270.0 and k.x < k.y, "%s motored port gas is %.0f K, fed at %.0f K" % [preset, k.x, k.y])
	print("RESULT: ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures > 0 else 0)
