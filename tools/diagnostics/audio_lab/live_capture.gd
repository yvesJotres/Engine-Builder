extends SceneTree

# Run with --headless --max-fps 60 -s tools/diagnostics/audio_lab/live_capture.gd -- path.wav [preset] [stabs]
# Capture Godot's running 3D player on its own bus, including any playback underruns.
func _init() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var preset := args[1] if args.size() > 1 else "kawasaki_zx25r_se"
	# Optional matched stock profile. Press the starter at t=0 and use
	# the same wrist inputs as the lab, 14 - 5.56 s after that press.
	var stabs: Array[PackedFloat64Array] = []
	if args.size() > 2:
		for window in args[2].split(",", false):
			var parts := window.split_floats(":")
			if parts.size() != 5 or parts[1] <= parts[0]:
				push_error("Expected start:end:opening:rise:fall")
				quit(1)
				return
			stabs.append(parts)
	var duration := 17.0 if not stabs.is_empty() else 7.0
	var main := load("res://scenes/main.tscn").instantiate() as Node
	root.add_child(main)
	await process_frame
	await process_frame
	var index: int = main._panel._preset_ids.find(preset)
	if index < 0 or args.is_empty():
		push_error("Expected output path and a valid preset")
		quit(1)
		return
	PanelPresets.select_preset(main._panel, index, false)
	await create_timer(0.6).timeout
	var bus := AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, "LiveProbe")
	var capture := AudioEffectCapture.new()
	capture.buffer_length = duration + 2.0
	AudioServer.add_bus_effect(bus, capture)
	AudioServer.set_bus_mute(bus, true)
	var sound: EngineSound = main._sound
	sound.bus = "LiveProbe"
	main._on_sound_toggled(true)
	main._ignition = true
	Engine.max_fps = 60
	var start := Time.get_ticks_usec()
	var peak := 0.0
	var frames := 0
	var starved := 0
	var skips := 0
	var initial_skips := -1
	var max_room := 0
	var peak_queue := 0
	var idle := 0.0
	while true:
		var t := (Time.get_ticks_usec() - start) * 0.000001
		if t >= duration:
			break
		main._touch_starter = t < 0.65
		main._touch_throttle = 1.0 if (t >= 2.0 and t < 3.3) or (t >= 4.5 and t < 5.5) else 0.0
		if not stabs.is_empty():
			var elapsed := t - 8.44
			main._touch_throttle = 0.0
			for w in stabs:
				if elapsed >= w[0] and elapsed < w[1]:
					main._touch_throttle = w[2] * smoothstep(w[0], w[0] + w[3], elapsed) * (1.0 - smoothstep(w[1] - w[4], w[1], elapsed))
		await process_frame
		if t < 1.9:
			idle = main._sim.rpm
		peak = maxf(peak, main._sim.rpm)
		peak_queue = maxi(peak_queue, sound.exh.pending())
		if sound.playing:
			var pb := sound.get_stream_playback() as AudioStreamGeneratorPlayback
			if pb != null:
				if initial_skips < 0:
					initial_skips = pb.get_skips()
				skips = maxi(skips, pb.get_skips() - initial_skips)
				max_room = maxi(max_room, pb.get_frames_available())
		if sound.starved:
			starved += 1
		frames += 1
	var rate := int(AudioServer.get_mix_rate())
	var data := capture.get_buffer(capture.get_frames_available())
	# Stop the stream before detaching the capture effect and shutting down WASAPI.
	main._on_sound_toggled(false)
	await process_frame
	sound.bus = "Master"
	AudioServer.remove_bus(bus)
	var writer := WavWriter.new()
	var error := writer.open(args[0], rate, 2, 16)
	if not error.is_empty():
		push_error(error)
		quit(1)
		return
	writer.store_samples(data)
	writer.finish()
	var rms := 0.0
	for v in data:
		rms += v.x * v.x
	rms = sqrt(rms / maxi(1, data.size()))
	print("LIVE driver ", AudioServer.get_driver_name(), " initial skips ", initial_skips, " max room ", max_room, " dropped ", sound.dropped_frames)
	print("LIVE pressure peak_pa=%.6f guard_samples=%d" % [sound.pressure_peak_pa, sound.output_guard_samples])
	print("LIVE %s physics %.0f Hz idle %.0f peak %.0f fps %.1f skips %d starved frames %d max pending %d capture %d at %d Hz rms %.5f" % [preset, 1.0 / main._sim.physics_dt, idle, peak, frames / duration, skips, starved, peak_queue, data.size(), rate, rms])
	var stream_ok := initial_skips == 0 and skips == 0 and starved == 0 and sound.dropped_frames == 0 and sound.output_guard_samples == 0
	var captured_run := idle > 500.0 and peak > idle + 3000.0 and rms > 0.0001 and data.size() > rate * (duration - 0.5)
	quit(0 if stream_ok and captured_run else 1)
