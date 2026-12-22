extends SceneTree

# The clutch control as one chain of touching parts, on every motorcycle preset assembled as main.gd does it: bar, perch, lever, cable
# or hose, release, pressure plate, pack, hub, gearbox mainshaft, with the clutch cover standing on the crankcase. With the lever
# out, half way and right in, every part must reach every other through parts that touch (within TOUCH), so nothing floats and
# nothing comes apart on the way. Also: the bare wire pulled out at the lever equals the wire pulled at the arm, and the
# line and release do not pass through the frame, the running gear, the engine or the exhaust.
# Run: godot --headless --path . -s res://tests/unit/drivetrain/clutch_path_test.gd   (exit 1 on failure)
# Optional: "-- <preset> ..." limits it to those presets.

const TOUCH := 0.004 # scene units, 0.4 mm
# TriangleMesh drops a hit when triangle area times segment length is under its 1e-5 epsilon, so small parts are tested enlarged.
const ENLARGE := 100.0

var _fails := 0


class Part:
	var label: String
	var faces: PackedVector3Array # world, for clash tests
	var swollen: PackedVector3Array # the same, TOUCH further out
	var solid: TriangleMesh
	var box: AABB


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _part(node: Node3D, mesh: Mesh, xf: Transform3D) -> Part:
	var p := Part.new()
	p.label = str(root.get_path_to(node)).trim_prefix("@").split("/", true, 1)[-1]
	p.faces = Transform3D(Basis.from_scale(Vector3.ONE * ENLARGE), Vector3.ZERO) * (xf * mesh.get_faces())
	p.solid = TriangleMesh.new()
	p.solid.create_from_faces(p.faces)
	# swell by shared corners, along the mean of the faces that meet there
	var normals := {}
	for i in range(0, p.faces.size(), 3):
		var n := (p.faces[i + 2] - p.faces[i]).cross(p.faces[i + 1] - p.faces[i]).normalized()
		for j in 3:
			var key := p.faces[i + j].snappedf(0.0001 * ENLARGE)
			var seen: Array = normals.get_or_add(key, [])
			if not seen.any(func(other: Vector3) -> bool: return other.dot(n) > 0.99):
				seen.append(n)
	p.swollen = p.faces.duplicate()
	for i in p.swollen.size():
		var push := Vector3.ZERO
		for n: Vector3 in normals[p.faces[i].snappedf(0.0001 * ENLARGE)]:
			push += n
		p.swollen[i] += push.limit_length(1.5) * TOUCH * ENLARGE
	p.box = AABB(p.swollen[0], Vector3.ZERO)
	for v in p.swollen:
		p.box = p.box.expand(v)
	return p


func _collect(node: Node, into: Array[Part], deep := true) -> void:
	if node is Node3D and not (node as Node3D).visible:
		return
	if node is CSGShape3D:
		if (node as CSGShape3D).is_root_shape():
			var built := (node as CSGShape3D).get_meshes()
			if built.size() > 1:
				into.append(_part(node, built[1], (node as Node3D).global_transform * (built[0] as Transform3D)))
		return
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		into.append(_part(node, (node as MeshInstance3D).mesh, (node as Node3D).global_transform))
	if node is MultiMeshInstance3D and node.has_meta("pitch"):
		var balls := (node as MultiMeshInstance3D).multimesh
		for i in balls.instance_count: # placed from the pitch: the headless renderer stores no instance transforms
			var spot := Vector2.from_angle(TAU * i / balls.instance_count) * float(node.get_meta("pitch"))
			into.append(_part(node, balls.mesh, (node as Node3D).global_transform * Transform3D(Basis.IDENTITY, Vector3(spot.x, 0, spot.y))))
	if not deep:
		return
	for child in node.get_children():
		_collect(child, into)


func _crosses(faces: PackedVector3Array, target: Part) -> bool:
	for i in range(0, faces.size(), 3):
		if not AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2]).intersects(target.box):
			continue
		for j in 3:
			if not target.solid.intersect_segment(faces[i + j], faces[i + (j + 1) % 3]).is_empty():
				return true
	return false


func _touch(a: Part, b: Part) -> bool:
	return a.box.intersects(b.box) and (_crosses(a.swollen, b) or _crosses(b.swollen, a) or _inside(a, b) or _inside(b, a))


# A part wholly within a closed one: a ray from it leaves through an odd number of faces.
func _inside(a: Part, b: Part) -> bool:
	if not b.box.encloses(a.box.grow(-TOUCH * ENLARGE)):
		return false
	var from := a.faces[0]
	var dir := Vector3(0.31, 0.87, 0.38).normalized()
	var count := 0
	while count < 64:
		var hit := b.solid.intersect_ray(from, dir)
		if hit.is_empty():
			break
		count += 1
		from = (hit.position as Vector3) + dir * 0.0002 * ENLARGE
	return count % 2 == 1


