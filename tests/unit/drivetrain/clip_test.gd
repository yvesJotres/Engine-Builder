extends SceneTree

# No part of the bike may pass through a part of another assembly. Every mesh is sampled at its vertices and tested against
# the solid each other assembly's parts are drawn with; parts inside one assembly are skipped, because a piston sits in
# its bore and a flame fills its chamber by design.
#
# Scan the actual preset-specific engine, including the exhaust flanges and fasteners.
# Each preset must clear the other assemblies without an exception list.
# Run: godot --headless --path . -s tests/unit/drivetrain/clip_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	var tested := 0
	for id in Presets.PRESETS:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		if spec.vehicle_type == "car" or spec.gear_ratios.is_empty():
			continue
		await _check_preset(spec, id)
		tested += 1
	check(tested > 0, "no motorcycle presets scanned")
	print("RESULT: %s (%d presets)" % ["PASS" if _fails == 0 else "FAIL", tested])
	quit(0 if _fails == 0 else 1)


func _check_preset(spec: EngineSpec, id: String) -> void:
	var model := EngineModel.new()
	model.name = "Engine"
	root.add_child(model)
	model.build(spec, id)
	var tank := FuelTankModel.new()
	tank.name = "Tank"
	root.add_child(tank)
	tank.set_capacity(spec.fuel_capacity_l) # as main does
	tank.place(model.highest_y() + 0.4, (model.crank_position().z + model.throttle_position().z) * 0.5, spec.tank_back_mm)
	tank.fit_zx25r(model.intake_envelope()) # as main does after placing it
	var bounds: AABB = model.chassis_envelope()
	if id == EngineModel.EngineR1M.PRESET: # as main does: the R1M shell is shaped about the swingarm pivot
		tank.fit_r1m(BikeChassis.swingarm_pivot(GearboxModel.countershaft_position(model.crank_position(), spec), bounds, Vector3(0.0, spec.pivot_rise_mm, -spec.pivot_back_mm) * Units.MM_TO_SCENE))
	var half_width := maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25)
	var dt := Drivetrain.new()
	dt.name = "Bike"
	root.add_child(dt)
	dt.airbox = model.intake_envelope()
	dt.tank_box = preload("res://scripts/model/bike/seat.gd").tank_box(tank)
	dt.tank_paint = preload("res://scripts/model/bike/seat.gd").tank_paint(tank)
	dt.engine_boxes = preload("res://scripts/model/bike/frames.gd").engine_boxes(model)
	dt.build(Ground.Y, GearboxModel.countershaft_position(model.crank_position(), spec), tank.outlet_position(),
		half_width, spec.abs_hardware(), bounds, spec, id)
	var layout := ExhaustLayout.build(spec, model.exhaust_ports(), model.crank_position(), Ground.Y, dt.rear_axle, model.exhaust_port_directions(), dt._rear_axle_span)
	layout.r1_factory_mounts = layout.r1 and layout.r1_box and Presets.oe_parts(id).get("exhaust_factory_mounts", false) and spec.muffler_style in ["stock", "r1m"] # as main does
	var exhaust := Exhaust.new()
	exhaust.name = "Exhaust"
	root.add_child(exhaust)
	exhaust.build(layout, null)
	await process_frame

	var result := ClipCheck.scan([model, dt, exhaust, tank])
	var pairs: Array = result["pairs"]
	for pair in pairs:
		print("FAIL %s: %.2f mm: %s inside %s (%d vertices)" % [id, float(pair.worst) * 100.0,
			pair.a, pair.b, int(pair.count)])
	check(pairs.is_empty(), "%s: unexpected contact between assemblies" % id)
	check(int(result.checked) > 50000, "%s: insufficient mesh samples" % id)
	print("%s: %d samples, %d clipped pairs" % [id, int(result.checked), pairs.size()])
	for node in [model, dt, exhaust, tank]:
		node.free()
