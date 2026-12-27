extends RefCounted

# Bolts a built exhaust to the bike it sits on. The shapes come from the parts diagrams and photos listed in
# docs/exhaust_references.md, "Mounts"; no source gives a bracket's dimensions, so plate widths and thicknesses are ESTIMATE.
# Every frame end is the nearest point on the frame part's own mesh, so a bracket follows a frame that is reshaped.

const BAR := 0.20 # 20 mm wide
const PLATE := 0.06 # 6 mm thick
const FACE := PLATE * 0.5 + 0.01 # a bar lying on a plate's face
const SENSOR_OUT := 0.31 # boss to the sensor's cable end


static func attach(exhaust: Exhaust, layout: ExhaustLayout, bike: Node3D, bike_id := "") -> void:
	var steel: Material = Exhaust._metal(Color(0.30, 0.31, 0.33), 0.5, 0.6)
	var rubber: Material = Exhaust._metal(Color(0.12, 0.12, 0.13), 0.9, 0.0)
	_sensor_lead(exhaust, bike, rubber)
	if layout.r1_factory_mounts:
		return # its brackets are part of ExhaustR1MModel
	if layout.r1_box:
		for side in [-1, 1]:
			var lug := ExhaustR1M.at(layout.r1_box_origin, side * 136.6, -231, -130)
			var frame_at := nearest(exhaust, bike, ["PivotPlate%d" % side, "FrameSpar%d" % side, "FrameArm0_%d" % side], lug)
			if frame_at.is_finite():
				_rubber_bar(exhaust, lug, frame_at, steel, rubber, "CatalystStay%d" % side)
	for pipe in layout.pipes:
		if pipe.style == "r1m":
			var axis := pipe.pts[0].direction_to(pipe.pts[-1])
			var motion := Quaternion(ExhaustR1M.can_inlet().direction_to(ExhaustR1M.can_end()), axis)
			var lug := pipe.pts[0] + motion * (ExhaustR1M.at(Vector3.ZERO, -197.5, -596, 42) - ExhaustR1M.can_inlet())
			_hang(exhaust, lug, bike, bike_id, steel, "R1MMuffler")
	if layout.black:
		_sportster_rail(exhaust, layout, bike, steel)
		return
	for child in exhaust.get_children():
		if str(child.name).begins_with("MufflerHanger"):
			_hang(exhaust, child.position + Vector3(0.0, Exhaust.LUG_RISE, 0.0), bike, bike_id, steel, child.name)
	if layout.r6:
		# The two locating dampers (4FM-24181) sit in the R6 cat box; the frame-side rails are the nearest support.
		# The arm length and exact frame attachment are ESTIMATE: no 2017 R6 frame-bracket drawing was found.
		for child in exhaust.get_children():
			if not str(child.name).begins_with("R6BoxMount"):
				continue
			var lug: Vector3 = (child as Node3D).position
			var frame_at := nearest(exhaust, bike, ["FrameSpar-1", "FrameSpar1", "FrameArm0_-1", "FrameArm0_1"], lug)
			if frame_at.is_finite():
				_bar(exhaust, lug, frame_at, steel, str(child.name) + "Arm")
				exhaust._add_mesh(Exhaust._drum(0.07, 0.12), steel, str(child.name) + "Bolt", frame_at, Vector3.RIGHT)
	for pipe in layout.pipes:
		if pipe.kind == "muffler" and not pipe.box.is_empty() and pipe.pts.size() > 2:
			_box_brackets(exhaust, layout.pipes.filter(func(part): return not part.box.is_empty()), bike, steel)
		elif pipe.kind == "muffler" and pipe.style not in ExhaustLayout.CANLESS and exhaust.get_node_or_null("MufflerHanger") == null and pipe.box.is_empty():
			# a welded under-engine can (ZX-25R) has no strap to carry a lug: its shell is carried at the converter, right under
			# the pivot plate. The bracket's real place is not in any source found: ESTIMATE.
			_pivot_bracket(exhaust, layout.pipes.filter(func(part): return part.kind == "catalyst" or part == pipe), bike, steel, rubber, "MufflerStrap")
	var chamber := []
	for pipe in layout.pipes:
		if pipe.kind != "chamber":
			continue
		if pipe.cyl >= 0 and not chamber.is_empty(): # the first part of the next cylinder's chamber
			_pivot_bracket(exhaust, chamber, bike, steel, rubber, "ChamberBracket")
			chamber = []
		chamber.append(pipe)
	if not chamber.is_empty():
		_pivot_bracket(exhaust, chamber, bike, steel, rubber, "ChamberBracket")
	if Presets.oe_parts(bike_id).get("mid_pipe_mount", false):
		_pivot_bracket(exhaust, layout.pipes.filter(func(pipe): return pipe.kind in ["collector", "mid"]), bike, steel, rubber, "MidPipeMount")


