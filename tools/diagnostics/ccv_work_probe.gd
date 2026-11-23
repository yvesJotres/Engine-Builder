extends SceneTree
## t_ad4aa02f round 2: mean-work bias probe. Impose rpm (no governor), closed throttle,
## collect per-cycle IMEP + 10-90 burn duration, report mean/COV and the empirical
## work-vs-burn curvature. Same setup as render_sound.gd (panel=1, game layout, 28800 Hz).
## Usage: godot --headless --path . -s tools/diagnostics/ccv_work_probe.gd -- preset=kawasaki_ninja_300 gain=0.6 rpm=1400 sec=8 seed=2596069104

const SoundTuning := preload("res://scripts/audio/sound_tuning.gd")

var _args: Dictionary = {}


func _init() -> void:
	await process_frame
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			_args[kv[0]] = kv[1]
	var preset_id: String = _args.get("preset", "kawasaki_ninja_300")
	var gain := float(_args.get("gain", "0.6"))
	var rpm := float(_args.get("rpm", "1400"))
	var secs := float(_args.get("sec", "8"))
	var seed := int(_args.get("seed", "2596069104"))
	var throttle := float(_args.get("throttle", "0"))
	var spec := EngineSpec.new()
	var preset: Dictionary = Presets.PRESETS[preset_id]
	for key in preset.keys():
		spec.set(key, preset[key])
	for key in SoundTuning.KEYS:
		spec.set(key, float(PanelSchema.get_def(key).get("default", 0.0)))
		var preset_key := "snd_" + key.trim_prefix("sound_")
		if preset.has(preset_key):
			spec.set(key, float(preset[preset_key]))
	var layout := _game_layout(spec, preset_id)
	var sim := EngineSim.new()
	sim.physics_dt = 1.0 / 28800.0
	sim.fuel.set_kind(spec.fuel)
	sim.set_audio_layout(layout, spec.cylinders)
	# one step builds the cylinders; then pin the CCV gain/seed before warm-up
	sim.step(sim.physics_dt, spec, 0.0, true, true, false, false, 1.0)
	for cy in sim.cylinders:
		cy.ccv_gain = gain
		cy.ccv_seed = seed
		cy._ccv_state = seed & 0xFFFFFFFF
		cy._cfg_dirty = true
	var steps := 0
	while (not sim.running or sim.rpm < spec.idle_target_rpm * 1.5) and steps < int(40.0 / sim.physics_dt):
		sim.step(sim.physics_dt, spec, 0.0, true, true, false, false, 1.0)
		steps += 1
	# settle: rpm>0 imposes the speed (dyno hold); rpm=0 lets the sim's own idle governor run (the render's operating point)
	var impose := rpm > 0.0
	for i in int(4.0 / sim.physics_dt):
		if impose:
			sim.omega = rpm * TAU / 60.0
			sim.rpm = rpm
		sim.step(sim.physics_dt, spec, throttle, true, false, impose, false, 1.0)
	var frame_dt := sim.physics_dt
	var n := int(secs / frame_dt)
	var io: Array = []
	var prev_cross: Array = []
	var imeps: Array = []
	var burns: Array = []
	var ca50s: Array = []
	var xres: Array = []
	var ivct: Array = []
	for cy in sim.cylinders:
		io.append(cy.intake_open)
		prev_cross.append(floorf((cy.phi - cy.intake_open) / 720.0))
	for i in n:
		if impose:
			sim.omega = rpm * TAU / 60.0
			sim.rpm = rpm
		sim.step(sim.physics_dt, spec, throttle, true, false, impose, false, 1.0)
		for ci in sim.cylinders.size():
			var cy = sim.cylinders[ci]
			var cross := floorf((cy.phi - io[ci]) / 720.0)
			if cross > prev_cross[ci] and cy.last_burn_10_90 > 0.0:
				imeps.append(cy.last_imep)
				burns.append(cy.last_burn_10_90)
				ca50s.append(cy.last_ca50)
				xres.append(cy.last_residual_fraction)
				ivct.append(cy.last_ivc_temp)
			prev_cross[ci] = cross
	var mi := _mean(imeps)
	var mb := _mean(burns)
	var cov_i := _sd(imeps) / maxf(absf(mi), 1e-9)
	var cov_b := _sd(burns) / maxf(mb, 1e-9)
	print("preset=%s gain=%.3f rpm=%.0f throttle=%.2f solver=%s cycles=%d" % [preset_id, gain, rpm, throttle, "live" if Cylinder.native_available else "script", imeps.size()])
	print("mean_imep_kPa=%.4f cov_imep=%.4f%% mean_burn10_90_deg=%.4f cov_burn=%.4f%% mean_ca50=%.2f final_rpm=%.1f" % [mi / 1000.0, cov_i * 100.0, mb, cov_b * 100.0, _mean(ca50s), sim.rpm])
	print("mean_xres=%.4f mean_ivc_t=%.1f K" % [_mean(xres), _mean(ivct)])
	# quadratic fit imep = c0 + c1*(b-mb) + c2*(b-mb)^2 (least squares, normal equations)
	if imeps.size() > 10:
		var s0 := 0.0; var s1 := 0.0; var s2 := 0.0; var s3 := 0.0; var s4 := 0.0
		var t0 := 0.0; var t1 := 0.0; var t2 := 0.0
		for j in imeps.size():
			var x: float = burns[j] - mb
			var y: float = imeps[j]
			var x2 := x * x
			s0 += 1.0; s1 += x; s2 += x2; s3 += x2 * x; s4 += x2 * x2
			t0 += y; t1 += x * y; t2 += x2 * y
		# solve 3x3
		var m := [[s0, s1, s2, t0], [s1, s2, s3, t1], [s2, s3, s4, t2]]
		for col in 3:
			var piv := col
			for r in range(col + 1, 3):
				if absf(m[r][col]) > absf(m[piv][col]):
					piv = r
			var tmp = m[col]; m[col] = m[piv]; m[piv] = tmp
			for r in range(col + 1, 3):
				var f: float = m[r][col] / m[col][col]
				for k in range(col, 4):
					m[r][k] -= f * m[col][k]
		var c2: float = m[2][3] / m[2][2]
		var c1: float = (m[1][3] - m[1][2] * c2) / m[1][1]
		var c0: float = (m[0][3] - m[0][1] * c1 - m[0][2] * c2) / m[0][0]
		var kappa := -mb * 2.0 * c2 / c1 if absf(c1) > 1e-12 else 0.0
		print("fit: c0_kPa=%.4f c1_kPa_per_deg=%.5f c2_kPa_per_deg2=%.6f kappa_emp=%.4f" % [c0 / 1000.0, c1 / 1000.0, c2 / 1000.0, kappa])
	quit(0)


func _mean(v: Array) -> float:
	var s := 0.0
	for x in v:
		s += x
	return s / maxf(1.0, float(v.size()))


func _sd(v: Array) -> float:
	if v.size() < 2:
		return 0.0
	var m := _mean(v)
	var s := 0.0
	for x in v:
		s += (x - m) * (x - m)
	return sqrt(s / (v.size() - 1))


# Same layout build as render_sound.gd _game_layout (the game's pipe lengths).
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
