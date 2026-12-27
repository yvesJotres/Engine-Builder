extends SceneTree

# The generic radiator: on every liquid-cooled bike without its own, and clear of the engine, exhaust, frame, wheels and tank.
# Run: godot --headless --path . -s tests/unit/drivetrain/radiator_test.gd

const CoolingGeneric := preload("res://scripts/model/bike/parts/cooling_generic.gd")
const ExhaustMounts := preload("res://scripts/model/pipe/exhaust_mounts.gd")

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
	var exhaust := Exhaust.new()
	exhaust.name = "Exhaust"
	root.add_child(exhaust)
	exhaust.build(layout, null)
	await process_frame

	# the rest of what main.gd puts round the radiator
	var clutch := Clutch.new()
	clutch.name = "Clutch"
	root.add_child(clutch)
	var primary_x: float = -model.primary_gear_x() if dt._chain_x < 0.0 else model.primary_gear_x()
	clutch.build(model.crank_position(), spec, primary_x)
	BikeControlLines.build(dt, model, clutch, bounds, spec)
	var gearbox := GearboxModel.new()
	gearbox.name = "Gearbox"
	root.add_child(gearbox)
	gearbox.build(model.crank_position(), spec, primary_x, dt._chain_x, not GearboxModel.CASE_CONFLICTS.has(id))
	for m in gearbox.get_method_list(): # takes the pedal or its position, depending on the linkage in the tree
		if m.name == "build_shift_linkage":
			gearbox.callv(m.name, [dt._shift_pedal if m.args[0].type == TYPE_OBJECT else dt._shift_pedal.position])
	ExhaustMounts.attach(exhaust, layout, dt, id)
	CoolingGeneric.build(dt, model, exhaust, spec, id)
	var radiator := dt.get_node_or_null("Radiator") as Node3D
	check((radiator != null) == CoolingGeneric.wanted(spec, id), "%s: radiator presence" % id)
	if radiator != null:
		dt.remove_child(radiator) # scan it as its own assembly, or the frame and wheel would be skipped
		root.add_child(radiator)
		radiator.global_position = model.crank_position()
		await process_frame
		for pair in ClipCheck.scan([radiator, dt, exhaust, tank, model, clutch, gearbox])["pairs"]:
			if str(pair.a).begins_with("Radiator") or str(pair.b).begins_with("Radiator"):
				check(false, "%s %.2f mm: %s inside %s" % [id, float(pair.worst) * 100.0, pair.a, pair.b])
		radiator.free()
	clutch.free()
	gearbox.free()
	for node in [model, dt, exhaust, tank]:
		node.free()
