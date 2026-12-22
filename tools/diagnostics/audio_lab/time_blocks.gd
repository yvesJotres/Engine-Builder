extends SceneTree

# Cost per 60 Hz frame, including the one-way pipe solver and the live mixer.
# Run: godot --headless --path . -s res://tools/diagnostics/audio_lab/time_blocks.gd -- preset=kawasaki_zx25r rpms=1500,6000,12000,16000


func _init() -> void:
	await process_frame
	var preset_id := "kawasaki_zx25r"
	var rpms := [1500.0, 6000.0, 12000.0, 16000.0]
	for a in OS.get_cmdline_user_args():
		var parts := a.split("=", true, 1)
		if parts.size() == 2 and parts[0] == "preset":
			preset_id = parts[1]
		elif parts.size() == 2 and parts[0] == "rpms":
			rpms = []
			for r in parts[1].split(","):
				rpms.append(float(r))
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[preset_id]:
		spec.set(key, Presets.PRESETS[preset_id][key])
	var layout := _game_layout(spec, preset_id)
	print(preset_id, "   rpm    sim ms    mix ms    total ms   p95 ms   max ms")
	for rpm in rpms:
		var sim := EngineSim.new()
		sim.physics_dt = 1.0 / 2400.0
		sim.fuel.set_kind(spec.fuel)
		sim.set_audio_layout(layout, spec.cylinders) # as the game does: each cylinder's flow is delayed by its own pipe
		var sound := EngineSound.new()
		sound.setup(spec, layout)
		var warm := 0
		while (not sim.running or sim.rpm < spec.idle_target_rpm * 0.9) and warm < int(40.0 / sim.physics_dt):
			sim.step(sim.physics_dt, spec, 0.0, true, true, false, false, 1.0)
			warm += 1
		# run the engine at the imposed speed for a second so every flow buffer is the real thing, queue up 60 frames of flow, then time
		var frames_total := 60
		for i in int(1.0 / sim.physics_dt):
			sim.omega = rpm * TAU / 60.0
			sim.rpm = rpm
			sim.step(sim.physics_dt, spec, 1.0, true, false, true, false, 1.0)
		sim.take_blowdown()
		sim.take_intake_flow()
		var sim_us := 0
		var mix_us := 0
		var timings: Array[float] = []
		for frame in frames_total:
			var a := Time.get_ticks_usec()
			for i in 40: # 1/60 s at 1/2400
				sim.omega = rpm * TAU / 60.0
				sim.rpm = rpm
				sim.step(sim.physics_dt, spec, 1.0, true, false, true, false, 1.0)
			var b := Time.get_ticks_usec()
			sound.rpm = sim.rpm
			sound.drive.update_from(sim, spec, 1.0)
			sound.push_flow(sim.take_blowdown())
			sound.push_intake_flow(sim.take_intake_flow())
			sound.render(512)
			sound.render(223)
			var c := Time.get_ticks_usec()
			sim_us += b - a
			mix_us += c - b
			timings.append((c - a) / 1000.0)
		timings.sort()
		var ms := 0.001 / frames_total
		print("%6.0f %9.2f %9.2f %9.2f %9.2f %9.2f" % [rpm, sim_us * ms, mix_us * ms, (sim_us + mix_us) * ms, timings[56], timings[-1]])
		# every layer on its own, 20 blocks, so the cost of each is visible
		var names: Array = sound._layers._names
		var per_layer := []
		for li in sound._layers._layers.size():
			var used := 0.0
			for k in 20:
				var a2 := Time.get_ticks_usec()
				sound._layers._layers[li].render(735, sound.drive)
				used += Time.get_ticks_usec() - a2
			per_layer.append("%s %.2f" % [names[li], used / 20.0 / 1000.0])
		print("   per layer ms at this rpm: " + ", ".join(per_layer))
		sound.free()
	quit()


# The exhaust layout as main.gd builds it (from the drawn engine's ports and the bike's rear axle), so pipe lengths and the live
# path's per-cylinder delays are the game's. Same helper as render_sound.gd.
func _game_layout(spec: EngineSpec, preset_id: String) -> ExhaustLayout:
	var engine := EngineModel.new()
	root.add_child(engine)
	engine.build(spec, preset_id)
	var bounds := engine.chassis_envelope()
	var half_width := maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25)
	var bike := Drivetrain.new()
	root.add_child(bike)
	var crank := engine.crank_position()
	bike.build(Ground.Y, GearboxModel.countershaft_position(crank, spec), Vector3(0, engine.highest_y() + 0.4, 0), half_width, spec.abs_hardware(), bounds, spec, preset_id)
	var layout := ExhaustLayout.build(spec, engine.exhaust_ports(), crank, Ground.Y, bike.rear_axle, engine.exhaust_port_directions(), bike._rear_axle_span)
	engine.queue_free()
	bike.queue_free()
	return layout
