extends SceneTree

# Does a preset start, idle and rev? Cranks from rest, prints rpm each second for the idle, then wide open in neutral for a few seconds. Diagnostic only.
# Run: godot --headless --path . -s res://tools/diagnostics/start_rev_probe.gd -- honda_cbr250rr_mc14 [physics_hz]

func _init() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var preset := args[0]
	var hz := int(args[1]) if args.size() > 1 else 2400
	var spec := EngineSpec.new()
	for k in Presets.PRESETS[preset]:
		spec.set(k, Presets.PRESETS[preset][k])
	print("%s: validation '%s', idle target %.0f, redline %.0f" % [preset, spec.validation_warning(), spec.idle_target_rpm, spec.redline_rpm])
	var sim := EngineSim.new()
	sim.physics_dt = 1.0 / float(hz)
	sim.fuel.set_kind(spec.fuel)
	var line := ""
	var t := 0.0
	var started_at := -1.0
	while t < 30.0:
		var thr := 0.0
		var starter := not (sim.running and sim.rpm > spec.idle_target_rpm * 1.2)
		if started_at > 0.0 and t > started_at + 6.0 and t < started_at + 10.0:
			thr = 1.0
		sim.step(sim.physics_dt, spec, thr, true, starter and started_at < 0.0, false, false, 1.0)
		t += sim.physics_dt
		if started_at < 0.0 and sim.running and sim.rpm > spec.idle_target_rpm * 1.2:
			started_at = t
			print("started at %.2f s, rpm %.0f" % [t, sim.rpm])
		if int(t * 2.0) != int((t - sim.physics_dt) * 2.0):
			line += "%.1f:%.0f%s " % [t, sim.rpm, "R" if sim.running else "-"]
		if started_at > 0.0 and t > started_at + 12.0:
			break
	print(line)
	quit(0)
