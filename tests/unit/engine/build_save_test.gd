extends SceneTree


func _init() -> void:
	var panel := ControlPanel.new()
	panel.builds_path = "user://build_save_test.cfg"
	root.add_child(panel)
	await process_frame
	panel._build_name.text = "Test build"
	panel._controls["bore"].value = 65.0
	panel._controls["flywheel_width"].value = 45.0
	panel._controls["flywheel_holes"].value = 7.0
	panel._controls["boost_ratio"].value = 1.37
	panel._controls["compressor_battery"].value = 55.0
	panel.compression_ratio = 12.3
	panel._vehicle_settings = {"vehicle_type": "car", "wheelbase_mm": 2500.0, "runner_bore_mm": 41.0, "wall_heat_capacity_j_k": 1000.0, "coolant_heat_capacity_j_k": 2000.0, "wall_coolant_conductance_w_k": 100.0, "radiator_conductance_w_k": 10.0}
	var oil := {"oil_pressure_enabled": true, "oil_pump_ratio": 0.5, "oil_pump_displacement_m3_rev": 0.000001, "oil_pump_efficiency": 0.9, "oil_viscosity_pa_s": 0.1, "oil_viscosity_min_c": 90.0, "oil_viscosity_max_c": 110.0, "oil_gallery_conductance_m3_s_pa": 0.000000001, "oil_relief_pressure_pa": 100000.0, "oil_relief_conductance_m3_s_pa": 0.000000002}
	panel._vehicle_settings.merge(oil)
	for key in ["qs_enabled", "launch_control", "qs_down"]:
		panel._controls[key].select(0 if key == "qs_down" else 1)
	panel._controls["qs_min_rpm"].value = 6000.0
	panel._controls["runner_bore_mm"].value = 38.0
	panel._controls["throttle_bore_mm"].value = 46.0
	PanelBuilds.write_build(panel, "Test build")
	for key in ["qs_enabled", "launch_control", "qs_down"]:
		panel._controls[key].select(1 if key == "qs_down" else 0)
	panel._controls["qs_min_rpm"].value = 2000.0
	panel._controls["bore"].value = 50.0
	panel._controls["flywheel_width"].value = 20.0
	panel._controls["flywheel_holes"].value = 3.0
	panel._controls["boost_ratio"].value = 1.0
	panel._controls["compressor_battery"].value = 10.0
	panel.compression_ratio = 9.0
	panel._vehicle_settings = {}
	panel._load_build()
	var spec := EngineSpec.new()
	panel.apply_to(spec)
	var ok := is_equal_approx(spec.bore_mm, 65.0) and is_equal_approx(spec.compression_ratio, 12.3)
	ok = ok and is_equal_approx(spec.max_boost_ratio, 1.37) and is_equal_approx(spec.compressor_battery_wh, 55.0)
	ok = ok and spec.vehicle_type == "car" and is_equal_approx(spec.wheelbase_mm, 2500.0)
	ok = ok and is_equal_approx(spec.runner_bore_mm, 38.0) and is_equal_approx(spec.throttle_bore_mm, 46.0)
	var old_build := ConfigFile.new()
	ok = (old_build.load(panel.builds_path) == OK) and ok
	var old_controls: Dictionary = old_build.get_value("Test build", "controls", {})
	old_controls.erase("runner_bore_mm")
	old_controls.erase("throttle_bore_mm")
	old_controls["intake_display"] = "Stock"
	old_build.set_value("Test build", "controls", old_controls)
	ok = (old_build.save(panel.builds_path) == OK) and ok
	panel._load_build()
	panel.apply_to(spec)
	ok = ok and is_equal_approx(spec.runner_bore_mm, 41.0) and spec.intake_display == "stock"
	ok = ok and spec.flywheel_width_mm == 45.0 and spec.flywheel_holes == 7.0
	ok = ok and spec.wall_heat_capacity_j_k == 1000.0 and spec.coolant_heat_capacity_j_k == 2000.0
	ok = ok and spec.wall_coolant_conductance_w_k == 100.0 and spec.radiator_conductance_w_k == 10.0
	ok = ok and spec.quickshifter and spec.launch_control and not spec.quickshifter_down and spec.quickshifter_min_rpm == 6000.0
	for key in oil:
		ok = ok and spec.get(key) == oil[key]
	panel._vehicle_settings = {}
	panel.apply_to(spec)
	ok = ok and spec.wall_heat_capacity_j_k == 0.0 and spec.coolant_heat_capacity_j_k == 0.0
	ok = ok and not spec.oil_pressure_enabled and spec.oil_pump_ratio == 0.0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(panel.builds_path))
	panel.free()
	print("PASS build save and load" if ok else "FAIL build save and load")
	quit(0 if ok else 1)
