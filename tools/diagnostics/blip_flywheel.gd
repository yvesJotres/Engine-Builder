extends SceneTree

# How the flywheel mass changes a throttle blip in neutral: peak rpm after a 0.3 s blip and the time to fall back under 1.3 times idle. One line per mass multiplier.
# Run: godot --headless --path . -s tools/diagnostics/blip_flywheel.gd -- kawasaki_ninja_300 0.5 1 2 4


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	for k in range(1, args.size()):
		var spec := DynoRunner.spec_for(args[0])
		spec.flywheel_kg *= float(args[k])
		var sim := EngineSim.new()
		sim.fuel.set_kind(spec.fuel)
		sim.physics_dt = 1.0 / 2400.0
		var t := 0.0
		while t < 4.0:
			sim.step(sim.physics_dt, spec, 0.0, true, t < 1.0, false, false, 1.0)
			t += sim.physics_dt
		var idle := sim.rpm
		var peak := 0.0
		var rise_to_3000 := -1.0
		var fall := -1.0
		var t0 := t
		while t < t0 + 6.0:
			var throttle := 1.0 if t < t0 + 0.3 else 0.0
			sim.step(sim.physics_dt, spec, throttle, true, false, false, false, 1.0)
			if sim.rpm > peak:
				peak = sim.rpm
			if rise_to_3000 < 0.0 and sim.rpm > 3000.0:
				rise_to_3000 = t - t0
			if t > t0 + 0.3 and fall < 0.0 and peak > idle * 1.5 and sim.rpm < idle * 1.3:
				fall = t - t0 - 0.3
			t += sim.physics_dt
		print("flywheel x%s (%.2f kg): idle %.0f rpm, peak after a 0.3 s blip %.0f rpm, %s to reach 3,000 rpm, %s to fall back under 1.3x idle" % [
			args[k], spec.flywheel_kg, idle, peak, ("%.2f s" % rise_to_3000) if rise_to_3000 >= 0.0 else "never", ("%.2f s" % fall) if fall >= 0.0 else "more than 5 s"])
	quit(0)
