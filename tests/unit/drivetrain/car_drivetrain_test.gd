extends SceneTree

# A car's driveline, built as the game builds it (engine, then CarModel around it, then the exhaust), for every preset marked as a
# car: each shaft and housing meets the next from the crank to the wheel hubs; the engine sits between the axles (a front engine
# ahead of the middle of the car, a mid engine behind it); no exhaust pipe passes through the driveline or a tyre; the shafts turn
# at the wheel speed or the final drive ratio times it; and each tyre's size (rim plus sidewall) gives the wheel radius the
# simulation uses.
# Exits 1 on any failure. Run: godot --headless --path . -s res://tests/unit/drivetrain/car_drivetrain_test.gd
# Optional: "-- <preset> ..." limits it to those presets.

const TOUCH := 0.12 # scene units, how far apart two ends may be and still count as joined
const RADIUS_TOL := 0.02 # tyre outer radius against the wheel radius the sim uses

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _ends(drive: CarDrivetrain, part: String) -> Array:
	return drive.ends.get(part, [Vector3(INF, INF, INF), Vector3(INF, INF, INF)])


func _joined(a: Vector3, b: Vector3) -> bool:
	return a.distance_to(b) <= TOUCH


func _init() -> void:
	await process_frame
	var only: Array = Array(OS.get_cmdline_user_args())
	var tested := 0
	for id in Presets.PRESETS:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		if spec.vehicle_type != "car" or (not only.is_empty() and not only.has(id)):
			continue
		var engine := EngineModel.new()
		root.add_child(engine)
		engine.build(spec, id)
		var car := CarModel.new()
		root.add_child(car)
		car.build(spec, Ground.Y, engine)
		var layout := ExhaustLayout.build(spec, engine.exhaust_ports(), engine.crank_position(), Ground.Y, car.rear_axle, engine.exhaust_port_directions(), 0.0, car)
		_check_exhaust_joints(id, spec, car, layout)
		var flow := ExhaustClearance.flow_report(layout)
		check(flow.tangles.is_empty(), "%s: exhaust pipes do not intersect (%s)" % [id, flow.tangles])
		var without_cat := spec.duplicate() as EngineSpec
		without_cat.catalytic_converter = false
		var deleted := CarExhaust.build(without_cat, engine.exhaust_ports(), engine.exhaust_port_directions(), car)
		_check_exhaust_joints(id + " catalyst delete", without_cat, car, deleted)
		var exhaust := Exhaust.new()
		root.add_child(exhaust)
		exhaust.build(layout, null)
		await process_frame
		await process_frame
		var drive := car.drivetrain
		check(drive != null, "%s: the car has a drivetrain" % id)
		if drive == null:
			continue
		var env := engine.chassis_envelope()
		var z_r := car.engine_z + env.position.x
		var z_f := car.engine_z + env.end.x

		# the engine sits where the preset says: a front engine between the axles ahead of the middle, a mid engine behind it
		var middle := (car.rear_axle.z + car.front_axle.z) * 0.5
		check(z_r > car.rear_axle.z - 0.01 or spec.engine_position == "rear", "%s: the engine's rear face (z %.1f) is ahead of the rear axle (z %.1f)" % [id, z_r, car.rear_axle.z])
		check(z_f < car.front_axle.z, "%s: the engine's front face (z %.1f) is behind the front axle (z %.1f)" % [id, z_f, car.front_axle.z])
		if spec.engine_position == "front":
			check(car.engine_z > middle, "%s: a front engine is ahead of the middle of the car" % id)
		elif spec.engine_position == "mid":
			check(car.engine_z < middle, "%s: a mid engine is behind the middle of the car" % id)
		# the car is turned about the engine, so the crank is where the sound and the exhaust expect it
		check(car.world_point(Vector3(0.0, engine.crank_position().y, car.engine_z)).distance_to(Vector3(0.0, engine.crank_position().y, env.get_center().z)) < 0.01, "%s: the car's engine point is the engine's centre" % id)

		# the chain from the crank: bellhousing on the engine, case on the bellhousing
		var bell := _ends(drive, "bellhousing")
		var gcase := _ends(drive, "gearbox_case")
		check(absf(bell[0].z - z_r) <= TOUCH, "%s: the bellhousing meets the engine's rear face" % id)
		check(_joined(bell[1], gcase[0]), "%s: the gearbox case meets the bellhousing" % id)
		var diff := _ends(drive, "rear_differential")
		var diff_centre: Vector3 = (diff[0] + diff[1]) * 0.5
		if spec.engine_position == "front":
			var pinion := _ends(drive, "rear_pinion")
			var prop := _ends(drive, "Propshaft")
			var out: Vector3 = gcase[1]
			if spec.drive_wheels == "awd":
				var transfer := _ends(drive, "transfer_case")
				check(_joined(transfer[0], gcase[1]), "%s: the transfer case meets the gearbox case" % id)
				out = transfer[1]
			check(_joined(prop[0], out), "%s: the propshaft leaves the gearbox (or transfer case) end" % id)
			check(_joined(prop[1], pinion[1]), "%s: the propshaft reaches the rear pinion" % id)
			check(_joined(pinion[0], diff_centre), "%s: the rear pinion meets the differential" % id)
		else:
			check(_joined(Vector3(0.0, diff_centre.y, gcase[1].z), Vector3(0.0, diff_centre.y, diff_centre.z)), "%s: the transaxle case reaches the rear differential (z %.1f against %.1f)" % [id, gcase[1].z, diff_centre.z])
		if spec.drive_wheels == "awd":
			var link := _ends(drive, "front_link")
			var shaft := _ends(drive, "FrontShaft")
			var front_pinion := _ends(drive, "front_pinion")
			var front_diff := _ends(drive, "front_differential")
			check(_joined(link[1], shaft[0]), "%s: the front link meets the front shaft" % id)
			check(_joined(shaft[1], front_pinion[1]), "%s: the front shaft reaches the front pinion" % id)
			check(_joined(front_pinion[0], (front_diff[0] + front_diff[1]) * 0.5), "%s: the front pinion meets the front differential" % id)
			check(link[0].x < 0.01 and link[0].x > -0.01, "%s: the front link starts on the car's centre line, in the gearbox" % id)

		# each wheel: a hub that ends at the wheel's centre, and for a driven wheel a half-shaft from its differential to
		# the hub. The stem is built here independently of CarDrivetrain._driver_tag: each tagged part must then sit on
		# the side its name claims (world -x = the driver's RIGHT), so inverting the tag anywhere turns this loop red.
		for info in car._wheel_info:
			var stem: String = ("Front" if info.front else "Rear") + ("Right" if info.side < 0 else "Left")
			check(stem.ends_with("Right") == (info.centre.x < 0.0), "%s: the %s part sits on the driver's side its name claims (x %.2f)" % [id, stem, info.centre.x])
			var hub := _ends(drive, stem + "_hub")
			check(_joined(hub[1], info.centre), "%s: the %s hub reaches the wheel's centre" % [id, stem])
			var half := _ends(drive, stem + "Halfshaft")
			var driven: bool = (not info.front) or spec.drive_wheels != "rwd"
			if driven:
				check(_joined(half[1], hub[0]), "%s: the %s half-shaft meets its hub" % [id, stem])
				var d := _ends(drive, "front_differential" if info.front else "rear_differential")
				var inner_end: Vector3 = d[1] if info.side > 0 else d[0]
				check(_joined(half[0], inner_end), "%s: the %s half-shaft meets its differential" % [id, stem])
			var upright := _ends(drive, stem + "_upright")
			check(absf(upright[0].x - (info.centre.x - info.side * (CarDrivetrain.DISC_IN + 0.45))) < 0.01 and upright[0].distance_to(info.centre) < CarDrivetrain.DISC_IN + 1.0, "%s: the %s upright starts at the hub" % [id, stem])
			# the tyre: rim plus sidewall is the wheel radius the sim uses
			var width_mm: float = spec.front_tire_width_mm if info.front else spec.rear_tire_width_mm
			var aspect: float = spec.front_tire_aspect if info.front else spec.rear_tire_aspect
			var rim_in: float = spec.front_rim_in if info.front else spec.rear_rim_in
			var outer := (rim_in * 25.4 * 0.5 + width_mm * aspect) * Units.MM_TO_SCENE
			check(absf(outer - info.radius) <= info.radius * RADIUS_TOL, "%s: the %s tyre's rim and sidewall give %.3f m, not the wheel radius %.3f m" % [id, stem, outer * 0.1, info.radius * 0.1])

		# the cradle: every rail and mount touches something else in it, or the engine or gearbox case
		var parts: Dictionary = {}
		for child in drive.get_children():
			if child is MeshInstance3D and str(child.name).begins_with(("Cradle")) or str(child.name).begins_with("EngineMount") or str(child.name).begins_with("GearboxMount"):
				var mi := child as MeshInstance3D
				parts[child.name] = mi.transform * mi.get_aabb()
		var engine_box := AABB(Vector3(-env.end.z, env.position.y, car.engine_z + env.position.x), Vector3(env.size.z, env.size.y, env.size.x))
		for part_name in parts:
			var box: AABB = (parts[part_name] as AABB).grow(0.06)
			var touching := box.intersects(engine_box)
			for other in parts:
				if other != part_name and box.intersects(parts[other]):
					touching = true
			check(touching, "%s: %s touches nothing" % [id, part_name])
		check(parts.size() >= 6, "%s: the cradle has its rails, cross member and mounts (%d parts)" % [id, parts.size()])

		# the shafts turn: 90 degrees at the wheel for 60 rpm over a quarter second
		car.update(60.0, 0.25)
		check(absf(drive.shaft_angle("RearRightHalfshaft") - PI * 0.5) < 0.01 or spec.drive_wheels == "fwd", "%s: a rear half-shaft turns with its wheel (%.3f rad)" % [id, drive.shaft_angle("RearRightHalfshaft")])
		if spec.engine_position == "front":
			var want := fposmod(PI * 0.5 * spec.final_drive, TAU)
			check(absf(drive.shaft_angle("Propshaft") - want) < 0.01, "%s: the propshaft turns at the final drive ratio %.2f times the wheel (%.3f rad, want %.3f)" % [id, spec.final_drive, drive.shaft_angle("Propshaft"), want])
		if spec.drive_wheels != "fwd":
			# which rear half-shaft follows the axle's index-0 speed (the world -x wheel = the DRIVER's right) is keyed
			# on the side sign, not on the Left/Right word in the name: an asymmetric axle must spin ...Right..., not ...Left...
			car.update(0.0, 0.25, Vector2(90.0, 0.0))
			var want_nx := fposmod(PI * 0.5 + deg_to_rad(90.0 * 6.0 * 0.25), TAU)
			check(absf(drive.shaft_angle("RearRightHalfshaft") - want_nx) < 0.01, "%s: the -x half-shaft follows the axle's index-0 speed (%.3f rad, want %.3f)" % [id, drive.shaft_angle("RearRightHalfshaft"), want_nx])
			check(absf(drive.shaft_angle("RearLeftHalfshaft") - PI * 0.5) < 0.01, "%s: the +x half-shaft ignores it (%.3f rad)" % [id, drive.shaft_angle("RearLeftHalfshaft")])

		# the exhaust stays clear of the driveline and the tyres: its pipes as boxes along the centre line against the parts' triangles
		var targets: Array = []
		var everything := AABB(Vector3(-200, -200, -200), Vector3(400, 400, 400))
		TriBox.collect(drive, targets, everything)
		for info in car._wheel_info:
			TriBox.collect(info.node, targets, everything)
		var boxes: Array = []
		for entry in targets:
			var faces: PackedVector3Array = entry.faces
			var box := AABB(entry.xf * faces[0], Vector3.ZERO)
			for f in faces:
				box = box.expand(entry.xf * f)
			boxes.append(box)
		var hits := {}
		for pipe in layout.pipes:
			var skip := 4 if pipe.kind == "primary" else 0 # a primary starts at its port, inside the cylinder head
			for i in range(skip, pipe.pts.size()):
				var r: float = pipe.outer_radii()[i] * 0.85
				var centre: Vector3 = pipe.pts[i]
				var half := Vector3(r, r, r)
				var probe := AABB(centre - half, half * 2.0)
				for k in targets.size():
					if not (boxes[k] as AABB).intersects(probe):
						continue
					var faces: PackedVector3Array = targets[k].faces
					var xf: Transform3D = targets[k].xf
					for t in range(0, faces.size() - 2, 3):
						if TriBox.intersects(xf * faces[t], xf * faces[t + 1], xf * faces[t + 2], centre, half):
							hits["%s through %s" % [pipe.name, str(targets[k].name).get_file()]] = true
							break
		for hit in hits:
			check(false, "%s: exhaust %s" % [id, hit])
		print("%s: engine at z %.1f of %.1f, %d parts, %d exhaust pipes, %d clashes" % [id, car.engine_z, car.front_axle.z, drive.get_child_count(), layout.pipes.size(), hits.size()])
		for node in [engine, car, exhaust]:
			node.free()
		tested += 1
	check(tested > 0, "no car preset was tested")
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS") + " (%d cars)" % tested)
	quit(1 if _fails > 0 else 0)


