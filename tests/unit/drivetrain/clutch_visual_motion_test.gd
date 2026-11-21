extends SceneTree

func _init() -> void:
	var clutch := Clutch.new()
	root.add_child(clutch)
	clutch.build(Vector3.ZERO, EngineSpec.new(), 0.0)
	clutch.update(0.0, 1.0)
	var engaged_plate: float = clutch._pressure.position.x
	var engaged_spring: float = clutch._springs[0].scale.x
	var fixed_end: float = clutch._springs[0].position.x + 0.05 * engaged_spring
	clutch.update(0.0, 0.0)
	assert(clutch._pressure.position.x > engaged_plate)
	assert(clutch._springs[0].scale.x < engaged_spring)
	assert(is_equal_approx(clutch._springs[0].position.x + 0.05 * clutch._springs[0].scale.x, fixed_end))
	assert(is_equal_approx(clutch._release_rod.position.x, clutch._pressure.position.x))
	clutch.update(60.0, 0.5, 20.0)
	assert(is_equal_approx(rad_to_deg(clutch._basket.rotation.x), 60.0))
	assert(is_equal_approx(rad_to_deg(clutch._inner.rotation.x), 20.0))
	for side in [-1.0, 1.0]:
		var positioned := Clutch.new()
		root.add_child(positioned)
		var primary_x: float = side * 1.5
		positioned.build(Vector3.ZERO, EngineSpec.new(), primary_x)
		var boss := positioned._basket.get_node("PrimaryDriveBoss") as MeshInstance3D
		var half := (boss.mesh as CylinderMesh).height * 0.5
		var centre := positioned.position.x + boss.position.x
		var gear_x := primary_x - GearboxModel.GEAR_WIDTH * 0.5
		var out := 1.0 if primary_x >= 0.0 else -1.0 # the clutch faces away from its gear, whichever side it is on
		var basket_x := positioned.position.x + out * Clutch.BACK_WEB_U
		assert(centre - half <= minf(gear_x, basket_x))
		assert(centre + half >= maxf(gear_x, basket_x))
		positioned.free()
	print("clutch release motion: PASS")
	quit()
