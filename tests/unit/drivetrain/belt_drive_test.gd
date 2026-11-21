extends SceneTree


func _init() -> void:
	await process_frame
	var spec := EngineSpec.new()
	spec.final_drive_style = "belt"
	spec.final_drive = 2.5
	var bike := Drivetrain.new()
	root.add_child(bike)
	bike.build(0.0, Vector3(0, 2, 0), Vector3(0, 4, 0), 0.85, false, AABB(), spec)
	assert(bike.has_node("FinalDriveBelt"))
	assert(bike.has_node("FrontSprocketPivot/Pulley"))
	assert(bike.has_node("RearWheel/Pulley"))
	assert(not bike.has_node("ChainRollers"))
	bike.update(0.0, 60.0, 359.0 / 360.0)
	assert(not is_zero_approx(bike._wheel_pivot.rotation.x))
	assert(not is_zero_approx(bike._front_pivot.rotation.x))
	var before: float = bike._front_angle
	bike.update(0.0, 60.0, 2.0 / 360.0)
	assert(absf(fposmod(bike._front_angle - before, 360.0) - 5.0) < 0.001)
	assert(is_equal_approx(float(bike._rear_teeth) / bike._front_teeth, spec.final_drive))
	bike.free()
	print("belt drive: PASS")
	quit()
