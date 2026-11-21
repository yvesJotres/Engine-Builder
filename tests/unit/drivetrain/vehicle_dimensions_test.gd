extends SceneTree

func _init() -> void:
	await process_frame
	var published := {"honda_cbr150r": 1309.0, "honda_cbr250rr": 1390.0, "honda_cbr250rr_sp_qs": 1385.0, "honda_cbr1000rrr_sp": 1455.0, "kawasaki_zx25r": 1380.0, "kawasaki_zx25r_se": 1380.0, "yamaha_mt07": 1400.0, "yamaha_yzf_r1m": 1405.0, "ducati_panigale_v4": 1469.0, "yamaha_rd350": 1385.0, "kawasaki_ninja_150rr": 1305.0}
	for id in Presets.PRESETS:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		if published.has(id):
			assert(is_equal_approx(spec.wheelbase_mm, published[id]), id + " published wheelbase")
		if spec.vehicle_type == "car":
			var car := CarModel.new()
			root.add_child(car)
			car.build(spec, 0.0)
			assert(is_equal_approx(car.front_axle.z - car.rear_axle.z, spec.wheelbase_mm * Units.MM_TO_SCENE), id + " car wheelbase")
			car.free()
			continue
		var bike := Drivetrain.new()
		root.add_child(bike)
		bike.build(0.0, Vector3(0, 2, 0), Vector3(0, 4, 0), 0.85, false, AABB(), spec, id)
		assert(is_equal_approx(bike.front_axle.z - bike.rear_axle.z, spec.wheelbase_mm * Units.MM_TO_SCENE), id + " wheelbase")
		var front_tyre := (bike._front_wheel.get_node("Tyre") as MeshInstance3D)
		var rear_tyre := (bike._wheel_pivot.get_node("Tyre") as MeshInstance3D)
		if id in ["kawasaki_zx25r", "kawasaki_zx25r_se"]:
			for wheel in [bike._front_wheel, bike._wheel_pivot]:
				var rim: Node = wheel.get_node("Rim")
				assert(rim.get_parent() == wheel, id + " rim rotates with its wheel")
				for i in BikeRim.SPOKES:
					for branch in [-1, 1]:
						assert(rim.has_node("RimSpoke%d_%d" % [i, branch]), id + " split spoke")
		var front_rim_r := (spec.front_rim_in if spec.front_rim_in > 0 else 17.0) * 25.4 * 0.5 * Units.MM_TO_SCENE
		var rear_rim_r := (spec.rear_rim_in if spec.rear_rim_in > 0 else 17.0) * 25.4 * 0.5 * Units.MM_TO_SCENE
		var front_aspect := spec.front_tire_aspect if spec.front_tire_aspect > 0 else 0.8
		var rear_aspect := spec.rear_tire_aspect if spec.rear_tire_aspect > 0 else 0.6
		var front_width := spec.front_tire_width_mm if spec.front_tire_width_mm > 0 else 100.0
		var rear_width := spec.rear_tire_width_mm if spec.rear_tire_width_mm > 0 else 130.0
		var front_outer := front_rim_r + front_width * front_aspect * Units.MM_TO_SCENE
		var rear_outer := rear_rim_r + rear_width * rear_aspect * Units.MM_TO_SCENE
		assert(is_equal_approx(front_tyre.get_meta("tyre_radius"), front_outer), id + " front tyre outer radius")
		assert(is_equal_approx(rear_tyre.get_meta("tyre_radius"), rear_outer), id + " rear tyre outer radius")
		if published.has(id):
			assert(is_equal_approx(rear_tyre.get_meta("tyre_radius") * 0.1, EngineSim.tire_radius_m(spec)), id + " physics radius")
		assert(bike._chain_x > spec.rear_tire_width_mm * Units.MM_TO_SCENE * 0.5, id + " chain clearance")
		bike.free()
	print("vehicle dimensions: PASS (%d presets; 11 sourced motorcycle values)" % Presets.PRESETS.size())
	quit()
