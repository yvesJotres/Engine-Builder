extends SceneTree

# At a settled hot idle every charge must light. Cold-gas density in the port and an engine with no pumps or alternator to turn
# used to leave half the charge burnt gas, so these three missed a third to a half of their burns.
# Run: godot --headless --path . -s res://tests/unit/engine/idle_misfire_test.gd
func _init() -> void:
	await process_frame
	var ok := true
	for id in ["yamaha_yzf_r1m", "honda_cbr250rr", "honda_cbr250rr_sp_qs"]:
		var spec := DynoRunner.spec_for(id)
		var sim := EngineSim.new()
		sim.fuel.set_kind(spec.fuel)
		sim.audio_enabled = false
		sim.set_audio_layout(ExhaustLayout.build(spec), spec.cylinders)
		for i in 600:
			sim.step(1.0 / 60.0, spec, 0.0, true, i < 60, false, false, 1.0)
		var c: Cylinder = sim.cylinders[0]
		var last := c.phi
		var cycles := 0
		var missed := 0
		for i in 1200 * 5:
			sim.step(1.0 / 1200.0, spec, 0.0, true, false, false, false, 1.0)
			if fposmod(c.phi - c.exhaust_open, 720.0) < fposmod(last - c.exhaust_open, 720.0):
				cycles += 1
				missed += 1 if c.burn_energy <= 0.0 else 0
			last = c.phi
		print("%s: %.0f rpm, %d of %d missed, burnt gas %.2f" % [id, sim.rpm, missed, cycles, c.last_residual_fraction])
		ok = ok and cycles > 40 and missed <= cycles / 20
	print("RESULT: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
