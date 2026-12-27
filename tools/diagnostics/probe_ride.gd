extends SceneTree

# Rides the real explore mode flat out from rest, then brakes, and prints what the tyres did.
# Run: godot --headless --path . -s tools/diagnostics/probe_ride.gd -- ducati_panigale_v4 honda_cbr150r


func _initialize() -> void:
	run.call_deferred()


func step(main: Node) -> void:
	main._process(1.0 / 60.0)
	main._explore._process(1.0 / 60.0)


func run() -> void:
	root.set_meta("start_mode", "explore")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("staged_start", true)
	root.add_child(main)
	current_scene = main
	while main.has_meta("staged_start"):
		await process_frame
	main.set_process(false)
	main._explore.set_process(false)
	for id in OS.get_cmdline_user_args():
		PanelPresets.select_preset(main._panel, main._panel._preset_ids.find(id), false)
		await main.flush_rebuild()
		var sim: EngineSim = main._sim
		sim.physics_dt = 1.0 / 2400.0 # not the saved setting: the figures must not depend on it
		main._explore.restart()
		main._touch_brake = false
		main._explore._touch_rear = false
		main._touch_throttle = 0.0
		sim.gear.gear = 0
		sim.speed = 0.0
		for i in 180:
			step(main)
		print("== %s  tc=%s" % [id, main.spec.traction_control_enabled])
		var spin := 0.0
		var worst := 0.0
		var pitch_time := 0.0
		var t100 := -1.0
		main._touch_throttle = 1.0
		for i in int(OS.get_environment("FRAMES")) if OS.has_environment("FRAMES") else 600:
			step(main)
			var s := DrivenAxle.slip(sim.rear_wheel_rpm(main.spec) * TAU / 60.0, sim.speed, EngineSim.tire_radius_m(main.spec))
			if s > 0.2:
				spin += 1.0 / 60.0
			worst = maxf(worst, s)
			if t100 < 0.0 and sim.speed >= 100.0 / 3.6:
				t100 = i / 60.0
			if i % 30 == 29 or (i < 90 and i % 3 == 0):
				print("t=%5.2f v=%5.1f km/h gear=%d rpm=%5.0f slip=%.2f clutch=%.2f pull=%.2f stuck=%s wheel=%.0f cap=%.0f" % [(i + 1) / 60.0, sim.speed * 3.6, sim.gear.gear, sim.rpm, s, sim.clutch_engage, sim.clutch_pull, sim.axle.all_stuck(), sim.rear_wheel_rpm(main.spec), sim.axle.capacity()])
		var v := sim.speed
		main._touch_throttle = 0.0
		main._touch_brake = true
		main._explore._touch_rear = true
		var dist := 0.0
		var frames := 0
		while sim.speed > 0.3 and frames < 900:
			step(main)
			dist += sim.speed / 60.0
			frames += 1
		print("SUMMARY %s: 0-100 %.2f s, spin>0.2 %.2f s, peak slip %.2f, brake %.0f->0 km/h in %.1f m (mean %.2f g), running=%s" % [
			id, t100, spin, worst, v * 3.6, dist, v * v / (2.0 * maxf(dist, 0.1) * 9.81), sim.running])
	quit()
