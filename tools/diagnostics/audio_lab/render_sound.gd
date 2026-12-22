extends SceneTree
# Renders an engine's sound to a WAV for analysis. Driven by audio_lab.py; can also be run directly:
#   godot --headless --path . -s res://tools/diagnostics/audio_lab/render_sound.gd -- preset=yamaha_yzf_r1m seconds=6 out=C:/path/x.wav
# Options (key=value after --):
#   preset=<id>             preset id (assets/engines/<id>.json), default yamaha_yzf_r1m
#   seconds=<s>             length, default 6
#   profile=cycle           a player's run: cranking from rest, idle, wide open to the limiter and held, released and the rpm falling, wide open again, released.
#   profile=idle|decel|crank|crank_dry|rev  idle: closed throttle. decel: 0.8 throttle for 2.5 s, then closed. crank_dry: cranking with no spark. rev: wide open in neutral, from idle up to the limiter.
#                           crank: starts from rest with the starter held, records the cranking itself
#                           ignition_at=0.8 delays spark for a longer crank. release_at=1 lets go of the button.
#   profile=stabs           warmed engine, neutral. stabs=start:end,... in seconds, or start:end:opening:rise:fall
#   warmup=1                extra idle seconds after catch for warmed profiles
#                           with opening (0..1) and smooth rise/fall durations in seconds. No imposed RPM.
#   panel=game              load the whole spec through the player controls, including the mixture map, without saving the selection
#   profile=follow          a free rev in neutral whose throttle follows track=t:rpm,... (PI on the speed error)
#   profile=sweep|hold      sweep: the rpm is IMPOSED (as on a dyno, clutch held) and ramps from rpm_from to rpm_to over the recording, wide open unless throttle= says otherwise; hold: held at rpm_from. For tracking engine orders, which a free rev (on the limiter in under a second) cannot give.
#   rpm_from=<rpm> rpm_to=<rpm> throttle=<0..1>   for sweep and hold
#   shift_at=<s> shift_to=<rpm> shift_end=<rpm> shift_fall=<s>   sweep only: the quickshifter's spark cut is triggered at shift_at (the ECU's own cut time, throttle shut), the imposed rpm falls to shift_to over shift_fall (default 0.15 s) and then rises to shift_end by the end
#   log=<path>              also writes "time_s,rpm" per rendered block, so the analysis can follow the orders
#   pipes=on|off            on (default, the game): the pipe waves act on the valves. off: the engine feels only the pipe's mean resistance
#   physics_hz=<n>          simulator steps per second, default 28800. The game's default is 1200 and Normal is 2400.
#   intake=on|off           off: intake flow zeroed
#   exhaust=on|off          off: exhaust pulses zeroed
#   rasp=on|off             off: the outlet's gas noise removed
#   muffler=on|off          off: monitor port flow instead of the tail (one-way mode)
#   layers=on|off           off: the sound layers (valve tick, bottom end, driveline, turbo, knock) removed
#   gains=a,b,c,d,e         layer gains in bank order: valvetrain, mechanical, driveline, turbo, knock (desktop set)
#   raw=<path>              also dump the raw exhaust pulses as float32 (pipes=off only)
#   garage=5,6,2.5          stationary room width, length and height in metres. Use mic_exhaust or mic=engine_side mic_gap.
#   garage_bike=1.5,4.5     optional block position across the width and along the length in metres
#   out=<path>              WAV path (required)

const SoundTuning := preload("res://scripts/audio/sound_tuning.gd")
const WAV := preload("res://scripts/audio/wav_writer.gd")

func _args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		var parts := a.split("=", true, 1)
		if parts.size() == 2:
			out[parts[0]] = parts[1]
	return out

