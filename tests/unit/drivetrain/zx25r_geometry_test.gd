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
		_check_bodywork(bike, id == "kawasaki_zx25r_se")
		var brake_arm := bike.get_node("Chassis/Swingarm-1") as MeshInstance3D
		var chain_arm := bike.get_node("Chassis/Swingarm1") as MeshInstance3D
		assert(brake_arm.get_aabb().end.y - chain_arm.get_aabb().end.y > 0.55)
		assert(bike._front_teeth == 14 and bike._rear_teeth == 48)
		assert(is_equal_approx(Sprocket.ROLLER_RADIUS, Drivetrain.ROLLER_RADIUS))
		assert(bike._chain_links == 114 and bike._link_points.size() == 114)
		assert(bike._chain_x > 0.0)
		_check_rear_covers(bike)
		var rotor := bike._front_wheel.get_node("BrakeRotor") as MeshInstance3D
		assert(rotor.position.x < 0.0 and is_equal_approx(rotor.get_aabb().size.y, 3.10))
		assert(not bike._front_wheel.has_node("BrakeRotorLeft"))
		assert((bike._wheel_pivot.get_node("BrakeRotor") as Node3D).position.x < 0.0)
		var brakes := bike.get_node("BrakeHardware")
		assert(not brakes.has_node("FrontCaliperLeft"))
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


func _check_rear_covers(bike: Drivetrain) -> void:
	for part: String in ["SwingarmHugger", "SwingarmChainGuard"]:
		var cover := bike.get_node("Chassis/" + part) as MeshInstance3D
		var faces := cover.mesh.get_faces()
		assert(not faces.is_empty())
		# Sample faces as well as vertices. The circular tyre envelope and the
		# full chain path keep this independent of wheel and chain phase.
		for i in range(0, faces.size(), 3):
			for u in 5:
				for v in 5 - u:
					var local := faces[i] + (faces[i + 1] - faces[i]) * (u / 4.0) + (faces[i + 2] - faces[i]) * (v / 4.0)
					var point := bike.to_local(cover.to_global(local))
					var from_axle := point - bike.rear_axle
					if absf(from_axle.x) <= bike._rear_half:
						assert(Vector2(from_axle.y, from_axle.z).length() > bike._rear_tire_radius + 0.10)
					if absf(point.x - bike._chain_x) <= float(bike._dims.pin_half):
						var chain_plane := Vector2(point.y, point.z)
						for j in range(1, bike._path.size()):
							var nearest := Geometry2D.get_closest_point_to_segment(chain_plane, bike._path[j - 1], bike._path[j])
							assert(nearest.distance_to(chain_plane) > float(bike._dims.end_r) + 0.04)


func _check_bodywork(bike: Drivetrain, se: bool) -> void:
	var body := bike.bodywork
	assert(body != null and body.get_parent() == bike.get_node("Chassis"))
	assert(body.position.is_equal_approx(bike.front_axle))
	assert(body.has_node("TailCowlPillion" if se else "PillionSeat"))
	assert(not bike.get_node("Chassis").has_node("Seat"))
	assert(not bike.get_node("Chassis").has_node("FrontFender"))
	for part: String in ["MainCowlingLeft", "MainCowlingRight", "LowerCowlingLeft",
			"LowerCowlingRight", "HeadlightLensLeft", "HeadlightLensRight", "Windscreen", "RiderSeat", "Taillight"]:
		var panel := body.get_node(part) as MeshInstance3D
		assert(panel.mesh.get_faces().size() >= 3)
	var seat := body.get_node("RiderSeat") as MeshInstance3D
	var seat_top_mm := (bike.front_axle.y + seat.get_aabb().end.y - Ground.Y) / Units.MM_TO_SCENE
	assert(seat_top_mm > 785.0 and seat_top_mm < 835.0)
	# Check all triangle interiors against the concentric tyre envelope. The
	# wheel rotates through this same envelope at every phase.
	var fender := body.get_node("FrontFender") as MeshInstance3D
	var faces := fender.mesh.get_faces()
	for i in range(0, faces.size(), 3):
		for u in 5:
			for v in 5 - u:
				var point := faces[i] + (faces[i + 1] - faces[i]) * (u / 4.0) + (faces[i + 2] - faces[i]) * (v / 4.0)
				assert(Vector2(point.y, point.z).length() > bike._front_tire_radius + 0.12)
