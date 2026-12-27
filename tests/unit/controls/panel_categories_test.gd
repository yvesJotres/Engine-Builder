extends SceneTree

# The reworked panel: the category pages and their tabs, Forced induction shown only for bikes that have a compressor, Rider aids on every bike,
# ABS and traction control hidden until they are built, a reset that puts back only its own category, and the shift force and flat
# shift settings reaching the spec and the ECU. Exits 1 on any failure.
# Run: godot --headless --path . -s res://tests/unit/controls/panel_categories_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	var library = EngineLibrary.get_instance()
	library._library = Presets.PRESETS
	library._ready = true
	var panel := ControlPanel.new()
	root.add_child(panel)
	await process_frame

	check(panel._category_selector.item_count == ControlPanel.CATEGORIES.size(), "each category has a selector entry")
	check(panel._pages_root.get_child_count() == ControlPanel.CATEGORIES.size(), "each category has a page")
	check(panel._pages_root.get_child(1).name == "Intake and fuel" and panel._pages_root.get_child(5).name == "Forced induction", "pages follow the tab order")

	# a plain bike sees neither optional category; a quickshifter bike sees Rider aids; a compressor bike sees Forced induction
	_pick(panel, "honda_cbr150r")
	check(panel._category_selector.is_item_disabled(5), "the CBR150R has no Forced induction tab")
	check(not panel._category_selector.is_item_disabled(6), "the CBR150R has a Rider aids tab: every bike can use the aids")
	_pick(panel, "kawasaki_zx25r")
	check(not panel._category_selector.is_item_disabled(6), "the ZX-25R has a Rider aids tab")
	check(panel._category_selector.is_item_disabled(5), "the ZX-25R has no Forced induction tab")
	_pick(panel, "honda_v3r900")
	check(not panel._category_selector.is_item_disabled(5), "the V3R has a Forced induction tab")
	# the battery rows belong to the electric compressor, and a blower geared to the crank has no response time
	for case in [["honda_v3r900", true, true], ["amg_m276_v6", false, true], ["kawasaki_h2r", false, false]]:
		_pick(panel, case[0])
		check(panel._controls["compressor_battery"].visible == case[1] and panel._row_labels["compressor_power"].visible == case[1], "%s: battery rows shown must be %s" % [case[0], case[1]])
		check(panel._controls["boost_time"].visible == case[2], "%s: boost response shown must be %s" % [case[0], case[2]])
	panel._apply_search("response")
	check(not panel._controls["boost_time"].visible, "a search does not bring back a row the H2R does not use")
	panel._apply_search("")
	_pick(panel, "honda_v3r900")

	# a hidden category is left for the first page
	panel._select_category(5)
	_pick(panel, "honda_cbr150r")
	check(panel._category == 0, "leaving for a bike without Forced induction returns to the Engine page, got %d" % panel._category)

	# ABS and traction control are shown on every bike: both have physics
	for name in Presets.PRESETS:
		_pick(panel, name)
		check(panel._controls["abs_enabled"].visible == ControlPanel.ABS_AVAILABLE, "%s: ABS visibility follows ABS_AVAILABLE" % name)
		check(panel._controls["traction_control_enabled"].visible == ControlPanel.TRACTION_AVAILABLE, "%s: traction control visibility follows TRACTION_AVAILABLE" % name)

	# a reset puts back only its own category
	_pick(panel, "kawasaki_zx25r")
	var preset: Dictionary = Presets.PRESETS["kawasaki_zx25r"]
	var idle_before: float = panel._controls["idle"].value
	panel._controls["idle"].value = idle_before + 300.0
	panel._controls["redline"].value = float(preset["redline_rpm"]) + 1500.0
	panel._reset_category(8) # Vehicle
	check(is_equal_approx(panel._controls["redline"].value, float(preset["redline_rpm"])), "the Vehicle reset restores the redline, got %.0f" % panel._controls["redline"].value)
	check(is_equal_approx(panel._controls["idle"].value, idle_before + 300.0), "the Vehicle reset leaves the Ignition idle alone, got %.0f" % panel._controls["idle"].value)
	panel._reset_category(4) # Ignition
	check(is_equal_approx(panel._controls["idle"].value, idle_before), "the Ignition reset restores the idle, got %.0f" % panel._controls["idle"].value)

	# the Running gear page resets the running gear, and only it
	var fork: OptionButton = panel._controls["fork_model"]
	var fork_before := fork.selected
	fork.select((fork_before + 1) % fork.item_count)
	panel._reset_category(8)
	check(fork.selected != fork_before, "the Vehicle reset leaves the fork alone")
	var chassis := ControlPanel.CATEGORIES.find("Chassis")
	for key in ["frame_style", "fork_model", "rake", "swingarm_style", "rear_suspension"]:
		check(panel._category_of_key(key) == chassis, key + " belongs to Chassis")
	panel._apply_search("sidearm")
	check(panel._category == chassis and panel._controls["swingarm_style"].visible, "sidearm search opens the swingarm setting")
	panel._apply_search("")
	panel._reset_category(chassis)
	check(fork.selected == fork_before, "the Chassis reset restores the fork")
	_pick(panel, "amg_m276_v6")
	check(panel._category_selector.is_item_disabled(chassis) and panel._category == 8, "car presets use Vehicle")

	# tyre size: the preset's sizes show on the fields, aspect as a percent, and an edit reaches the spec
	_pick(panel, "kawasaki_zx25r")
	check(panel._controls["rear_tire_width"].value == 150.0 and panel._controls["rear_tire_aspect"].value == 60.0 and panel._controls["front_rim"].value == 17.0, "the ZX-25R shows 150/60-17")
	panel._controls["rear_tire_width"].value = 160.0
	panel._controls["rear_tire_aspect"].value = 65.0
	var tyres := EngineSpec.new()
	panel.apply_to(tyres)
	check(tyres.rear_tire_width_mm == 160.0 and is_equal_approx(tyres.rear_tire_aspect, 0.65), "tyre size reaches the spec, got %.0f/%.2f" % [tyres.rear_tire_width_mm, tyres.rear_tire_aspect])

	# a build saved before these fields existed loads its own preset's sizes, not the ones on screen
	panel.builds_path = "user://tyre_field_builds_test.cfg"
	_pick(panel, "kawasaki_zx25r")
	panel._build_name.text = "old"
	panel._save_build()
	var config := ConfigFile.new()
	config.load(panel.builds_path)
	var saved: Dictionary = config.get_value("old", "controls")
	for key in ["rear_tire_width", "rear_tire_aspect"]:
		saved.erase(key)
	config.set_value("old", "controls", saved)
	config.save(panel.builds_path)
	panel._controls["rear_tire_width"].value = 200.0
	panel._controls["rear_tire_aspect"].value = 55.0
	panel._refresh_builds("old")
	panel._load_build()
	check(panel._controls["rear_tire_width"].value == 150.0 and panel._controls["rear_tire_aspect"].value == 60.0, "an old build restores its own tyre size, got %.0f/%.0f" % [panel._controls["rear_tire_width"].value, panel._controls["rear_tire_aspect"].value])
	DirAccess.remove_absolute(panel.builds_path)

	# shift force and flat shift reach the spec
	_pick(panel, "kawasaki_zx25r")
	panel._controls["qs_sensitivity"].value = 0.4
	panel._controls["qs_flat_shift"].select(1)
	var spec := EngineSpec.new()
	panel.apply_to(spec)
	check(is_equal_approx(spec.quickshifter_sensitivity, 0.4), "the shift force reaches the spec, got %.2f" % spec.quickshifter_sensitivity)
	check(spec.quickshifter_flat_shift, "flat shift reaches the spec")

	# the minimum revs and the auto-blip start at the bike's own values, reach the spec, and a search finds every quickshifter row
	var aids := EngineSpec.new()
	_pick(panel, "yamaha_yzf_r1m")
	panel.apply_to(aids)
	check(is_equal_approx(aids.quickshifter_min_rpm, 2000.0) and not aids.quickshifter_down, "the R1M starts at 2000 rpm, upshifts only")
	panel._controls["qs_min_rpm"].value = 4500.0
	panel._controls["qs_down"].select(1)
	panel.apply_to(aids)
	check(is_equal_approx(aids.quickshifter_min_rpm, 4500.0) and aids.quickshifter_down, "the panel's minimum revs and auto-blip reach the spec")
	panel._reset_category(6) # Rider aids
	check(is_equal_approx(panel._controls["qs_min_rpm"].value, 2000.0) and panel._controls["qs_down"].selected == 0, "the Rider aids reset restores both")
	panel._apply_search("quickshifter")
	check(panel._category == 6, "searching quickshifter opens Rider aids, got page %d" % panel._category)
	for key in ["qs_enabled", "qs_min_rpm", "qs_down", "qs_sensitivity", "qs_cut_base", "qs_blip_time", "qs_blip_throttle", "qs_flat_shift"]:
		check(panel._controls[key].visible, "searching quickshifter shows %s" % key)
	check(not panel._controls["launch_control"].visible, "searching quickshifter hides launch control")
	panel._apply_search("")
	_pick(panel, "kawasaki_zx25r")

	# and flat shift holds the throttle through the cut; with it off the throttle closes
	spec.quickshifter = true
	var held := ECU.new()
	held.trigger_quickshifter(spec)
	var with_flat := held.update(0.001, 6000.0, 1.0, true, spec)
	check(is_equal_approx(with_flat, spec.flat_shift_throttle), "flat shift holds the throttle through the cut, got %.2f" % with_flat)
	spec.quickshifter_flat_shift = false
	var closed := ECU.new()
	closed.trigger_quickshifter(spec)
	var without := closed.update(0.001, 6000.0, 1.0, true, spec)
	check(is_equal_approx(without, 0.0), "with flat shift off the throttle closes through the cut, got %.2f" % without)

	print("panel_categories_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(1 if _fails > 0 else 0)


func _pick(panel: ControlPanel, id: String) -> void:
	panel._on_preset_selected(panel._preset_ids.find(id))
