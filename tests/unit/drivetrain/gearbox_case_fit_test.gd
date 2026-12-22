extends SceneTree

# The gearbox case in the assembled bike: built as main.gd builds it (engine, frame and swingarm, clutch, exhaust, gearbox),
# then every triangle of the other parts is tested against the case walls. Nothing may pass through a wall.
# Triangle against box is exact (separating axis test), not bounding box against bounding box, so a diagonal frame tube beside
# the case is not a false alarm. The end walls are tested as solid plates; the shafts that pass through their holes belong to
# the gearbox itself and are not "other parts".
# Run: godot --headless --path . -s res://tests/unit/drivetrain/gearbox_case_fit_test.gd   (exit 1 on failure)
# Optional: "-- <preset> ..." limits it to those presets.

const EPS := 0.0005

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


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
		var clutch := Clutch.new()
		root.add_child(clutch)
		clutch.build(crank, spec, primary_x)
		var gearbox := GearboxModel.new()
		root.add_child(gearbox)
		gearbox.build(crank, spec, primary_x, bike._chain_x)
		var exhaust := Exhaust.new()
		root.add_child(exhaust)
		exhaust.build(ExhaustLayout.build(spec, engine.exhaust_ports(), crank, Ground.Y, bike.rear_axle, engine.exhaust_port_directions(), bike._rear_axle_span))
		await process_frame
		await process_frame
		# the case: perimeter walls and the end walls as solid plates
		var walls: Array[AABB] = []
		for c in gearbox.get_children():
			if c.get_meta("part", "").begins_with("Case"):
				var box := AABB()
				if c is MeshInstance3D:
					box = (c as MeshInstance3D).get_aabb()
				else:
					box = (c as CSGShape3D).get_aabb()
				walls.append((c as Node3D).global_transform * box)
		check(walls.size() == 6, "%s: found %d case walls (want 6)" % [id, walls.size()])
		var whole := walls[0]
		for w in walls:
			whole = whole.merge(w)
		var others: Array = []
		for parent in [engine, bike, clutch, exhaust]:
			TriBox.collect(parent, others, whole.grow(0.02))
		var hits := {}
		var tris := 0
		# the engine's crankcase casting wraps round the gearbox case (one casting), so it is not an "other part"; instead it must contain the case
		var wrapped := not GearboxModel.CASE_CONFLICTS.has(id)
		if wrapped:
			var casting := engine.get_node("CrankcaseCover") as MeshInstance3D
			var casting_box := casting.global_transform * casting.get_aabb()
			check(casting_box.grow(0.002).encloses(whole), "%s: the crankcase casting does not contain the gearbox case (%s against %s)" % [id, str(casting_box), str(whole)])
		for entry in others:
			if wrapped and str(entry.name).ends_with("CrankcaseCover"):
				continue
			if str(entry.name).ends_with("ReleaseRod/PushRod"):
				continue # the clutch's long rod runs through the hollow mainshaft, so it goes through the walls with it
			var faces: PackedVector3Array = entry.faces
			var xf: Transform3D = entry.xf
			for i in range(0, faces.size() - 2, 3):
				var a := xf * faces[i]
				var b := xf * faces[i + 1]
				var c := xf * faces[i + 2]
				tris += 1
				for w in walls:
					var inner := w.grow(-EPS)
					if TriBox.intersects(a, b, c, inner.get_center(), inner.size * 0.5):
						hits[entry.name] = int(hits.get(entry.name, 0)) + 1
						break
		var known: bool = GearboxModel.CASE_CONFLICTS.has(id)
		if known:
			# a listed preset keeps its case off in the game; the list must stay true, so it has to clash still
			check(hits.size() > 0, "%s is in GearboxModel.CASE_CONFLICTS but its case now fits: remove it from the list" % id)
			print("   known conflict (%s): %d parts" % [GearboxModel.CASE_CONFLICTS[id], hits.size()])
		for name in hits:
			if known:
				continue
			check(false, "%s: %s passes through the gearbox case (%d triangles)" % [id, name, hits[name]])
			for entry in others:
				if entry.name == name:
					var faces: PackedVector3Array = entry.faces
					var part_box := AABB(entry.xf * faces[0], Vector3.ZERO)
					for f in faces:
						part_box = part_box.expand(entry.xf * f)
					print("    that part spans %s, the case spans %s" % [str(part_box), str(whole)])
		print("%s: %d part meshes near the case, %d triangles tested, %d parts intersect it" % [id, others.size(), tris, hits.size()])
		# built as the game builds it for this preset: no case on a listed preset
		var as_game := GearboxModel.new()
		root.add_child(as_game)
		as_game.build(crank, spec, primary_x, bike._chain_x, not known)
		var case_parts := 0
		for c in as_game.get_children():
			if String(c.get_meta("part", "")).begins_with("Case"):
				case_parts += 1
		check(case_parts == (0 if known else 6), "%s: the game's gearbox has %d case parts (want %d)" % [id, case_parts, 0 if known else 6])
		as_game.free()
		for node in [engine, bike, clutch, gearbox, exhaust]:
			node.free()
		tested += 1
	check(tested > 0, "no motorcycle preset was tested")
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS") + " (%d presets)" % tested)
	quit(1 if _fails > 0 else 0)
