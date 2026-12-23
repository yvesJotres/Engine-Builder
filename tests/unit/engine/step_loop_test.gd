extends SceneTree
# The C++ sub-step loop (StepLoop) must give the script loop's numbers bit for bit, sound flows included.


func _init() -> void:
	await process_frame
	if not ClassDB.class_exists("StepLoop"):
		print("FAIL: the native library has no StepLoop; rebuild it")
		quit(1)
		return
	var failed := 0
	for bike in ["yamaha_yzf_r1m", "kawasaki_zx25r_se", "kawasaki_h2r", "bugatti_centodieci"]:
		for hz in [1200, 2400]:
			var script := _run(bike, hz, false)
			var native := _run(bike, hz, true)
			if script != native:
				failed += 1
				print("FAIL: %s at %d Hz differs" % [bike, hz])
	EngineSim.use_native_loop = true
	print("step_loop_test: %s" % ("PASS" if failed == 0 else "%d FAILED" % failed))
	quit(mini(failed, 1))


func _run(bike: String, hz: int, native: bool) -> PackedByteArray:
	EngineSim.use_native_loop = native
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[bike]:
		spec.set(key, Presets.PRESETS[bike][key])
	var sim := EngineSim.new()
	sim.physics_dt = 1.0 / hz
	sim.fuel.set_kind(spec.fuel)
	sim.set_audio_layout(ExhaustLayout.build(spec), spec.cylinders)
	var trace := PackedByteArray()
	for i in 200:
		# start, full throttle, closed-throttle overrun
		var throttle := 0.0 if i < 60 or i >= 160 else 1.0
		sim.speed = 60.0 # moving, so ram air reaches the intake
		sim.step(1.0 / 60.0, spec, throttle, true, i < 50, false, false, 1.0)
		var row: Array = [sim.rpm, sim.torque, sim.fuel.mass_kg, sim.unlit_j_total, sim.backfire_count, sim.intake.pressure]
		for c in sim.cylinders:
			row.append_array([c.phi, c.mass, c.temp, c.pressure, c.exhaust_mdot, c.port_gas_temp])
		trace.append_array(var_to_bytes(row))
		trace.append_array(var_to_bytes(sim.take_intake_flow()))
		trace.append_array(var_to_bytes(sim.exhaust.take_flow()))
	return trace