static func _hang(exhaust: Exhaust, lug: Vector3, bike: Node3D, bike_id: String, steel: Material, label: String) -> void:
	var side := 1 if lug.x > 0.0 else -1
	var plate := nearest(exhaust, bike, ["PivotPlate%d" % side], lug)
	if plate.distance_to(lug) < 1.0: # a can under the engine sits beside the pivot plate
		_bar(exhaust, lug, plate, steel, label + "Strap") # none is drawn where the lug already lies on the plate
		exhaust._add_mesh(Exhaust._drum(0.06, 0.24), steel, label + "Bolt", lug, Vector3.RIGHT)
		return
	if Presets.oe_parts(bike_id).get("muffler_stay") == "footrest":
		# on the plate's outer face, over the heel guard
		var foot := nearest(exhaust, bike, ["RearsetHanger%d" % side], lug) + Vector3(side * FACE, 0.0, 0.0)
		_bar(exhaust, lug, foot, steel, label + "Stay")
		if foot.is_finite():
			exhaust._add_mesh(Exhaust._drum(0.07, 0.14), steel, label + "Bolt", foot, Vector3.RIGHT)
		return
	# a pillion footrest hanger: an open triangle, two bolts on the subframe and one on the can
	var rail := ["Subframe%d" % side]
	if bike.find_child(rail[0], true, false) == null:
		rail = ["SeatRail%d" % side]
	var front := nearest(exhaust, bike, rail, lug + Vector3(0.0, 2.2, 0.4))
	var back := nearest(exhaust, bike, rail, front + Vector3(0.0, 0.5, -0.9))
	if not front.is_finite():
		return
	_bar(exhaust, lug, front, steel, label + "Front")
	_bar(exhaust, lug, back, steel, label + "Rear")
	_bar(exhaust, lug.lerp(front, 0.6), lug.lerp(back, 0.6), steel, label + "Web")
	for bolt in [front, back]:
		exhaust._add_mesh(Exhaust._drum(0.10, 0.16), steel, label + "Bolt", bolt, Vector3.RIGHT)


# Both Sportster cans bolt to one tube behind them, and that tube to a plate on the frame.
static func _sportster_rail(exhaust: Exhaust, layout: ExhaustLayout, bike: Node3D, steel: Material) -> void:
	var cans := layout.pipes.filter(func(pipe): return pipe.kind == "muffler")
	if cans.size() < 2:
		return
	cans.sort_custom(func(a, b): return a.pts[0].z > b.pts[0].z)
	var side := signf(cans[0].pts[0].x)
	var path := PackedVector3Array()
	for i in 2:
		for s in ([0.35, 0.65, 0.95] if i == 0 else [0.1, 0.35, 0.6]):
			var axis_point: Vector3 = cans[i].pts[0].lerp(cans[i].pts[-1], s)
			var skin: float = cans[i].outer_radii()[2]
			var on_rail := axis_point - Vector3(side * (skin + 0.10), 0.0, 0.0)
			path.append(on_rail)
			exhaust._add_mesh(Exhaust._drum(0.05, 0.14), steel, "MufflerRailBolt", on_rail + Vector3(side * 0.06, 0.0, 0.0), Vector3.RIGHT)
	exhaust._add_tube(path, 0.07, steel, "MufflerRail")
	var x := int(side)
	for foot in [path[1], path[2]]:
		_bar(exhaust, foot, nearest(exhaust, bike, ["PivotPlate%d" % x, "FrameDownTube%d" % x], foot), steel, "MufflerRailPlate")


# The Panigale's box silencer: one bracket a side, up to the swingarm pivot. Its shape is ESTIMATE.
static func _box_brackets(exhaust: Exhaust, parts: Array, bike: Node3D, steel: Material) -> void:
	for side in [-1, 1]:
		# from whichever seam of the shell lies closest to that side's pivot plate, so the bar stays short and clear of the swingarm
		var best_lug := Vector3.ZERO
		var best_end := Vector3.INF
		for part in parts:
			for i in part.pts.size():
				var lug: Vector3 = part.pts[i] + Vector3(side * part.box[i].x * 0.9, part.box[i].y * 0.5, 0.0)
				var end := nearest(exhaust, bike, ["PivotPlate%d" % side], lug)
				if lug.distance_to(end) < best_lug.distance_to(best_end):
					best_lug = lug
					best_end = end
		_bar(exhaust, best_lug, best_end, steel, "SilencerBracket%d" % side)


