extends SceneTree

# For every four-stroke preset: how hard the intake runner rings with the throttle closed against wide open, at a held rpm. The runner's flow
# swing (max - min, kg/s) closed over wide open; above 1 the closed-throttle runner moves more air back and forth than wide open does, which
# is what plays as a steady tone when the intake sound follows it. Diagnostic only.
# Run: godot --headless --path . -s res://tools/diagnostics/intake_ring_survey.gd -- rpm=6000

func _swing(id: String, thr: float, rpm: float) -> float:
	var s := EngineSpec.new()
	for k in Presets.PRESETS[id]:
		s.set(k, Presets.PRESETS[id][k])
	var sim := EngineSim.new()
	sim.physics_dt = 1.0 / 2400.0
	sim.fuel.set_kind(s.fuel)
	var g := 0
	while (not sim.running or sim.rpm < s.idle_target_rpm * 1.5) and g < 60 * 2400:
		sim.step(sim.physics_dt, s, 0.0, true, true, false, false, 1.0)
		g += 1
	var lo := 1e9
	var hi := -1e9
	for i in 1800:
		sim.omega = rpm * TAU / 60.0
		sim.rpm = rpm
		sim.step(sim.physics_dt, s, thr, true, false, true, false, 1.0)
		if i > 900:
			var c = sim.cylinders[0]
			lo = minf(lo, c.runner_q)
			hi = maxf(hi, c.runner_q)
	return hi - lo


func _init() -> void:
	await process_frame
	var rpm := 6000.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("rpm="):
			rpm = float(a.substr(4))
	var ids := Presets.PRESETS.keys()
	ids.sort()
	for id in ids:
		var s: Dictionary = Presets.PRESETS[id]
		if str(s.get("stroke_type", "four_stroke")) == "two_stroke":
			continue
		var closed := _swing(id, 0.0, rpm)
		var wide := _swing(id, 1.0, rpm)
		print("%-26s closed %.4f  wide open %.4f  closed/open %.1f" % [id, closed, wide, closed / maxf(wide, 1e-9)])
	quit(0)
