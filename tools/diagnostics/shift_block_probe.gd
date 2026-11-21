extends SceneTree

# Scratch probe: replays the shift_behavior_test block that is failing on the working tree (t_6fc3d062),
# printing the gate context per frame so the refusal/engagement moment is visible. Not a suite test.

func _init() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main._panel._on_preset_selected(main._panel._preset_ids.find("yamaha_yzf_r1m"))
	main._panel.apply_to(main.spec)
	main.spec.quickshifter = false
	var sim: EngineSim = main._sim
	sim.gear.gear_ratios = main.spec.gear_ratios
	sim.gear.gear = 2
	sim.speed = 12.0
	sim.clutch_engage = 1.0
	# jump straight to the failing block: fresh running sim in 4th at WOT (shift_behavior lines 76-121)
	sim = EngineSim.new()
	main._sim = sim
	sim.gear.gear_ratios = main.spec.gear_ratios
	sim.gear.gear = 3
	sim.speed = 12.0
	var ratio: float = main.spec.primary_ratio * float(sim.gear.gear_ratios[2]) * main.spec.final_drive
	sim.omega = sim.speed / EngineSim.tire_radius_m() * ratio
	sim.rpm = sim.omega * 60.0 / TAU
	sim.running = true
	main._throttle = 1.0
	for frame in 60:
		sim.step(1.0 / 60.0, main.spec, main._throttle, true, false, false, false, 1.0)
	main._shift(true)
	for frame in 6:
		sim.step(1.0 / 60.0, main.spec, main._throttle, true, false, false, false, 1.0)
		main._update_shift_request(1.0 / 60.0)
	print("after preload: gear %d pending %d" % [sim.gear.gear, main._pending_shift])
	main._throttle = 0.0
	for frame in 40:
		sim.step(1.0 / 60.0, main.spec, main._throttle, true, false, false, false, 1.0)
		main._update_shift_request(1.0 / 60.0)
	print("after lift: gear %d pending %d" % [sim.gear.gear, main._pending_shift])
	main._throttle = 1.0
	for frame in 60:
		sim.step(1.0 / 60.0, main.spec, main._throttle, true, false, false, false, 1.0)
	var held_ratio: float = main.spec.primary_ratio * float(sim.gear.gear_ratios[sim.gear.gear - 1]) * main.spec.final_drive
	sim.rpm = sim.speed / EngineSim.tire_radius_m(main.spec) * held_ratio * 60.0 / TAU
	main._shift(false)
	print("press: gear %d pending %d load %.1f rpm %.0f speed %.1f w_in %.0f" % [
		sim.gear.gear, main._pending_shift, sim.gearbox_load, sim.rpm, sim.speed, sim.gearbox_input_omega])
	for frame in 6:
		sim.step(1.0 / 60.0, main.spec, main._throttle, true, false, false, false, 1.0)
		main._update_shift_request(1.0 / 60.0)
	print("after 6 WOT frames: gear %d pending %d shift_time %.2f" % [sim.gear.gear, main._pending_shift, main._shift_time])
	var saw_neutral := false
	for frame in 42:
		if sim.gear.gear == 0:
			saw_neutral = true
			main._throttle = 1.0
		else:
			main._throttle = 0.0
		sim.step(1.0 / 60.0, main.spec, main._throttle, true, false, false, false, 1.0)
		main._update_shift_request(1.0 / 60.0)
		var st: Dictionary = sim.gear.engagement_state()
		var slip := 0.0
		if st.get("armed", false):
			slip = float(st["slip_omega"])
		if frame < 8 or frame % 4 == 0:
			print("f%02d gear %d pend %d T %7.1f slip %7.1f req %6.1f avail %5.1f eng %s sttl %.2f" % [
				frame, sim.gear.gear, main._pending_shift, float(st.get("torque_nm", 0.0)), slip,
				float(st.get("f_req", 0.0)), float(st.get("f_avail", 0.0)), str(st.get("engages", false)), main._shift_time])
		if sim.gear.gear == 3:
			break
	print("END: gear %d neutral_seen %s pending %d" % [sim.gear.gear, saw_neutral, main._pending_shift])
	var evs: Array = sim.gear.drain_events()
	var types := {}
	for e in evs:
		types[e.type] = int(types.get(e.type, 0)) + 1
	print("events queued: ", types)
	main.free()
	quit(0)