# From the point of these pipes that comes closest to a pivot plate, to that plate.
static func _pivot_bracket(exhaust: Exhaust, parts: Array, bike: Node3D, steel: Material, rubber: Material, label: String) -> void:
	var best := [INF, Vector3.ZERO, Vector3.ZERO]
	for pipe in parts:
		for i in pipe.pts.size():
			var side := 1 if pipe.pts[i].x > 0.0 else -1
			var plate := nearest(exhaust, bike, ["PivotPlate%d" % side], pipe.pts[i])
			var gap: float = plate.distance_to(pipe.pts[i]) - pipe.radii[mini(i, pipe.radii.size() - 1)]
			if gap < best[0]:
				best = [gap, pipe.pts[i] + pipe.pts[i].direction_to(plate) * pipe.radii[mini(i, pipe.radii.size() - 1)], plate]
	_rubber_bar(exhaust, best[1], best[2], steel, rubber, label)


# The sensor's lead ends in a connector clipped to the frame.
static func _sensor_lead(exhaust: Exhaust, bike: Node3D, rubber: Material) -> void:
	for sensor_name in ["LambdaBoss", "LambdaBoss2"]:
		var boss := exhaust.get_node_or_null(sensor_name) as Node3D
		if boss == null:
			continue
		var suffix := "" if sensor_name == "LambdaBoss" else "2"
		var out := boss.basis.y.normalized()
		var from := boss.position + out * SENSOR_OUT
		var side := 1 if from.x > 0.0 else -1
		var clip := nearest(exhaust, bike, ["PivotPlate%d" % side, "FrameDownTube%d" % side], from)
		if not clip.is_finite():
			continue
		var path := PackedVector3Array()
		for k in 17:
			path.append(from.bezier_interpolate(from + out * 0.35, clip + out * 0.35, clip + out * 0.08, k / 16.0))
		exhaust._add_tube(path, 0.02, rubber, "SensorLead" + suffix)
		var plug := BoxMesh.new()
		plug.size = Vector3(0.14, 0.16, 0.24)
		exhaust._add_mesh(plug, rubber, "SensorConnector" + suffix, clip + out * 0.05)


static func _rubber_bar(exhaust: Exhaust, from: Vector3, to: Vector3, steel: Material, rubber: Material, label: String) -> void:
	_bar(exhaust, from, to, steel, label)
	exhaust._add_mesh(Exhaust._drum(0.11, 0.12), rubber, label + "Rubber", to, Vector3.RIGHT)


# A flat bar standing on edge: its thin way lies across the bike.
static func _bar(exhaust: Exhaust, from: Vector3, to: Vector3, mat: Material, label: String) -> void:
	if not to.is_finite() or from.distance_to(to) < 0.02:
		return
	var along := from.direction_to(to)
	var thin := (Vector3.RIGHT - along * along.x).normalized()
	if absf(along.x) > 0.95:
		thin = (Vector3.UP - along * along.y).normalized()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(PLATE, from.distance_to(to) + PLATE, BAR)
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = mat
	node.transform = Transform3D(Basis(thin, along, thin.cross(along)), (from + to) * 0.5)
	exhaust.add_child(node, true)


# The closest point to `point` on the surface of the named parts, INF when the bike has none of them.
static func nearest(exhaust: Exhaust, bike: Node3D, names: Array, point: Vector3) -> Vector3:
	var best := Vector3.INF
	for part_name in names:
		var part := bike.find_child(part_name, true, false) as MeshInstance3D
		if part == null or part.mesh == null:
			continue
		var to_exhaust := exhaust.global_transform.affine_inverse() * part.global_transform
		var faces := part.mesh.get_faces()
		for i in range(0, faces.size() - 2, 3):
			for k in 3:
				var on_edge := Geometry3D.get_closest_point_to_segment(point, to_exhaust * faces[i + k], to_exhaust * faces[i + (k + 1) % 3])
				if not best.is_finite() or on_edge.distance_squared_to(point) < best.distance_squared_to(point):
					best = on_edge
	return best
