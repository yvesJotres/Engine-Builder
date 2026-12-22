extends SceneTree

# Exercise the player preset and the live gas path. A coarse integration used
# to lose nearly half the work at 16,000 rpm, then recover at 16,500.
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		print("FAIL ", message)
		failures += 1


func torque_at(sim: EngineSim, spec: EngineSpec, rpm: float) -> float:
	var cycle := sim.cycle_index
	var work := 0.0
	var count := 0
	for i in roundi(0.36 / sim.physics_dt):
		sim.omega = rpm * TAU / 60.0
		sim.rpm = rpm
		sim.running = true
		sim.step(sim.physics_dt, spec, 1.0, true, false, true, false, 1.0)
		if cycle != sim.cycle_index:
			cycle = sim.cycle_index
			if i * sim.physics_dt > 0.2:
				work += sim.cycle_brake_torque
				count += 1
	check(count > 10, "insufficient complete cycles")
	return work / maxi(count, 1)


func check_starter(spec: EngineSpec) -> void:
	var sim := EngineSim.new()
	sim.physics_dt = 1.0 / 2400.0
	sim.fuel.set_kind(spec.fuel)
	sim.set_audio_layout(ExhaustLayout.build(spec), spec.cylinders)
	var drive := SoundContext.new()
	sim.step(0.01, spec, 0.0, true, true, false, false, 1.0)
	drive.update_from(sim, spec, 0.0)
	check(drive.starter == 1.0 and not drive.starter_contact and sim.rpm == 0.0, "button precedes contact")
	sim.step(0.04, spec, 0.0, true, false, false, false, 1.0)
	check(sim.rpm == 0.0 and not sim.starter_motor.active(), "short tap cancels relay")
	var loaded := false
	var overrun := false
	for i in 60:
		sim.step(1.0 / 60.0, spec, 0.0, false, true, false, false, 1.0)
		drive.update_from(sim, spec, 0.0)
		check(not sim.running and drive.starter_rpm <= spec.starter_free_rpm, "dry crank stays below motor free speed")
		loaded = loaded or drive.starter_load > 0.3
		overrun = overrun or (sim.rpm > drive.starter_rpm + 100.0 and sim.starter_motor.load_fraction == 0.0)
	check(loaded and overrun and drive.starter_contact, "compression loads and releases the one-way clutch")
	for i in 90:
		sim.step(1.0 / 60.0, spec, 0.0, true, true, false, false, 1.0)
	drive.update_from(sim, spec, 0.0)
	check(sim.running and not drive.starter_contact and drive.starter_rpm == 0.0, "catch disconnects and spins down with button held")


func check_start(spec: EngineSpec, hz: int) -> void:
	var sim := EngineSim.new()
	sim.physics_dt = 1.0 / hz
	sim.fuel.set_kind(spec.fuel)
	sim.set_audio_layout(ExhaustLayout.build(spec), spec.cylinders)
	sim.audio_enabled = false
	for attempt in 2:
		var enabled := -1.0
		var peak := 0.0
		var starter := true
		for i in int(6.4 * hz):
			sim.step(sim.physics_dt, spec, 0.0, true, starter, false, false, 1.0)
			if sim.running and enabled < 0.0:
				enabled = i * sim.physics_dt
			if sim.rpm > 1950.0:
				starter = false
			peak = maxf(peak, sim.rpm)
			if attempt == 0 and i == 2 * hz:
				check(sim.rpm > 2000.0 and sim.rpm < 2600.0, "gradual fast idle release")
		print("Start %d at %d Hz, sync %.3f s, peak %.0f, idle %.0f" % [attempt, hz, enabled, peak, sim.rpm])
		check(enabled > 0.18 and enabled < 0.45, "phase acquired before firing")
		check(peak > 2250.0 and peak < 2850.0, "stock start flare")
		check(sim.running and absf(sim.rpm - spec.idle_target_rpm) < 180.0, "settled idle")
		for i in hz:
			sim.step(sim.physics_dt, spec, 0.0, false, false, false, false, 1.0)
		check(sim.rpm < 1.0, "full stop before restart")
	var seeds := {}
	for cylinder in sim.cylinders:
		seeds[cylinder.ccv_seed] = true
	check(seeds.size() == spec.cylinders, "independent combustion draws")


func _init() -> void:
	const Tuning := preload("res://scripts/audio/sound_tuning.gd")
	Tuning.PATH = "user://zx25r_se_no_overrides.json"
	var panel := ControlPanel.new()
	root.add_child(panel)
	await process_frame
	var spec := EngineSpec.new()
	PanelPresets.select_preset(panel, panel._preset_ids.find("kawasaki_zx25r_se"), false)
	panel.apply_to(spec)
	check(spec.individual_throttles and spec.throttle_count == 4 and spec.throttle_bore_mm == 30.0, "four 30 mm throttle bodies")
	check_starter(spec)
	for hz in [1200, 2400]:
		check_start(spec, hz)
	var normal := EngineSim.new()
	var fine := EngineSim.new()
	normal.physics_dt = 1.0 / 2400.0
	fine.physics_dt = 1.0 / 28800.0
	for sim in [normal, fine]:
		sim.fuel.set_kind(spec.fuel)
		sim.set_audio_layout(ExhaustLayout.build(spec), spec.cylinders)
		sim.audio_enabled = false
	for rpm in [14500, 15500, 16000, 16500]:
		var live := torque_at(normal, spec, rpm)
		var reference := torque_at(fine, spec, rpm)
		print("%d rpm, live %.2f Nm, fine %.2f Nm" % [rpm, live, reference])
		check(reference > 0.0 and absf(live - reference) < 0.04 * reference, "step convergence at %d" % rpm)
	# Release the throttle and clutch in neutral after the last hold.
	# Stock clip B falls from roughly 445 to 228 Hz in 0.7 s. Allow for
	# uncertain ridge positions, clutch state and the unknown wrist motion.
	var start := -1
	var finish := -1
	for i in 4800:
		normal.step(normal.physics_dt, spec, 0.0, true, false, false, false, 1.0)
		if start < 0 and normal.rpm < 13350.0:
			start = i
		if normal.rpm < 6840.0:
			finish = i
			break
	var coast := (finish - start) * normal.physics_dt
	print("Closed throttle 13350 to 6840 rpm in %.3f s" % coast)
	check(start >= 0 and coast > 0.5 and coast < 0.9, "neutral coast-down")
	PanelPresets.select_preset(panel, panel._preset_ids.find("kawasaki_ninja_300"), false)
	panel.apply_to(spec)
	check(not spec.sound_physical_pipe, "changing bikes resets physical pipe selection")
	check(spec.sequential_start and spec.starter_free_rpm == 900.0, "changing bikes resets starter settings")
	panel.free()
	print("RESULT: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
