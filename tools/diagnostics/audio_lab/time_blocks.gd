extends SceneTree

# Cost of one frame of engine sound, stage by stage, for a preset held at an imposed rpm. The game asks EngineSound for about
# 735 samples per 60 Hz frame on the main thread, inside AUDIO_BUDGET_USEC; this prints what that costs here, split into the
# layer bank, the exhaust pulse excitation, the convolution (full and the 2048-tap phone length) and the whole render().
# Desktop numbers are not phone numbers: engine_sound.gd records the same preset at 16 fps on the phone with sound on and 62 fps off.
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
	print("%s: %d-tap exhaust body (the phone keeps %d), native convolver %s" % [preset_id, EngineSound._load_ir(spec, layout).size(), EngineSound.MOBILE_TAPS,
		"present" if ClassDB.class_exists("AudioConvolver") else "MISSING: GDScript fallback"])
	print("%6s %9s %9s %9s %9s %9s %9s %9s" % ["rpm", "layers ms", "excite ms", "conv ms", "conv2048", "render ms", "budget ms", "x budget"])
	for rpm in rpms:
		var sim := EngineSim.new()
		sim.physics_dt = 1.0 / 2400.0
		sim.fuel.set_kind(spec.fuel)
		sim.set_audio_layout(layout, spec.cylinders) # as the game does: each cylinder's flow is delayed by its own pipe
		var sound := EngineSound.new()
		sound.setup(spec, layout)
		var warm := 0
		while (not sim.running or sim.rpm < spec.idle_target_rpm * 1.5) and warm < int(40.0 / sim.physics_dt):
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
		var t_layers := 0.0
		var t_excite := 0.0
		var t_conv := 0.0
		var t_conv_mobile := 0.0
		var t_render := 0.0
		var mobile_ir: PackedFloat32Array = sound._ir.slice(0, EngineSound.MOBILE_TAPS)
		for frame in frames_total:
			for i in 40: # 1/60 s at 1/2400
				sim.omega = rpm * TAU / 60.0
				sim.rpm = rpm
				sim.step(sim.physics_dt, spec, 1.0, true, false, true, false, 1.0)
			sound.rpm = sim.rpm
			sound.drive.update_from(sim, spec, 1.0)
			sound.set_conditions(sim.o2_lambda(), sim.exhaust_temp_c(), sim.backpressure_pa())
			sound.push_flow(sim.take_blowdown())
			sound.push_intake_flow(sim.take_intake_flow())
			var block := PackedFloat32Array()
			block.resize(735)
			for i in 735:
				block[i] = sin(float(i) * 0.3) * 0.3
			var a := Time.get_ticks_usec()
			sound._layers.render(735, sound.drive)
			var b := Time.get_ticks_usec()
			for i in 735:
				sound.exh.excite()
			var c := Time.get_ticks_usec()
			sound._convolve(block)
			var d := Time.get_ticks_usec()
			var saved := sound._ir
			sound._ir = mobile_ir
			if sound._conv != null:
				sound._conv.set_ir(mobile_ir)
			sound._convolve(block)
			var e := Time.get_ticks_usec()
			sound._ir = saved
			if sound._conv != null:
				sound._conv.set_ir(saved)
			sound.render(735)
			var f := Time.get_ticks_usec()
			if frame >= 5: # let the filters and the convolver history settle
				t_layers += b - a
				t_excite += c - b
				t_conv += d - c
				t_conv_mobile += e - d
				t_render += f - e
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
		var n := float(frames_total - 5)
		print("%6.0f %9.2f %9.2f %9.2f %9.2f %9.2f %9.2f %9.2f" % [rpm, t_layers / n / 1000.0, t_excite / n / 1000.0, t_conv / n / 1000.0, t_conv_mobile / n / 1000.0,
			t_render / n / 1000.0, EngineSound.AUDIO_BUDGET_USEC / 1000.0, t_render / n / EngineSound.AUDIO_BUDGET_USEC])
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
