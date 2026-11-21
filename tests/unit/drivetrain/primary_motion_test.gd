extends SceneTree


func _init() -> void:
	await process_frame
	var spec := EngineSpec.new()
	spec.primary_crank_teeth = 30
	spec.primary_ratio = 2.9
	var gearbox := GearboxModel.new()
	root.add_child(gearbox)
	gearbox.build(Vector3.ZERO, spec, -1.0)
	var clutch := Clutch.new()
	root.add_child(clutch)
	clutch.build(Vector3.ZERO, spec, -1.0)
	var angle := gearbox.advance_primary(60.0, 1.0, spec.primary_ratio)
	clutch.update(angle, 1.0)
	assert(absf(angle - 360.0 / 2.9) < 0.001)
	assert(absf(rad_to_deg(clutch._basket.rotation.x) - angle) < 0.001)
	assert(absf(gearbox._primary_crank_angle) < 0.001)
	assert(is_equal_approx(gearbox.advance_primary(60.0, 0.0, spec.primary_ratio), angle))
	gearbox.synchronize_primary(370.0, spec.primary_ratio, 1.0)
	assert(absf(gearbox._primary_crank_angle - 10.0) < 0.001)
	assert(absf(gearbox._primary_clutch_angle - fposmod(-370.0 / 2.9, 360.0)) < 0.001)
	clutch.free()
	gearbox.free()
	print("primary motion: PASS")
	quit()
