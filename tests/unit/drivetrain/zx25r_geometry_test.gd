extends SceneTree


func _init() -> void:
	await process_frame
	for id in ["kawasaki_zx25r", "kawasaki_zx25r_se"]:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		var engine := EngineModel.new()
		root.add_child(engine)
		engine.build(spec)
		var crank := engine.crank_position()
		var counter := GearboxModel.countershaft_position(crank, spec)
		var bike := Drivetrain.new()
		root.add_child(bike)
		bike.build(Ground.Y, counter, Vector3(0, 4, 0), 0.85, true, engine.chassis_envelope(), spec, id)
		assert(bike._front_teeth == 14 and bike._rear_teeth == 48)
		assert(is_equal_approx(Sprocket.ROLLER_RADIUS, Drivetrain.ROLLER_RADIUS))
		assert(bike._chain_links == 114 and bike._link_points.size() == 114)
		assert(bike._chain_x > 0.0)
		var rotor := bike._front_wheel.get_node("BrakeRotor") as MeshInstance3D
		assert(rotor.position.x < 0.0 and is_equal_approx(rotor.get_aabb().size.y, 3.10))
		assert(not bike._front_wheel.has_node("BrakeRotorRight"))
		assert((bike._wheel_pivot.get_node("BrakeRotor") as Node3D).position.x < 0.0)
		var brakes := bike.get_node("BrakeHardware")
		assert(not brakes.has_node("FrontCaliperRight"))
		assert((brakes.get_node("FrontCaliper") as Node3D).position.x < 0.0)
		assert((brakes.get_node("RearCaliper") as Node3D).position.x < 0.0)
		assert((brakes.get_node("FrontABSSensor") as Node3D).position.x < rotor.position.x)
		assert(bike._rear_axle_span > absf(bike._chain_x) + Drivetrain.CHAIN_OUTER_FACE)
		assert(bike._shift_pedal.position.x > 0.0 and bike._brake_pedal.position.x < 0.0)
		var gearbox := GearboxModel.new()
		root.add_child(gearbox)
		var primary_x := engine.primary_gear_x()
		gearbox.build(crank, spec, primary_x, bike._chain_x)
		assert(GearboxModel.primary_teeth(spec) == Vector2i(30, 87))
		var gears: Array = []
		for child in gearbox.get_children():
			if child.has_meta("teeth"):
				gears.append(child)
		assert(gears.size() == 14)
		for gear_index in 6:
			var input: Node3D = gears[2 + gear_index * 2]
			var output: Node3D = gears[3 + gear_index * 2]
			assert(input.get_meta("teeth") == spec.gearbox_main_tooth_counts[gear_index])
			assert(output.get_meta("teeth") == spec.gearbox_counter_tooth_counts[gear_index])
			assert(absf(float(output.get_meta("teeth")) / float(input.get_meta("teeth")) - float(spec.gear_ratios[gear_index])) < 0.001)
			assert(is_equal_approx(float(input.get_meta("pitch_radius")) + float(output.get_meta("pitch_radius")), input.position.distance_to(output.position)))
		var shaft := gearbox.get_node("Countershaft") as MeshInstance3D
		var half_length := (shaft.mesh as CylinderMesh).height * 0.5
		assert(shaft.position.x + half_length >= bike._chain_x)
		assert(is_equal_approx(shaft.position.z, GearboxModel.countershaft_position(crank, spec).z))
		assert(is_equal_approx(shaft.position.z, bike._front_pivot.position.z))
		assert(is_equal_approx(shaft.position.y, bike._front_pivot.position.y))
		assert(is_equal_approx(bike._front_pivot.position.x, bike._rear_sprocket.position.x))
		var clutch := Clutch.new()
		root.add_child(clutch)
		clutch.build(crank, spec, primary_x)
		assert(clutch.position.x < 0.0)
		clutch.free()
		gearbox.free()
		bike.update(0.0, 60.0, 0.1)
		bike.free()
		engine.free()
	print("ZX-25R geometry: PASS")
	quit()
