extends SceneTree

# The GT3 RS preset must load as a boxer six, build three throws, pair (1,4)/(2,5)/(3,6),
# and produce a four-wheel car without touching the preset JSON.

const CAR_MODEL := preload("res://scripts/model/bike/car_model.gd")

func _init() -> void:
	await process_frame
	var data: Dictionary = Presets.PRESETS.get("porsche_911_gt3_rs", {})
	var ok := not data.is_empty()
	var spec := EngineSpec.new()
	for key in data:
		spec.set(key, data[key])

	ok = ok and spec.layout == "boxer"
	ok = ok and spec.cylinders == 6
	ok = ok and spec.fire_deg.size() == 6
	ok = ok and spec.vehicle_type == "car" and spec.engine_position == "rear" and spec.drive_wheels == "rwd"
	ok = ok and spec.transmission_type == "dual_clutch" and spec.gear_ratios.size() == 7
	ok = ok and spec.crank_pin_count() == 3

	var model := EngineModel.new()
	root.add_child(model)
	model.build(spec, "porsche_911_gt3_rs")
	ok = ok and model._crank_node.throws.size() == 3
	ok = ok and is_equal_approx(model._pin_x[0], model._pin_x[3])
	ok = ok and is_equal_approx(model._pin_x[1], model._pin_x[4])
	ok = ok and is_equal_approx(model._pin_x[2], model._pin_x[5])
	ok = ok and is_equal_approx(fposmod(model._pin_phase[3] - model._pin_phase[0], 720.0), 360.0)

	var car = CAR_MODEL.new()
	root.add_child(car)
	car.build(spec, 0.0)
	ok = ok and car._wheels.size() == 4
	ok = ok and car.has_node("Body") and car.has_node("Canopy")

	print("preset keys: ", data.keys())
	print("layout: ", spec.layout, " pins: ", model._crank_node.throws.size(), " wheels: ", car._wheels.size())
	print("RESULT: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)