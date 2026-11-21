extends SceneTree

# What each sound layer contributes to the finished mix: its own rms before the bank gain, the bank gain, the product (its level in
# the layer mix), and the rms of the whole rendered output, at held rpm and the game's exhaust layout. The solo stems from
# audio_lab.py's gains= option set a gain to an absolute value and so are not mix levels; this is.
# Run: godot --headless --path . -s res://tools/diagnostics/audio_lab/layer_mix.gd -- preset=kawasaki_zx25r rpms=1600,6000,12000


func _db(x: float) -> String:
	return "%7.1f" % (20.0 * log(maxf(x, 1e-9)) / log(10.0))


func _init() -> void:
	await process_frame
	var preset_id := "kawasaki_zx25r"
	var rpms := [1600.0, 6000.0, 12000.0]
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
	for rpm in rpms:
		var sim := EngineSim.new()
		sim.physics_dt = 1.0 / 2400.0
		sim.fuel.set_kind(spec.fuel)
		sim.set_audio_layout(layout, spec.cylinders)
		var sound := EngineSound.new()
		sound.setup(spec, layout)
		var warm := 0
		while (not sim.running or sim.rpm < spec.idle_target_rpm * 1.5) and warm < int(40.0 / sim.physics_dt):
			sim.step(sim.physics_dt, spec, 0.0, true, true, false, false, 1.0)
			warm += 1
		var layer_acc := []
		var layer_peak := []
		for i in sound._layers._layers.size():
			layer_acc.append(0.0)
			layer_peak.append(0.0)
		var mix_acc := 0.0
		var layer_mix_acc := 0.0
		var count := 0
		var frames := 120
		for frame in frames:
			for i in 40:
				sim.omega = rpm * TAU / 60.0
				sim.rpm = rpm
				sim.step(sim.physics_dt, spec, 0.35 if rpm < 3000.0 else 1.0, true, false, true, false, 1.0)
			sound.rpm = sim.rpm
			sound.drive.update_from(sim, spec, 0.35 if rpm < 3000.0 else 1.0)
			sound.set_conditions(sim.o2_lambda(), sim.exhaust_temp_c(), sim.backpressure_pa())
			sound.push_flow(sim.take_blowdown())
			sound.push_intake_flow(sim.take_intake_flow())
			if frame < 40:
				sound.render(735) # settle
				continue
			# each layer on its own block, from the live context, for its raw level
			for li in sound._layers._layers.size():
				var block: PackedFloat32Array = sound._layers._layers[li].render(735, sound.drive)
				var s := 0.0
				for x in block:
					s += x * x
					layer_peak[li] = maxf(layer_peak[li], absf(x))
				layer_acc[li] += s
			var mixed: PackedFloat32Array = sound._layers.render(735, sound.drive)
			for x in mixed:
				layer_mix_acc += x * x
			var out: PackedVector2Array = sound.render(735)
			for v in out:
				mix_acc += v.x * v.x
			count += 735
		print("--- %s at %.0f rpm" % [preset_id, rpm])
		print("%-12s %10s %8s %12s" % ["layer", "raw dBFS", "gain", "in-mix dBFS"])
		for li in sound._layers._layers.size():
			var raw := sqrt(layer_acc[li] / count)
			print("%-12s %10s %8.3f %12s" % [sound._layers._names[li], _db(raw), sound._layers._gains[li], _db(raw * sound._layers._gains[li])])
		print("layers summed: %s dBFS; whole output: %s dBFS" % [_db(sqrt(layer_mix_acc / count)), _db(sqrt(mix_acc / count))])
		sound.free()
	quit()


# The exhaust layout as main.gd builds it, same helper as render_sound.gd.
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