func _init() -> void:
	await process_frame
	var o := _args()
	var preset_id: String = o.get("preset", "yamaha_yzf_r1m")
	var seconds := float(o.get("seconds", "6"))
	var profile: String = o.get("profile", "idle")
	var pipes_on: bool = o.get("pipes", "on") != "off"
	var intake_on: bool = o.get("intake", "on") != "off"
	var exhaust_on: bool = o.get("exhaust", "on") != "off"
	var rasp_on: bool = o.get("rasp", "on") != "off"
	var muffler_on: bool = o.get("muffler", "on") != "off"
	var layers_on: bool = o.get("layers", "on") != "off"
	var out_path: String = o.get("out", "")
	var raw_path: String = o.get("raw", "")
	var log_path: String = o.get("log", "")
	var rpm_from := float(o.get("rpm_from", "2000"))
	var rpm_to := float(o.get("rpm_to", "15000"))
	var drive_throttle := float(o.get("throttle", "1.0"))
	var lift_at := float(o.get("lift_at", "0")) # s: the throttle closes here (an imposed-rpm pull, then engine braking)
	var shift_at := float(o.get("shift_at", "0"))
	var shift_to := float(o.get("shift_to", "0"))
	var shift_end := float(o.get("shift_end", "0"))
	var shift_fall := float(o.get("shift_fall", "0.15"))
	var track := []  # track="t:rpm,t:rpm,...": the imposed rpm as a polyline (sweep only); qs="t,t,...": the times the quickshifter cuts the spark
	for pair in String(o.get("track", "")).split(",", false):
		var tv := pair.split(":")
		track.append(Vector2(float(tv[0]), float(tv[1])))
	var qs_times := []
	for t_s in String(o.get("qs", "")).split(",", false):
		qs_times.append(float(t_s))
	var qs_next := 0
	if out_path == "" or not Presets.PRESETS.has(preset_id):
		print("LAB_ERROR need out=<path> and a valid preset=<id>")
		quit(1)
		return

	var spec := EngineSpec.new()
	var preset: Dictionary = Presets.PRESETS[preset_id]
	for key in preset.keys():
		spec.set(key, preset[key])
	# panel=1 sets every sound control to the control panel's default (what the game plays), not EngineSpec's 1.0; tuning=1 and spec= still win over it
	if o.get("panel", "") == "game":
		var tuning_path := SoundTuning.PATH
		SoundTuning.PATH = "" # saved overrides are applied separately below
		var panel := ControlPanel.new()
		root.add_child(panel)
		await process_frame
		var index := panel._preset_ids.find(preset_id)
		if index < 0:
			push_error("Preset not available on the panel: " + preset_id)
			panel.free()
			SoundTuning.PATH = tuning_path
			quit(1)
			return
		PanelPresets.select_preset(panel, index, false)
		panel.apply_to(spec)
		panel.free()
		SoundTuning.PATH = tuning_path
	elif o.get("panel", "") != "":
		for key in SoundTuning.KEYS:
			spec.set(key, float(PanelSchema.get_def(key).get("default", 0.0)))
			var preset_key := "snd_" + key.trim_prefix("sound_") # the preset's own sound levels, as the panel loads them
			if preset.has(preset_key):
				spec.set(key, float(preset[preset_key]))
	# tuning=1 applies the owner's saved sound tuning for this preset (user://sound_tuning.json, written by the panel's Sound page) before the overrides below
	if o.get("tuning", "") != "":
		print("LAB_TUNING applied %d values" % SoundTuning.apply(preset_id, spec))
	# spec=key:value,key:value overrides spec fields after the preset loads (for example muffler_style:short), typed like the field they replace
	for pair in String(o.get("spec", "")).split(",", false):
		var kv := pair.split(":", true, 1)
		if kv.size() == 2 and kv[0] in spec:
			var old: Variant = spec.get(kv[0])
			if typeof(old) == TYPE_BOOL:
				spec.set(kv[0], kv[1] == "true")
			else:
				spec.set(kv[0], kv[1].to_float() if typeof(old) == TYPE_FLOAT else (int(kv[1]) if typeof(old) == TYPE_INT else kv[1]))
	var layout := _game_layout(spec, preset_id)
	var sim := EngineSim.new()
	sim.exhaust_solver = pipes_on
	sim.monitor_ports = not muffler_on
	sim.physics_dt = 1.0 / float(o.get("physics_hz", "28800")) # the game runs 1200 (Fast) to 28800 (Ludicrous) steps a second; the lab defaults to the finest
	sim.fuel.set_kind(spec.fuel)
	sim.set_audio_layout(layout, spec.cylinders)
	var flame_speed := float(o.get("flame_speed", "0")) # m/s; 0 keeps the solver's estimate. For measuring how much the bang depends on it
	var sound := EngineSound.new()
	sound.setup(spec, layout)
	sound._layers.enabled = layers_on
	sound.rpm = spec.idle_target_rpm
	# microphone position: mic=engine_side puts the mic mic_gap m from the engine (default 0.15 m) on the side the tailpipe is on, 0.2 m from the crank axis;
	# the outlet distance comes from the sim's own pipe layout. mic_exhaust=<m> mic_engine=<m> set the distances directly. Without them the tuned mix is unchanged.
	var mic_mode: String = o.get("mic", "")
	var mic_exhaust_m := float(o.get("mic_exhaust", "0"))
	var mic_engine_m := float(o.get("mic_engine", "0"))
	if mic_mode == "engine_side" and layout != null and not layout.pipes.is_empty():
		var tail: Vector3 = layout.pipes[layout.pipes.size() - 1].pts[layout.pipes[layout.pipes.size() - 1].pts.size() - 1]
		var crank := Vector3(0.0, 0.92, 0.0)
		var side := 1.0 if tail.x >= crank.x else -1.0
		var mic_at := crank + Vector3(side * 0.2 * Units.M_TO_SCENE, 0.0, 0.0)
		mic_exhaust_m = mic_at.distance_to(tail) / Units.M_TO_SCENE
		mic_engine_m = float(o.get("mic_gap", "0.15"))
	if o.has("garage"):
		var dims := String(o.garage).split_floats(",")
		if dims.size() != 3 or layout == null or layout.pipes.is_empty():
			push_error("Expected garage=width,length,height and an exhaust layout")
			sound.free()
			quit(1)
			return
		var size := Vector3(dims[0], dims[2], dims[1])
		var position := String(o.get("garage_bike", "")).split_floats(",")
		var block := Vector3(size.x * 0.5, 0.45, size.z * 0.5)
		if position.size() == 2:
			block.x = position[0]
			block.z = position[1]
		var outlet := block + (layout.pipes[-1].pts[-1] - Vector3(0.0, 0.92, 0.0)) / Units.M_TO_SCENE
		var phone := outlet + Vector3.FORWARD * mic_exhaust_m
		if mic_mode == "engine_side":
			phone = block + Vector3(signf(outlet.x - block.x) * mic_engine_m, 0.0, 0.0)
		var room := AABB(Vector3.ZERO, size)
		if not size.is_finite() or size.length() > 100.0 or not room.has_point(phone) or not room.has_point(outlet) or not room.has_point(block) or minf(phone.distance_to(outlet), phone.distance_to(block)) < 0.01:
			push_error("Garage requires sources and a separate microphone inside the room")
			sound.free()
			quit(1)
			return
		sound.set_garage_mic(size, outlet, block, phone)
		print("LAB_GARAGE ", size, " tail ", outlet, " block ", block, " phone ", phone)
	elif mic_exhaust_m > 0.0 or mic_engine_m > 0.0:
		sound.set_mic(mic_exhaust_m, mic_engine_m)
		print("LAB_MIC exhaust %.2f m (%.1f dB)  engine %.2f m (%.1f dB)" % [mic_exhaust_m, linear_to_db(sound._mic_exhaust), mic_engine_m, linear_to_db(sound._mic_engine)])
	var gain_list: String = o.get("gains", "")
	if gain_list != "":
		var parts := gain_list.split(",")
		for i in parts.size():
			sound._layers.set_gain(i, float(parts[i]))

	var writer := WAV.new()
	writer.open(out_path, 44100, 2, 16)
	writer.write_header()
	var log_file: FileAccess = null
	if log_path != "":
		log_file = FileAccess.open(log_path, FileAccess.WRITE)
		log_file.store_line("time_s,rpm")
	var raw_file: FileAccess = null
	if raw_path != "" and not pipes_on:
		raw_file = FileAccess.open(raw_path, FileAccess.WRITE)

	# warm up at idle, the same way the game does before recording (a cranking recording starts from rest instead)
	var steps := 0
	if not profile.begins_with("crank") and profile != "cycle":
		# hold the starter until the engine is well up, as a player does: releasing it near the firing speed can drop a big engine
		while (not sim.running or sim.rpm < spec.idle_target_rpm * 1.5) and steps < int(40.0 / sim.physics_dt):
			sim.step(sim.physics_dt, spec, 0.0, true, true, false, false, 1.0)
			steps += 1
		var warmup := maxf(0.0, float(o.get("warmup", "1")))
		for i in int(warmup / sim.physics_dt):
			sim.step(sim.physics_dt, spec, 0.0, true, false, false, false, 1.0)
	if flame_speed > 0.0 and sim.exhaust != null:
		sim.exhaust.set_flame_speed(flame_speed)
	sim.take_blowdown()
	sim.take_intake_flow()

	var total := int(seconds * 44100)
	var written := 0
	var per_step := 44100.0 * sim.physics_dt
	var remainder := 0.0
	var clock := 0.0
	var shift_done := false
	var peak_pa := 0.0
	var flow_pre := 0.0
	var last_q := 0.0
	var dq_pre := 0.0
	var dq_post := 0.0
	var dq2_pre := 0.0
	var n_pre := 0
	var dq2_win := 0.0
	var n_win := 0
	var dq_win_max := 0.0
	var flow_post := 0.0
	var peak_t := 0.0
	var follow_i := 0.0
	var follow_prev := 0.0
	var follow_rate := 0.0
	var started := sim.running # the stabs profile already warmed the engine up
	var ignition_at := float(o.get("ignition_at", "0"))
	var release_at := float(o.get("release_at", str(seconds)))
	var stabs := []
	for window in String(o.get("stabs", "")).split(",", false):
		var parts := window.split_floats(":")
		if parts.size() in [2, 5] and parts[1] > parts[0]:
			stabs.append(parts)
	while written < total:
		var throttle := 0.0
		if profile == "cycle" or profile == "stabs":
			started = started or (sim.running and sim.rpm > spec.idle_target_rpm * 1.3)
			throttle = 1.0 if ((clock >= 5.0 and clock < 8.0) or (clock >= 14.0 and clock < 17.0)) else 0.0
			if profile == "stabs":
				throttle = 0.0
				for ab: PackedFloat64Array in stabs:
					if clock >= ab[0] and clock < ab[1]:
						throttle = 1.0
						if ab.size() == 5:
							throttle = clampf(ab[2], 0.0, 1.0)
							if ab[3] > 0.0:
								throttle *= smoothstep(ab[0], ab[0] + ab[3], clock)
							if ab[4] > 0.0:
								throttle *= 1.0 - smoothstep(ab[1] - ab[4], ab[1], clock)
		if profile == "decel" and clock < 2.5:
			throttle = 0.8
		elif profile == "rev":
			throttle = 1.0
		elif profile == "follow" and not track.is_empty():
			# free engine in neutral: the throttle follows the polyline rpm (PI on the speed error), so the sim's own load and throttle make the rev
			var target: float = track[track.size() - 1].y
			if clock < track[0].x:
				target = track[0].y
			else:
				for k in range(1, track.size()):
					if clock < track[k].x:
						target = lerpf(track[k - 1].y, track[k].y, clampf((clock - track[k - 1].x) / maxf(track[k].x - track[k - 1].x, 1e-6), 0.0, 1.0))
						break
			var err: float = target - sim.rpm
			var rate: float = (sim.rpm - follow_prev) / maxf(sim.physics_dt, 1e-6)
			follow_prev = sim.rpm
			follow_rate += (rate - follow_rate) * 0.002
			follow_i = clampf(follow_i + err * sim.physics_dt * 0.002, 0.0, 0.2)
			throttle = clampf(0.0008 * err + follow_i - 0.00006 * follow_rate, 0.0, 1.0)
		# sweep and hold: the speed is imposed, as a dynamometer holds it, with the clutch out so the driveline does not fight it
		var imposed := 0.0
		if profile == "sweep" and not track.is_empty():
			imposed = track[track.size() - 1].y
			for k in range(1, track.size()):
				if clock < track[k].x:
					imposed = lerpf(track[k - 1].y, track[k].y, clampf((clock - track[k - 1].x) / maxf(track[k].x - track[k - 1].x, 1e-6), 0.0, 1.0))
					break
			if clock < track[0].x:
				imposed = track[0].y
			if qs_next < qs_times.size():
				if clock >= qs_times[qs_next]:
					sim.ecu.trigger_quickshifter(spec)
					qs_next += 1
		elif profile == "sweep" and shift_at > 0.0:
			if clock < shift_at:
				imposed = lerpf(rpm_from, rpm_to, clock / shift_at)
			elif clock < shift_at + shift_fall:
				imposed = lerpf(rpm_to, shift_to, (clock - shift_at) / shift_fall)
			else:
				imposed = lerpf(shift_to, shift_end, clampf((clock - shift_at - shift_fall) / maxf(seconds - shift_at - shift_fall, 0.01), 0.0, 1.0))
			if clock >= shift_at and not shift_done:
				shift_done = true
				sim.ecu.trigger_quickshifter(spec)
		elif profile == "sweep":
			imposed = lerpf(rpm_from, rpm_to, clampf(clock / seconds, 0.0, 1.0))
		elif profile == "hold":
			imposed = rpm_from
		if imposed > 0.0:
			throttle = drive_throttle if lift_at <= 0.0 or clock < lift_at else 0.0
			sim.omega = imposed * TAU / 60.0
			sim.rpm = imposed
		# crank_dry: the starter turns the engine but the spark stays off, so it cranks without firing
		var cranking := profile.begins_with("crank")
		var ignition := not cranking or (profile != "crank_dry" and clock >= ignition_at)
		var hold := (cranking and clock < release_at) or ((profile == "cycle" or profile == "stabs") and not started)
		sim.step(sim.physics_dt, spec, throttle, ignition, hold, imposed > 0.0, false, 1.0)
		clock += sim.physics_dt
		if shift_done and sim.exhaust != null:
			for pi in 5:
				var pp: float = sim.exhaust.station_pressure(pi)
				if pp > peak_pa:
					peak_pa = pp
					peak_t = clock
		sound.rpm = sim.rpm
		sound.drive.update_from(sim, spec, throttle)
		if not rasp_on:
			sound.exh.outlet_area_m2 = 0.0
		var exhaust_flow: PackedFloat32Array = sim.take_blowdown()
		if shift_at > 0.0:
			for v in exhaust_flow:
				var dq := (v - last_q) * 44100.0 # d(volume flow)/dt: a pipe mouth radiates pressure in proportion to it (monopole)
				last_q = v
				if clock > 3.0 and clock < shift_at - 0.05:
					flow_pre = maxf(flow_pre, absf(v))
					dq_pre = maxf(dq_pre, absf(dq))
					dq2_pre += dq * dq
					n_pre += 1
				elif clock >= shift_at - 0.05 and clock < shift_at + 0.25:
					flow_post = maxf(flow_post, absf(v))
					dq_post = maxf(dq_post, absf(dq))
					dq2_win += dq * dq
					n_win += 1
					if n_win % 220 == 0: # every 5 ms
						dq_win_max = maxf(dq_win_max, dq2_win / 220.0)
						dq2_win = 0.0
		if not exhaust_on:
			exhaust_flow.fill(0.0)
		if raw_file != null:
			raw_file.store_buffer(exhaust_flow.to_byte_array())
		sound.push_flow(exhaust_flow)
		var intake_flow: PackedFloat32Array = sim.take_intake_flow()
		if not intake_on:
			intake_flow.fill(0.0)
		sound.push_intake_flow(intake_flow)
		remainder += per_step
		var frames := int(remainder)
		remainder -= frames
		frames = mini(frames, total - written)
		if log_file != null and frames > 0:
			log_file.store_line("%.5f,%.1f" % [float(written) / 44100.0, sim.rpm])
		writer.store_samples(sound.render(frames))
		written += frames
		if written % (44100 * 4) < frames:
			await process_frame
	if raw_file != null:
		raw_file.close()
	if log_file != null:
		log_file.close()
	writer.finish()
	print("LAB_PRESSURE peak_pa=%.6f guard_samples=%d" % [sound.pressure_peak_pa, sound.output_guard_samples])
	sound.free()
	if sim.exhaust != null and sim.exhaust.has_method("burned_j"):
		var wall: float = sim.exhaust.max_wall_temperature() if sim.exhaust.has_method("max_wall_temperature") else 0.0
		print("LAB_BURN backfires=%d burned_j=%.1f unlit_left_mg=%.3f wall_max_k=%.0f" % [sim.backfire_count, sim.exhaust.burned_j(), sim.exhaust.unlit_kg() * 1.0e6, wall])
	if shift_done:
		print("LAB_FLOW tail volume flow peak before the shift %.3f m3/s, during and after %.3f m3/s (%.1f dB)" % [flow_pre, flow_post, 20.0 * log(maxf(flow_post, 1e-9) / maxf(flow_pre, 1e-9)) / log(10.0)])
		print("LAB_RADIATED monopole pressure (proportional to dQ/dt): peak %.1f dB over the note peak, loudest 5 ms %.1f dB over the note rms" % [20.0 * log(maxf(dq_post, 1e-9) / maxf(dq_pre, 1e-9)) / log(10.0), 10.0 * log(maxf(dq_win_max, 1e-9) / maxf(dq2_pre / maxf(n_pre, 1), 1e-9)) / log(10.0)])
		print("LAB_PEAK pipe pressure after the shift: %.2f bar absolute at %.3f s" % [peak_pa / 1.0e5, peak_t])
	print("LAB_DONE ", out_path, " rpm=", snappedf(sim.rpm, 1))
	quit()

# The exhaust layout as main.gd builds it: from the drawn engine's ports and the bike's rear axle, not the bare default, so pipe
# lengths (and with them the live path's per-cylinder delays and the body's resonances) are the game's.
func _game_layout(spec: EngineSpec, preset_id: String) -> ExhaustLayout:
	var engine := EngineModel.new()
	root.add_child(engine)
	engine.build(spec, preset_id)
	if spec.vehicle_type == "car":
		# a car's exhaust runs under the floor of its own car, which is built around the engine
		var car := CarModel.new()
		root.add_child(car)
		car.build(spec, Ground.Y, engine)
		var car_layout := ExhaustLayout.build(spec, engine.exhaust_ports(), engine.crank_position(), Ground.Y, car.rear_axle, engine.exhaust_port_directions(), 0.0, car)
		engine.queue_free()
		car.queue_free()
		return car_layout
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
