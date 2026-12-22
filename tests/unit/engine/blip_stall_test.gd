extends SceneTree

# A blip on a closed throttle must not stall the ZX-25Rs. The SE's crank is so light that it loses about 12,000 rpm a second,
# so the fuel has to come back early and the idle loop must not shut the air valve while the speed is still falling.
# Run: godot --headless --path . -s res://tests/unit/engine/blip_stall_test.gd (exit code 1 on failure)
const DT := 1.0 / 60.0


func _init() -> void:
	await process_frame
	var fails := 0
	for id in ["kawasaki_zx25r", "kawasaki_zx25r_se"]:
		for hz in [1200.0, 2400.0]: # the player's two lowest accuracy settings
			var spec := DynoRunner.spec_for(id)
			var sim := EngineSim.new()
			sim.audio_enabled = false
			sim.physics_dt = 1.0 / hz
			sim.fuel.set_kind(spec.fuel)
			sim.set_audio_layout(ExhaustLayout.build(spec), spec.cylinders)
			var low := INF
			for i in 60 * 30:
				var s := i * DT
				var blip := s > 8.0 and fmod(s, 2.2) < 0.35
				sim.step(DT, spec, 0.6 if blip else 0.0, true, i < 60, false, false, 1.0)
				if s > 8.0:
					low = minf(low, sim.rpm)
			var ok := sim.running and low > spec.idle_target_rpm * 0.4
			print("%s %s at %.0f Hz: lowest %.0f rpm over ten blips" % ["ok  " if ok else "FAIL", id, hz, low])
			fails += 0 if ok else 1
	print("RESULT: %s" % ("PASS" if fails == 0 else "FAIL"))
	quit(1 if fails > 0 else 0)
