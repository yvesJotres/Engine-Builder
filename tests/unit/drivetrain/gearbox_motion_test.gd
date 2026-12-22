extends SceneTree


func _init() -> void:
	await process_frame
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["kawasaki_zx25r"]:
		spec.set(key, Presets.PRESETS["kawasaki_zx25r"][key])
	var gearbox := GearboxModel.new()
	root.add_child(gearbox)
	gearbox.build(Vector3.ZERO, spec, -1.0)
	gearbox.advance_transmission(10.0, 0.001, 1, 48.0 / 14.0)
	assert(is_zero_approx(gearbox._mainshaft_angle), "Dogs still clear during initial drum travel")
	for selected in range(1, 7):
		gearbox.snap_selector(selected)
		assert(gearbox._selector.engaged_gear(gearbox._selector.angle) == selected)
		var before_main := gearbox._mainshaft_angle
		var before_counter := gearbox._countershaft_angle
		var pair: Dictionary = gearbox._gear_pairs[selected - 1]
		var before_output: float = pair.output_angle
		var before_input: float = pair.input_angle
		gearbox.advance_transmission(10.0, 0.01, selected, 48.0 / 14.0)
		var counter_delta := fposmod(gearbox._countershaft_angle - before_counter, 360.0)
		var main_delta := fposmod(before_main - gearbox._mainshaft_angle, 360.0)
		var output_delta := fposmod(float(pair.output_angle) - before_output, 360.0)
		var input_delta := fposmod(before_input - float(pair.input_angle), 360.0)
		assert(absf(main_delta - counter_delta * float(pair.ratio)) < 0.001)
		assert(absf(output_delta - counter_delta) < 0.001)
		assert(absf(input_delta - main_delta) < 0.001)
	var stationary_main := gearbox._mainshaft_angle
	var input_fixed: Dictionary = gearbox._gear_pairs[0]
	# Fifth rides on the splined output shaft and slides between first and third.
	var output_fixed: Dictionary = gearbox._gear_pairs[4]
	var loose_output: float = input_fixed.output_angle
	var loose_input: float = output_fixed.input_angle
	gearbox.snap_selector(0)
	gearbox.advance_transmission(-10.0, 0.01, 0, 48.0 / 14.0)
	assert(is_equal_approx(gearbox._mainshaft_angle, stationary_main))
	assert(is_equal_approx(input_fixed.output_angle, loose_output))
	assert(not is_equal_approx(output_fixed.input_angle, loose_input))
	assert(is_equal_approx(output_fixed.output_angle, gearbox._countershaft_angle))
	gearbox.advance_transmission(0.0, 0.01, 0, 48.0 / 14.0, 100.0, -1.0)
	assert(absf(fposmod(stationary_main - gearbox._mainshaft_angle, 360.0) - 6.0) < 0.001)
	gearbox.free()
	print("gearbox motion: PASS")
	quit()
