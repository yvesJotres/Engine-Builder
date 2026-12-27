extends SceneTree

const LAST_ENGINE := "user://last_engine.cfg"

# A quickshifter upshift at full throttle must change gear with the clutch engaged, and the same shift must not happen
# without the quickshifter. Exits 1 if a check fails. Run: godot --headless --path . -s tests/unit/drivetrain/quickshift_shift_test.gd
func _init() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 60:
		await process_frame

	var with_qs := _upshift(main, true)
	var without_qs := _upshift(main, false)
	print("gear after quickshift up: with QS %d, without QS %d" % [with_qs, without_qs])
	var part := _upshift(main, true, 0.3)
	var part_cut: bool = main._sim.ecu.is_quickshifter_active()
	main._sim.ecu.update(1.0, 7000.0, 0.0, false) # clear the cut
	main._clutch_held = true
	_upshift(main, true)
	var clutch_cut: bool = main._sim.ecu.is_quickshifter_active()
	print("30%% throttle: gear %d, cut %s. Clutch lever held: cut %s" % [part, part_cut, clutch_cut])
	var ok := with_qs == 2 and without_qs == 1 and part == 2 and part_cut and not clutch_cut
	main._clutch_held = false
	var last := FileAccess.get_file_as_bytes(LAST_ENGINE) # picking a bike below rewrites the player's last-used engine
	for id in ["yamaha_yzf_r1m", "honda_cbr1000rrr_sp", "honda_cbr250rr_sp_qs", "kawasaki_zx25r", "kawasaki_zx25r_se", "ducati_panigale_v4"]:
		ok = _limits(main, id) and ok
		if id in ["honda_cbr1000rrr_sp", "ducati_panigale_v4"]:
			ok = _low_rev_shifts(main, id) and ok
	# the cut must hold until the gear is in (V4, MT-07), and must reach two-stroke combustion (RD350, 150RR)
	for id in ["ducati_panigale_v4", "yamaha_mt07", "yamaha_rd350", "kawasaki_ninja_150rr"]:
		ok = _full_throttle_shift(main, id) and ok
	if not last.is_empty():
		FileAccess.open(LAST_ENGINE, FileAccess.WRITE).store_buffer(last)
	print("quickshift_shift_test: %s" % ("PASSED" if ok else "FAILED"))
	quit(0 if ok else 1)


# Sets up a full-throttle upshift from first gear with the clutch engaged, returns the gear afterwards
func _upshift(main: Node, quickshifter: bool, throttle := 1.0) -> int:
	main.spec.gear_ratios = [6.362, 4.918, 3.934, 3.152, 2.530, 2.136] # the CBR250RR's gearbox, as the game sets it
	main._sim.gear.gear_ratios = main.spec.gear_ratios
	# The app opens on whatever engine was last used; a dual-clutch car ignores the lever, so pin a bike gearbox.
	main.spec.vehicle_type = "motorcycle"
	main.spec.transmission_type = "manual"
	main.spec.quickshifter = quickshifter
	main.spec.has_quickshifter = true
	main.spec.quickshifter_min_rpm = 3000.0
	main._sim.gear.gear = 1
	main._sim.rpm = 7000.0
	main._sim.speed = 20.0 # moving: from a stop, first-gear upshifts go to neutral, not second
	main._sim.clutch_engage = 1.0
	main._throttle = throttle
	main._pending_shift = 0
	main._shift(true)
	main._update_shift_request(0.0)
	return main._sim.gear.gear


# On the preset's own settings, as the panel applies them: no cut just under the minimum revs, a cut just over it, and a
# closed-throttle downshift blips unless the bike's quickshifter is upshift only.
func _limits(main: Node, id: String) -> bool:
	main._panel._on_preset_selected(main._panel._preset_ids.find(id))
	main._panel.apply_to(main.spec)
	var spec: EngineSpec = main.spec
	var cuts := []
	for rpm in [spec.quickshifter_min_rpm - 50.0, spec.quickshifter_min_rpm + 50.0]:
		var sim := _ride(main, 2, rpm, 0.5)
		main._shift(true)
		cuts.append(sim.ecu.is_quickshifter_active())
	var down := _ride(main, 3, spec.redline_rpm * 0.5, 0.0)
	main._shift(false)
	var blip: bool = down.ecu.quickshifter_blip_active()
	var ok: bool = cuts == [false, true] and blip == (id != "yamaha_yzf_r1m")
	print("%s: min %.0f rpm, cut at -50/+50 rpm %s, downshift blip %s: %s" % [id, spec.quickshifter_min_rpm, cuts, blip, "ok" if ok else "FAIL"])
	return ok


func _ride(main: Node, gear: int, rpm: float, throttle: float) -> EngineSim:
	var sim := EngineSim.new()
	main._sim = sim
	main._throttle = throttle
	main._pending_shift = 0
	main._shift_target = -1
	sim.gear.gear_ratios = main.spec.gear_ratios
	sim.gear.gear = gear
	sim.rpm = rpm
	sim.omega = rpm * TAU / 60.0
	sim.speed = sim.omega / (main.spec.primary_ratio * float(main.spec.gear_ratios[gear - 1]) * main.spec.final_drive) * EngineSim.tire_radius_m(main.spec)
	sim.clutch_engage = 1.0
	sim.running = true
	return sim


func _full_throttle_shift(main: Node, id: String) -> bool:
	main._panel._on_preset_selected(main._panel._preset_ids.find(id))
	main._panel.apply_to(main.spec)
	main.spec.quickshifter = true
	var missed := 0
	for gear in [1, 2, 3]:
		var sim := _ride(main, gear, main.spec.redline_rpm * 0.7, 1.0)
		for i in 18:
			sim.step(1.0 / 60.0, main.spec, 1.0, true, false, false, false, 1.0)
		main._shift(true)
		for i in 36:
			sim.step(1.0 / 60.0, main.spec, 1.0, true, false, false, false, 1.0)
		if sim.gear.gear != gear + 1:
			missed += 1
	print("%s: %d of 3 full-throttle upshifts missed: %s" % [id, missed, "ok" if missed == 0 else "FAIL"])
	return missed == 0


# The gear must really go in just above the minimum revs, wherever in the engine cycle the lever is pressed.
func _low_rev_shifts(main: Node, id: String) -> bool:
	var missed := 0
	for k in 8:
		var sim := _ride(main, 4, main.spec.quickshifter_min_rpm + 30.0 + k * 17.0, 0.5 if k % 2 == 0 else 1.0)
		for i in 9 + k:
			sim.step(1.0 / 60.0, main.spec, main._throttle, true, false, false, false, 1.0)
		main._shift(true)
		for i in 12:
			sim.step(1.0 / 60.0, main.spec, main._throttle, true, false, false, false, 1.0)
		if sim.gear.gear != 5:
			missed += 1
	print("%s: %d of 8 low-rev upshifts missed: %s" % [id, missed, "ok" if missed == 0 else "FAIL"])
	return missed == 0
