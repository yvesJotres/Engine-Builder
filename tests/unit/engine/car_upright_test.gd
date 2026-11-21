extends SceneTree

# A car's engine stands upright unless something sets a lean. Every car preset has slant_deg 0; a spec made a car without a slant gets 0 (the
# default 20 is a motorcycle convention); an explicit slant is kept whichever order it is set in; a motorcycle keeps its default.
# Run: godot --headless --path . -s res://tests/unit/engine/car_upright_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	for id in Presets.PRESETS.keys():
		var s := EngineSpec.new()
		for k in Presets.PRESETS[id]:
			s.set(k, Presets.PRESETS[id][k])
		if s.vehicle_type == "car":
			check(s.slant_deg == 0.0, "%s: a car engine must be upright, slant %.1f" % [id, s.slant_deg])
	var car := EngineSpec.new()
	car.vehicle_type = "car"
	check(car.slant_deg == 0.0, "a spec made a car with no slant is upright")
	var explicit_after := EngineSpec.new()
	explicit_after.vehicle_type = "car"
	explicit_after.slant_deg = 15.0
	check(explicit_after.slant_deg == 15.0, "a slant set after the vehicle type is kept")
	var explicit_before := EngineSpec.new()
	explicit_before.slant_deg = 15.0
	explicit_before.vehicle_type = "car"
	check(explicit_before.slant_deg == 15.0, "a slant set before the vehicle type is kept")
	check(EngineSpec.new().slant_deg == 20.0, "a motorcycle keeps its default lean")
	print("car_upright_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(1 if _fails > 0 else 0)
