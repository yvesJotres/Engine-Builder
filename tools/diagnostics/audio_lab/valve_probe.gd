extends SceneTree

# The valvetrain layer on its own at held rpm, driven the way the game drives it (live cylinder phases from the preset's firing
# order, advancing with the crank), for a level-versus-rpm table: rms, peak, and the slope in dB per doubling of rpm.
# Run: godot --headless --path . -s res://tools/diagnostics/audio_lab/valve_probe.gd -- preset=kawasaki_zx25r rpms=1500,3000,6000,12000,16500


func _init() -> void:
	await process_frame
	var preset_id := "kawasaki_zx25r"
	var rpms := [1500.0, 3000.0, 6000.0, 12000.0, 16500.0]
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
	var fire := PackedFloat32Array()
	for d in spec.fire_deg:
		fire.append(float(d))
	print("%s: %d cylinders, %d valves each, redline %.0f rpm" % [preset_id, spec.cylinders, spec.valves_per_cylinder, spec.redline_rpm])
	print("%8s %10s %8s %12s" % ["rpm", "rms dBFS", "peak", "dB/doubling"])
	var prev_db := NAN
	var prev_rpm := 0.0
	for rpm in rpms:
		var layer := ValvetrainLayer.new()
		layer.configure(spec)
		var c := SoundContext.new()
		c.rpm = rpm
		c.running = true
		c.four_stroke = true
		c.cylinders = spec.cylinders
		c.valves_per_cylinder = spec.valves_per_cylinder
		var frames := 735
		var crank_deg := 0.0
		var acc := 0.0
		var count := 0
		var peak := 0.0
		for block in 120:
			var phases := PackedFloat32Array()
			for f in fire:
				phases.append(fposmod(crank_deg + f, 720.0))
			c.cylinder_phase_deg = phases
			var out: PackedFloat32Array = layer.render(frames, c)
			crank_deg = fposmod(crank_deg + rpm * 6.0 / 44100.0 * frames, 720.0)
			if block >= 20:
				for x in out:
					acc += x * x
					peak = maxf(peak, absf(x))
					count += 1
		var db := 20.0 * log(sqrt(acc / count) + 1e-12) / log(10.0)
		var slope := "" if is_nan(prev_db) else "%.1f" % ((db - prev_db) / (log(rpm / prev_rpm) / log(2.0)))
		print("%8.0f %10.1f %8.3f %12s" % [rpm, db, peak, slope])
		prev_db = db
		prev_rpm = rpm
	quit()
