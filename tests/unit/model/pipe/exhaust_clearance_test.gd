extends SceneTree

# Nothing the exhaust is drawn with may pass through the bike: not the headers, not the collector, not the canister, not
# the tailpipe. The pipes are sampled along their centrelines against the frame capsules (every structural member is a
# cylinder), the engine, tank and tyres of every preset that uses the motorcycle chassis.
# Run: godot --headless --path . -s tests/unit/model/pipe/exhaust_clearance_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	for id in Presets.PRESETS:
		var spec := EngineSpec.new()
		var preset: Dictionary = Presets.PRESETS[id]
		for key in preset.keys():
			spec.set(key, preset[key])
		if spec.vehicle_type == "car":
			continue

		var model := EngineModel.new()
		root.add_child(model)
		model.build(spec, id)
		var tank := FuelTankModel.new()
		root.add_child(tank)
		tank.place(model.highest_y() + 0.4, (model.crank_position().z + model.throttle_position().z) * 0.5, spec.tank_back_mm)
		var bounds: AABB = model.chassis_envelope()
		var half_width := maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25)
		var dt := Drivetrain.new()
		root.add_child(dt)
		dt.build(Ground.Y, GearboxModel.countershaft_position(model.crank_position(), spec), tank.outlet_position(),
			half_width, spec.abs_hardware(), bounds, spec, id)
		var ports := model.exhaust_ports()
		var directions := model.exhaust_port_directions()
		var layout := ExhaustLayout.build(spec, ports, model.crank_position(), Ground.Y, dt.rear_axle, directions, dt._rear_axle_span)
		var connected := {}
		for pipe in layout.pipes:
			if pipe.cyl < 0:
				continue
			connected[pipe.cyl] = true
			check(pipe.pts[0].is_equal_approx(ports[pipe.cyl]), "%s: %s starts on port" % [id, pipe.name])
			var axis: Vector3 = pipe.pts[0].direction_to(pipe.pts[1])
			check(axis.dot(directions[pipe.cyl]) > 0.9999, "%s: %s follows port axis" % [id, pipe.name])
		check(connected.size() == spec.cylinders, "%s: every cylinder has a pipe" % id)
		if spec.stroke_type == "two_stroke" and spec.expansion_chamber:
			check(absf(layout.total_length_m() - spec.cylinders * spec.expansion_chamber_length_m) < 0.001,
				"%s: mounted chambers retain their tuned length" % id)
		await process_frame

		var tank_bounds := _node_aabb(dt.get_node_or_null("Chassis/Tank") as Node3D)
		var result := ExhaustClearance.check(dt, model, tank_bounds, layout, 0.0)
		if spec.stroke_type != "two_stroke":
			_check_route(id, spec, layout, dt)
			var alternate := spec.duplicate() as EngineSpec
			alternate.exhaust_route = "side" if spec.exhaust_route == "underbody" else "underbody"
			var other := ExhaustLayout.build(alternate, ports, model.crank_position(), Ground.Y, dt.rear_axle, directions, dt._rear_axle_span)
			_check_route(id, alternate, other, dt)
			var narrow := spec.duplicate() as EngineSpec
			narrow.exhaust_tail_mm = 40.0
			var narrowed := ExhaustLayout.build(narrow, ports, model.crank_position(), Ground.Y, dt.rear_axle, directions, dt._rear_axle_span)
			if narrow.muffler_style != "none":
				check(absf(narrowed.pipes[-1].radii[-1] * 200.0 - 40.0) < 0.01, "%s: outlet follows exhaust_tail_mm" % id)
			var clips: Dictionary = ExhaustClearance.check(dt, model, tank_bounds, other, 0.0).worst
			check(clips.is_empty(), "%s: %s clips %s" % [id, alternate.exhaust_route, clips])
			if spec.catalytic_converter:
				alternate.exhaust_route = "underbody"
				alternate.underbody_joint = "separate" if spec.underbody_joint == "integrated" else "integrated"
				var switched := ExhaustLayout.build(alternate, ports, model.crank_position(), Ground.Y, dt.rear_axle, directions, dt._rear_axle_span)
				_check_route(id, alternate, switched, dt)
				clips = ExhaustClearance.check(dt, model, tank_bounds, switched, 0.0).worst
				check(clips.is_empty(), "%s: %s joint clips %s" % [id, alternate.underbody_joint, clips])
		var case := model.get_node("CrankcaseCover") as MeshInstance3D
		check(ExhaustClearance._engine_penetration(case.global_position, 0.01, ExhaustClearance._engine_boxes(model)) > 0.02, "%s: detector catches a pipe inside the crankcase" % id)
		var worst: Dictionary = result["worst"]
		var keys := worst.keys()
		keys.sort_custom(func(x, y): return worst[x] > worst[y])
		var summary := "none"
		if not keys.is_empty():
			summary = "%s %.0f mm" % [keys[0], worst[keys[0]] * 100.0]
		check(worst.is_empty(), "%s: the exhaust clears the bike, worst is %s" % [id, summary])
		print("%s: %d pipes, worst clip %s" % [id, layout.pipes.size(), summary])

		model.queue_free()
		tank.queue_free()
		dt.queue_free()

	print("RESULT: " + ("PASS" if _fails == 0 else "%d failed" % _fails))
	quit(0 if _fails == 0 else 1)


