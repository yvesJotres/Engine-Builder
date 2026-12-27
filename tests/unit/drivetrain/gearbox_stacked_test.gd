extends SceneTree

# The 2015 YZF-R1M's gearbox: clutch above the output shaft, selector above both. Measurements: docs/engine_block_references.md.
# Every other preset keeps its shafts level behind the crank.

var _failed := false


func check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		printerr("FAIL: " + message)


func _init() -> void:
	for id: String in Presets.PRESETS:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		var main := GearboxModel.yz(GearboxModel.mainshaft_position(Vector3.ZERO, spec))
		var output := GearboxModel.yz(GearboxModel.countershaft_position(Vector3.ZERO, spec))
		if id != "yamaha_yzf_r1m":
			check(not GearboxModel.stacked(spec) and is_equal_approx(main.x, output.x) and is_equal_approx(main.y - output.y, GearboxModel.SHAFT_GAP), "%s: shafts moved" % id)
			continue
		check(main.is_equal_approx(Vector2(0.84, -1.21)) and output.is_equal_approx(Vector2(0.20, -1.50)), "R1M shafts at %s and %s" % [main, output])
		check(is_equal_approx(GearboxModel.shaft_gap(spec), main.distance_to(output)), "gear pairs do not mesh across the drawn shaft gap")
		var drum := GearboxModel.Selector.drum_yz(main, output)
		var spindle := GearboxModel.Linkage.spindle_yz(main, output, Drivetrain.drive_sweep(spec))
		check(spindle.x > drum.x and drum.x > main.x, "selector is not above the shafts: spindle %s, drum %s" % [spindle, drum])
		check(drum.distance_to(main) > GearboxModel.main_tip_radius(spec) + GearboxModel.DRUM_RADIUS, "shift drum runs into the mainshaft gears: %.3f apart, needs %.3f" % [drum.distance_to(main), GearboxModel.main_tip_radius(spec) + GearboxModel.DRUM_RADIUS])
		check(drum.distance_to(output) > GearboxModel.counter_tip_radius(spec) + GearboxModel.DRUM_RADIUS, "shift drum runs into the output gears")
	print("gearbox_stacked_test: %s" % ("FAILED" if _failed else "passed"))
	quit(1 if _failed else 0)
