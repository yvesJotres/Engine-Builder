extends SceneTree

# Bound complete shafts and the moving drive in world space, including both straight runs.
var _fails := 0


func _init() -> void:
	await process_frame
	var only: Array = Array(OS.get_cmdline_user_args())
	var tested := 0
	for id in Presets.PRESETS:
		if not only.is_empty() and not only.has(id):
			continue
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		if spec.vehicle_type == "car" or spec.gear_ratios.is_empty():
			continue
		var engine := EngineModel.new()
		root.add_child(engine)
		engine.build(spec, id)
		var bounds := engine.chassis_envelope()
		var half_width := maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25)
		var bike := Drivetrain.new()
		root.add_child(bike)
		var crank := engine.crank_position()
		bike.build(Ground.Y, GearboxModel.countershaft_position(crank, spec), Vector3(0, engine.highest_y() + 0.4, 0), half_width, spec.abs_hardware(), bounds, spec, id)
		var primary_x: float = -engine.primary_gear_x() if bike._chain_x < 0.0 else engine.primary_gear_x()
		var gearbox := GearboxModel.new()
		root.add_child(gearbox)
		if GearboxModel.CASE_CONFLICTS.has(id):
			print("FAIL ", id, " assembled without its gearbox case")
			_fails += 1
		gearbox.build(crank, spec, primary_x, bike._chain_x, not GearboxModel.CASE_CONFLICTS.has(id))
		gearbox.build_shift_linkage(bike._shift_pedal.position)
		await process_frame
		var crank_gear := gearbox._primary_crank
		var clutch_gear := gearbox._primary_clutch
		var distance := crank_gear.global_position.distance_to(clutch_gear.global_position)
		var radii := float(crank_gear.get_meta("pitch_radius")) + float(clutch_gear.get_meta("pitch_radius"))
		if not is_equal_approx(distance, radii):
			print("FAIL ", id, " primary mesh")
			_fails += 1
		var selector := gearbox._selector
		for gear in range(spec.gear_ratios.size() + 1):
			gearbox.snap_selector(gear)
			if selector.engaged_gear(selector.angle) != gear:
				print("FAIL ", id, " dog engagement at ", gear)
				_fails += 1
		if not bike._belt_drive:
			var teeth := bike._front_sprocket.get_node("Teeth") as CSGPolygon3D
			var tooth_mesh: Mesh = teeth.get_meshes()[1]
			var tooth_box := teeth.global_transform * tooth_mesh.get_aabb()
			if absf(tooth_box.get_center().x - bike._chain_x) + tooth_box.size.x * 0.5 >= Drivetrain.chain_dims(spec.final_drive_chain_size).width * 0.5:
				print("FAIL ", id, " output sprocket outside roller width")
				_fails += 1
		var volumes := {}
		for label in ["Shaft", "Countershaft", "ShiftStub"]:
			var shaft := gearbox.find_child(label, true, false) as MeshInstance3D
			volumes[label] = shaft.global_transform * shaft.get_aabb()
		var front := bike._front_pivot.global_position
		var radius := Drivetrain.drive_sweep(spec)
		var stub: AABB = volumes.ShiftStub
		var rear := bike.rear_axle.z - bike._rear_radius - Drivetrain.PLATE_END_RADIUS
		var half_drive := 0.12 if bike._belt_drive else maxf(0.10, Drivetrain.PIN_HALF)
		if stub.position.x <= bike._chain_x + half_drive and stub.end.x >= bike._chain_x - half_drive:
			if stub.end.y >= front.y - radius and stub.position.y <= front.y + radius: # a stacked gearbox carries it above the chain
				print("FAIL ", id, " shift spindle crosses lower chain wrap")
				_fails += 1
			if not bike._belt_drive:
				# Test every position through a pitch without GPU MultiMesh readback.
				# The wrap bound above also covers the chord between successive rollers.
				var axis := Vector2(stub.get_center().y, stub.get_center().z)
				var clearance := INF
				for i in range(1, bike._path.size()):
					var point := Geometry2D.get_closest_point_to_segment(axis, bike._path[i - 1], bike._path[i])
					clearance = minf(clearance, axis.distance_to(point) - stub.size.y * 0.5 - Drivetrain.PLATE_END_RADIUS)
				if not is_finite(clearance) or clearance <= 0.0:
					print("FAIL ", id, " spindle to chain gap ", clearance)
					_fails += 1
		volumes["FinalDrive"] = AABB(Vector3(bike._chain_x - half_drive, front.y - 5.0, rear),
			Vector3(half_drive * 2.0, 10.0, front.z + radius - rear))
		for part in ["CrankcaseCover", "AlternatorCover"]:
			var shell := engine.get_node(part) as MeshInstance3D
			var faces := shell.global_transform * shell.mesh.get_faces()
			for label in volumes:
				var box: AABB = volumes[label]
				for j in range(0, faces.size(), 3):
					if TriBox.intersects(faces[j], faces[j + 1], faces[j + 2], box.get_center(), box.size * 0.5):
						print("FAIL ", id, " ", label, " vs ", part, " ", faces[j])
						_fails += 1
						break
		tested += 1
		for node in [engine, bike, gearbox]:
			node.free()
	print("Transmission casting ", tested, " presets, ", _fails, " conflicts")
	quit(1 if _fails or not tested else 0)