func _check_route(id: String, spec: EngineSpec, layout: ExhaustLayout, dt: Drivetrain) -> void:
	var body := layout.pipes[-2]
	var tail := layout.pipes[-1]
	check(body.kind == "muffler" and tail.kind == "tail", "%s: final silencer and outlet" % id)
	if ExhaustLayout.box_silencer(spec):
		check(not body.box.is_empty() and body.pts[-1].z > dt.rear_axle.z + dt._rear_tire_radius, "%s: box silencer ahead of the rear wheel" % id)
		check(tail.pts[-1].x < 0.0, "%s: outlet on the right" % id)
		for pipe in layout.pipes:
			for k in pipe.box.size():
				check(pipe.pts[k].y - pipe.box[k].y > Ground.Y + 1.0, "%s: box silencer clears the road" % id)
	# Any other V has no room for a low chamber: its rear headers drop behind the swingarm pivot and join rearward, which
	# leaves too little length ahead of the tyre, so it keeps a side can whatever the route says.
	elif spec.exhaust_route == "underbody" and spec.layout != "V":
		var upstream := layout.pipes[body.feeders[0]]
		if spec.underbody_joint == "integrated" and spec.catalytic_converter:
			check(upstream.kind == "catalyst" and upstream.pts[-1].is_equal_approx(body.pts[0])
				and is_equal_approx(upstream.radii[-1], body.radii[0])
				and is_equal_approx(upstream.radii[-2], body.radii[0]), "%s: full-width catalyst joint" % id)
		else:
			check(upstream.kind == "mid" and upstream.length_m() > 0.0, "%s: separate connector" % id)
		check(body.oval > 1.0 and body.pts[-1].z > dt.rear_axle.z + dt._rear_tire_radius,
			"%s: oval chamber belongs ahead of the rear wheel" % id)
		check(tail.pts[0].is_equal_approx(body.pts[-1]) and tail.pts[-1].x < -dt._rear_half,
			"%s: outlet bends outboard from the chamber" % id)
		if spec.underbody_volume_l > 0.0:
			check(absf(body.area_m2(body.outer_radii()) * body.length_m() * 1000.0 - spec.underbody_volume_l) < 0.01,
				"%s: chamber volume" % id)
	elif not ExhaustLayout.stacked_outlets(spec): # the Sportster's two silencers run level
		check(body.oval == 1.0 and body.pts[-1].y > body.pts[0].y, "%s: raised side can" % id)
	if spec.header_balance_pipe:
		check(layout.balance_pipe.size() == spec.cylinders, "%s: crossover connects the runners" % id)
		for pipe in layout.pipes:
			if pipe.cyl >= 0 and pipe.cyl < layout.balance_pipe.size():
				check(pipe.pts.has(layout.balance_pipe[pipe.cyl]), "%s: balance pipe sits on runner %s" % [id, pipe.cyl])
		var assembly := Exhaust.new()
		assembly.build(layout)
		check(assembly.has_node("HeaderBalancePipe"), "%s: crossover hardware" % id)
		check(assembly.has_node("OutletShroud") == (body.oval > 1.0), "%s: shroud follows the outlet type" % id)
		check(assembly.has_node("MufflerStrap0") == (body.oval == 1.0), "%s: only side cans carry straps" % id)
		var shell := assembly.get_node("Pipe_muffler") as MeshInstance3D
		if body.oval > 1.0:
			check(assembly.has_node("ChamberWeld") == (spec.underbody_joint == "integrated"),
				"%s: chamber seam follows joint selection" % id)
			check(assembly.has_node("CollectorWeld") and not assembly.has_node("CollectorSpring0"),
				"%s: welded collector without slip springs" % id)
			for pipe in layout.pipes:
				if pipe.kind != "collector":
					continue
				check(pipe.socket_radius > 0.0 and pipe.feeders.size() == 2, "%s: twin sockets" % id)
				for i in pipe.feeders.size():
					var runner := layout.pipes[pipe.feeders[i]]
					var socket := pipe.pts[0] + Vector3.RIGHT * (2 * i - 1) * runner.radii[-1]
					check(runner.pts[-1].is_equal_approx(socket) and
						runner.pts[-2].direction_to(socket).is_equal_approx(Vector3.FORWARD),
						"%s: separate parallel collector entries" % id)
			var size := shell.get_aabb().size
			check(absf(size.x - 2.0 * body.outer_radii()[2] * body.oval) < 0.001, "%s: shell width" % id)
			check(absf(size.y - 2.0 * body.outer_radii()[2] / body.oval) < 0.001, "%s: shell height" % id)
		assembly.free()


func _node_aabb(node: Node3D) -> AABB:
	if node == null:
		return AABB()
	var out := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mi as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var box: AABB = mesh_instance.global_transform * mesh_instance.mesh.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out
