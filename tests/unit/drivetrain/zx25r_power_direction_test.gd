extends SceneTree


func _init() -> void:
	await process_frame
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["kawasaki_zx25r"]:
		spec.set(key, Presets.PRESETS["kawasaki_zx25r"][key])
	var engine := EngineModel.new()
	root.add_child(engine)
	engine.build(spec, "kawasaki_zx25r")
	for angle in [0.0, 90.0, 180.0, 270.0, 719.0]:
		engine.update_crank(angle)
		for i in 4:
			var pin := engine.to_local(engine._crank_node.crank_pins[i].global_position)
			var rod_end := engine.to_local(engine._rod_bigs[i].global_position)
			assert(pin.distance_to(rod_end) < 0.001)
	assert(engine._rotation_direction == 1.0)
	var gearbox := GearboxModel.new()
	root.add_child(gearbox)
	gearbox.build(engine.crank_position(), spec, engine.primary_gear_x())
	var wheel_rpm := 10.0
	var counter_rpm := wheel_rpm * 48.0 / 14.0
	var input_rpm := counter_rpm * 41.0 / 14.0
	gearbox.advance_primary(input_rpm * 2.9, 0.01, 2.9, engine._rotation_direction)
	gearbox.snap_selector(1)
	gearbox.advance_transmission(wheel_rpm, 0.01, 1, 48.0 / 14.0)
	var angular_difference := fposmod(gearbox._primary_clutch_angle - gearbox._mainshaft_angle + 180.0, 360.0) - 180.0
	assert(absf(angular_difference) < 0.001)
	gearbox.free()
	engine.free()
	print("ZX-25R power direction: PASS")
	quit()
