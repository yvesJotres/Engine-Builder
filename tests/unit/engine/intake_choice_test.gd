extends SceneTree

func _init() -> void:
	await process_frame
	var panel := ControlPanel.new()
	root.add_child(panel)
	await process_frame
	var spec := EngineSpec.new()
	panel.apply_to(spec)
	assert(spec.intake_display == "stock")
	var original_runner := spec.runner_length_m
	panel._controls["intake_display"].select(1)
	panel._controls["stack_length"].value = 90.0
	panel.apply_to(spec)
	assert(spec.intake_display == "velocity_stack")
	assert(is_equal_approx(spec.velocity_stack_length_mm, 90.0))
	assert(is_equal_approx(spec.runner_length_m, original_runner))
	var model := EngineModel.new()
	root.add_child(model)
	model.build(spec)
	assert(not model._intake_mouths.is_empty())
	var aftermarket_mouth := model._intake_mouths[0]
	spec.intake_display = "stock"
	model.build(spec)
	assert(model._intake_mouths[0].distance_to(aftermarket_mouth) > 0.5)
	_check_factory_setup(panel, model, spec)
	model.free()
	panel.free()
	print("intake_choice_test: PASS")
	quit(0)


func _check_factory_setup(panel: ControlPanel, model: EngineModel, spec: EngineSpec) -> void:
	var id := "yamaha_yzf_r1m"
	PanelPresets.select_preset(panel, panel._preset_ids.find(id), false)
	panel.apply_to(spec)
	var factory_bore := spec.throttle_bore_mm
	var factory_runner := spec.runner_bore_mm
	assert(spec.effective_ram_air_recovery() > 0.0)
	model.build(spec, id)
	assert(model.has_node("AirCleaner"))

	var setups: OptionButton = panel._intake_system
	assert(setups.item_count == 4)
	panel._load_intake_system(2)
	panel._controls["throttle_bore_mm"].value = 42.0
	panel._controls["runner_bore_mm"].value = 38.0
	panel._controls["runner_length_m"].value = 0.01
	panel.apply_to(spec)
	assert(spec.intake_display == "velocity_stack")
	assert(spec.effective_ram_air_recovery() == 0.0)
	assert(is_equal_approx(Cylinder.runner_area_of(spec), PI * pow(0.019, 2.0)))
	var air := EngineAir.new()
	air.setup(spec)
	air.pressure = EngineAir.P0 * 0.7
	air.manifold_update(0.001, 1.0, 0.0, spec)
	var narrow_flow := air.plate_inflow
	spec.throttle_bore_mm = 48.0
	air.setup(spec)
	air.pressure = EngineAir.P0 * 0.7
	air.manifold_update(0.001, 1.0, 0.0, spec)
	assert(air.plate_inflow > narrow_flow)
	panel.apply_to(spec)

	model.build(spec, id)
	assert(not model.has_node("AirCleaner"))
	var body := model.find_child("ThrottleBody0", true, false) as Node3D
	var manifold := model.find_child("IntakeManifold0", true, false) as Node3D
	assert(body.transform.basis.y.dot(manifold.transform.basis.y) > 0.99)

	panel._load_intake_system(1)
	panel.apply_to(spec)
	assert(spec.intake_display == "stock")
	assert(is_equal_approx(spec.throttle_bore_mm, factory_bore))
	assert(is_equal_approx(spec.runner_bore_mm, factory_runner))
	assert(spec.effective_ram_air_recovery() > 0.0)

	var zx := "kawasaki_zx25r_se"
	PanelPresets.select_preset(panel, panel._preset_ids.find(zx), false)
	panel.apply_to(spec)
	assert(setups.is_item_disabled(2))
	spec.intake_display = "velocity_stack"
	assert(spec.resolved_intake_display() == "stock")
	model.build(spec, zx)
	assert(model.has_node("AirCleaner") and model.has_node("Injector0"))

	PanelPresets.select_preset(panel, panel._preset_ids.find("harley_sportster_883"), false)
	panel._load_intake_system(1)
	panel.apply_to(spec)
	assert(spec.intake_display == "side_cleaner")