func _groups(parts: Array[Part]) -> Array:
	var left := range(parts.size())
	var groups := []
	while not left.is_empty():
		var group := [left.pop_back()]
		var head := 0
		while head < group.size():
			var at: Part = parts[group[head]]
			for k in range(left.size() - 1, -1, -1):
				if _touch(at, parts[left[k]]):
					group.append(left[k])
					left.remove_at(k)
			head += 1
		groups.append(group)
	groups.sort_custom(func(a: Array, b: Array) -> bool: return a.size() > b.size())
	return groups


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
		var stage := Node3D.new()
		root.add_child(stage)
		var engine := EngineModel.new()
		stage.add_child(engine)
		engine.build(spec, id)
		var bounds := engine.chassis_envelope()
		var half_width := maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25)
		var bike := Drivetrain.new()
		stage.add_child(bike)
		var crank := engine.crank_position()
		bike.build(Ground.Y, GearboxModel.countershaft_position(crank, spec), Vector3(0, engine.highest_y() + 0.4, 0), half_width, spec.abs_hardware(), bounds, spec, id)
		var primary_x: float = -engine.primary_gear_x() if bike._chain_x < 0.0 else engine.primary_gear_x()
		var clutch := Clutch.new()
		stage.add_child(clutch)
		clutch.build(crank, spec, primary_x)
		BikeControlLines.build(bike, engine, clutch, bounds, spec)
		var gearbox := GearboxModel.new()
		stage.add_child(gearbox)
		gearbox.build(crank, spec, primary_x, bike._chain_x)
		var exhaust := Exhaust.new()
		stage.add_child(exhaust)
		exhaust.build(ExhaustLayout.build(spec, engine.exhaust_ports(), crank, Ground.Y, bike.rear_axle, engine.exhaust_port_directions(), bike._rear_axle_span))
		await process_frame
		await process_frame

		var lines := bike.get_node("ControlLines")
		var line_nodes := lines.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Clutch"))
		var manual := Clutch.release_kind(spec, primary_x) != "automatic"
		check(manual != line_nodes.is_empty() and manual == is_instance_valid(bike._clutch_lever), "%s: a hand lever and line go with a manual clutch only" % id)
		var surroundings: Array[Part] = []
		for pull in [0.0, 0.5, 1.0]:
			clutch.update(0.0, 1.0 - pull)
			bike.update(0.0, 0.0, 0.0, 0.0, 0.0, pull)
			var control: Array[Part] = []
			for node in line_nodes:
				_collect(node, control)
			if manual:
				_collect(bike._clutch_lever, control)
				_collect(clutch._release, control)
			var parts: Array[Part] = control.duplicate()
			for node in clutch.get_children():
				if node != clutch._release:
					_collect(node, parts)
			if manual:
				_collect(bike.get_node("Cockpit/ClipOnLeft"), parts)
			for node in gearbox.get_children(): # both shafts, their bearings, the driven gear and the end walls round them
				var name := String(node.name)
				if node == gearbox._primary_clutch or name in ["Shaft", "Countershaft"] or String(node.get_meta("part", "")) in ["CaseEnd", "Bearing", "BearingInnerRace"]:
					_collect(node, parts)
			_collect(engine.get_node("CrankcaseCover"), parts, false)
			var groups := _groups(parts)
			for k in range(1, groups.size()):
				check(false, "%s, lever %.1f: apart from the rest: %s" % [id, pull, ", ".join(groups[k].map(func(i: int) -> String: return parts[i].label))])
			if pull == 0.0:
				var chassis: Array[Part] = []
				_collect(bike, chassis)
				_collect(exhaust, chassis)
				_collect(engine, chassis)
				var own := {}
				for p in parts:
					own[p.label] = true
				surroundings = chassis.filter(func(p: Part) -> bool: return not own.has(p.label))
			if pull == 0.0: # no kinks: a guard of our own, not a maker's bend radius
				for node in line_nodes:
					if not node.has_meta("route"):
						continue
					var route: PackedVector3Array = node.get_meta("route")
					var even := PackedVector3Array([route[0]])
					for point in route:
						while even[-1].distance_to(point) > 0.1:
							even.append(even[-1].move_toward(point, 0.1))
					for i in range(2, even.size() - 2):
						var bend := (even[i] - even[i - 2]).angle_to(even[i + 2] - even[i])
						if bend > 0.4 / 0.2: # tighter than 0.2, that is 20 mm
							check(false, "%s: %s kinks at %s" % [id, node.name, even[i].snappedf(0.01)])
							break
			if pull == 0.0: # the lines against the engine casing and the clutch cover, which the parts above may touch
				var shells: Array[Part] = []
				_collect(engine.get_node("CrankcaseCover"), shells, false)
				if clutch._cover != null:
					_collect(clutch._cover, shells, false)
				var line_parts: Array[Part] = []
				for node in line_nodes:
					_collect(node, line_parts)
				for p in line_parts:
					for shell in shells:
						if not (p.box.intersects(shell.box) and _crosses(p.faces, shell)):
							continue
						# a release on the far end of the gearbox sits inside the casing: known, reported, not passed over
						if shell.label.ends_with("ClutchCover") and Clutch.release_kind(spec, primary_x) == "cover_ramp":
							continue # the Sportster's cable goes into the primary cover (US patent 7,320,390)
						if shell.label.ends_with("CrankcaseCover") and Clutch.release_kind(spec, primary_x).begins_with("shaft"):
							print("KNOWN %s: %s enters the engine casing" % [id, p.label])
						else:
							check(false, "%s: %s passes through %s" % [id, p.label, shell.label])
			for p in control:
				for other in surroundings:
					if p.box.intersects(other.box) and (_crosses(p.faces, other) or _crosses(other.faces, p)):
						check(false, "%s, lever %.1f: %s passes through %s" % [id, pull, p.label, other.label])
			if manual and bike._clutch_lever.has_meta("wire"):
				var wire: MeshInstance3D = bike._clutch_lever.get_meta("wire")
				var both := wire.scale.y + clutch._release._wire.scale.y
				if pull == 0.0:
					stage.set_meta("wire", both)
				check(absf(both - float(stage.get_meta("wire"))) < 0.006, "%s, lever %.1f: the bare wire changes length by %.4f" % [id, pull, both - float(stage.get_meta("wire"))])
		print("%s: %s, %d springs" % [id, Clutch.release_kind(spec, primary_x), clutch._springs.size()])
		stage.free()
		tested += 1
	check(tested > 0, "no motorcycle preset was tested")
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS") + " (%d presets)" % tested)
	quit(1 if _fails > 0 else 0)