func _check_exhaust_joints(id: String, spec: EngineSpec, car: CarModel, layout: ExhaustLayout) -> void:
	var inv := car.global_transform.affine_inverse()
	var bumper := (car.rear_axle.z + car.front_axle.z - spec.vehicle_length_mm * Units.MM_TO_SCENE) * 0.5
	var outlets: Array[Vector3] = []
	for pipe in layout.pipes:
		for feeder in pipe.feeders:
			var end: Vector3 = layout.pipes[feeder].pts[-1]
			var gap := pipe.pts[0].distance_to(end)
			if pipe.kind == "tail":
				# The visible tip starts inside the muffler's outlet.
				check(gap <= ExhaustLayout.TAIL_RECESS + 0.001, "%s: tailpipe seats in its muffler" % id)
			else:
				check(gap < 0.001, "%s: %s meets its feeder at the same station (gap %.3f)" % [id, pipe.name, gap])
		if pipe.kind == "tail":
			var tip: Vector3 = inv * pipe.pts[-1]
			outlets.append(tip)
			check(absf(tip.z - bumper) < 0.05, "%s: tailpipe ends at the rear body plane (%.3f)" % [id, tip.z - bumper])
	check(not outlets.is_empty(), "%s: at least one outlet" % id)
	if id.begins_with("porsche_911_gt3_rs"):
		check(outlets.size() == 2, "%s: two central outlets" % id)
		for tip in outlets:
			check(absf(tip.x) < spec.vehicle_width_mm * Units.MM_TO_SCENE * 0.05, "%s: outlet is near the centreline" % id)
