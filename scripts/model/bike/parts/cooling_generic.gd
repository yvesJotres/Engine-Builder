extends RefCounted

# The radiator of every liquid-cooled bike without its own traced one (the R1M has cooling_r1m.gd).
# Layout (flat core, a tank each side, cap on the right tank, hot hose in at the left, return out low on the right) follows the R1M
# radiator in Cycle World photo 08 and Yamaha recall M2015-013R. SOURCED: core depth 26 mm (H2/H2R and TRX520 replacement listings).
# ESTIMATE: everything else, including width and height. It is a generic part, not any one bike's. See docs/engine_block_references.md.

const R1M := preload("res://scripts/model/engine/engine_r1m.gd")
const Core := preload("res://scripts/model/bike/parts/cooling_r1m.gd")
const MM := Units.MM_TO_SCENE

const DEPTH := 26.0
const TANK := 24.0 # across
const GAP := 14.0 # behind the radiator, to the nearest engine or exhaust part
const AIR_COOLED := ["harley_sportster_883"]
# Where the search below finds no clear way: [tank end, bend, casting end] in [across, ahead, up] mm, found by a skin-clearance search.
const ROUTES := {
	"honda_trx520/RadiatorLowerHose": [[-120.5, 265.9, 223.0], [-90.4, 206.9, 258.0], [-73.6, 162.0, 271.2]],
	"kawasaki_ninja_150rr/RadiatorUpperHose": [[91.5, 143.5, 187.7], [137.3, 109.5, 112.7], [64.8, 65.9, 33.5]],
	"yamaha_rd350/RadiatorUpperHose": [[110.3, 123.8, 203.7], [110.3, 64.8, 128.7], [110.3, 33.1, 65.0]],
}


static func core_size(spec: EngineSpec) -> Vector2:
	var given: Variant = spec.get("radiator_core_mm") # null where the spec has no such field
	if given != null and given.size() == 3:
		return Vector2(given[0], given[1])
	return Vector2(256.0, 218.0) * pow(spec.displacement_cc / 998.0, 0.25)


static func wanted(spec: EngineSpec, preset_id: String) -> bool:
	return spec.vehicle_type != "car" and preset_id != R1M.PRESET and preset_id not in AIR_COOLED


# Call after the exhaust is built: the radiator stands just ahead of whatever is in its way.
static func build(bike: Node3D, engine: Node3D, exhaust: Node3D, spec: EngineSpec, preset_id: String) -> void:
	var old := bike.get_node_or_null("Radiator")
	if old != null:
		bike.remove_child(old)
		old.free()
	if not wanted(spec, preset_id):
		return
	var frame := Node3D.new()
	frame.name = "Radiator"
	frame.position = engine.crank_position()
	bike.add_child(frame)
	var size := core_size(spec)
	var half := size.x * 0.5
	var reach := half + TANK + 4.0
	# only what is near enough to matter: the whole bike is far too many triangles to walk
	var near := AABB(Vector3(-reach - 110.0, -60.0, -200.0) * MM, Vector3(2.0 * reach + 220.0, size.y + 360.0, 800.0) * MM)
	var faces := _faces(frame, [engine, exhaust], near) # engine and exhaust triangles, in this node's frame
	var structure := _faces(frame, [bike], near)
	var low := 110.0
	var ahead := 0.0
	var fewest := 1 << 30
	for height: float in [110.0, 90.0, 130.0, 70.0, 150.0]: # ESTIMATE: above the front tyre and the sump
		var front := 0.0
		for i in range(0, faces.size(), 3):
			var box := _bounds(faces, i)
			if box.end.x > -reach * MM and box.position.x < reach * MM and box.end.y > (height - 8.0) * MM and box.position.y < (height + size.y + 30.0) * MM:
				front = maxf(front, box.end.z)
		for forward: float in [0.0, 15.0, 30.0]:
			var at := front / MM + GAP + DEPTH * 0.5 + forward
			var space := AABB(Vector3(-reach, height - 8.0, at - DEPTH * 0.5) * MM, Vector3(reach * 2.0, size.y + 16.0, DEPTH) * MM)
			var hits := 0 # frame parts in the way
			for i in range(0, structure.size(), 3):
				if space.intersects(_bounds(structure, i)):
					hits += 1
			if hits < fewest:
				fewest = hits
				low = height
				ahead = at
	var high := low + size.y
	var alu := Materials.alu()
	var steel := Materials.steel()
	var rubber := Materials.rubber()
	R1M._part(frame, "RadiatorCore", Core._core(half + 2.0, [low, high], [ahead, ahead], 0.0, DEPTH, 7.0, 2.0, 4.0), Materials.named("canister"))
	var tank := [[ahead - DEPTH * 0.5, low - 6], [ahead + DEPTH * 0.5, low - 6], [ahead + DEPTH * 0.5, high + 6], [ahead - DEPTH * 0.5, high + 6]]
	for side: float in [-1.0, 1.0]:
		R1M._part(frame, "RadiatorTankRight" if side < 0.0 else "RadiatorTankLeft",
			R1M.slab(tank, minf(side * half, side * (half + TANK)), maxf(side * half, side * (half + TANK)), 5.0, 0), alu)
	var cap_x := -half * 0.6 # inboard of the frame's side members
	R1M._tube(frame, "RadiatorNeck", [[cap_x, ahead, high + 4], [cap_x, ahead, high + 18]], 10.0, alu)
	R1M._tube(frame, "RadiatorCap", [[cap_x, ahead, high + 18], [cap_x, ahead, high + 26]], 15.0, steel)
	_build_stays(frame, bike, half, high, ahead, steel, rubber)
	# hot hose from the engine into the left tank, return from the right tank; each ends on the casting it reaches
	var all := TriangleMesh.new()
	var casings := TriangleMesh.new()
	var shells: Array = engine._covers.filter(func(node: Variant) -> bool: return node is MeshInstance3D)
	var shell_faces := PackedVector3Array()
	for part: MeshInstance3D in shells:
		shell_faces.append_array(_clip(_to(frame, part) * part.mesh.get_faces(), near))
	# the block and head castings are CSG boxes: a hose may land on them too
	for part: CSGBox3D in engine.find_children("Casting", "CSGBox3D", true, false):
		var box := BoxMesh.new()
		box.size = part.size
		for p: Vector3 in _to(frame, part) * box.get_faces():
			shell_faces.append(p)
			faces.append(p)
	all.create_from_faces(faces)
	casings.create_from_faces(shell_faces)
	var bore_r := 12.0 * pow(spec.displacement_cc / 998.0, 0.25) # ESTIMATE: hose radius shrinks with the engine
	for hose: Array in [["RadiatorUpperHose", 1.0, high - 35.0], ["RadiatorLowerHose", -1.0, low + 25.0]]:
		var side: float = hose[1]
		var out := Vector3.ZERO
		var end := {"score": INF}
		var fixed: Array = ROUTES.get("%s/%s" % [preset_id, hose[0]], [])
		if not fixed.is_empty():
			R1M._cable(frame, hose[0], fixed, bore_r, rubber)
			var tank_end: Array = fixed[0]
			R1M._tube(frame, "%sClamp" % hose[0], [[tank_end[0], tank_end[1] - 6.0, tank_end[2]], [tank_end[0], tank_end[1] - 14.0, tank_end[2]]], bore_r + 1.5, steel)
			continue
		for slide: float in [0.0, 30.0, 60.0, 90.0, -15.0, 120.0, 150.0]: # down the tank from the usual outlet (up for the low one)
			var at := Vector3(side * (half + TANK * 0.5), ahead - DEPTH * 0.5, hose[2] - slide * side)
			var found := _reach(all, casings, at)
			var clamp_box := AABB(Vector3(at.x - 14.0, at.z - 14.0, at.y - 11.0) * MM, Vector3(28, 28, 10) * MM)
			for triangles: PackedVector3Array in [structure, faces]:
				for i in range(0, triangles.size(), 3):
					if clamp_box.intersects(_bounds(triangles, i)):
						found.score += 10.0
						break
			if found.score < end.score:
				out = at
				end = found
			if end.score == 0.0:
				break
		var to: Vector3 = end.point
		R1M._cable(frame, hose[0], [[out.x, out.y + 4.0, out.z], [end.via.x, end.via.y, end.via.z], [to.x, to.y, to.z]], bore_r, rubber)
		if end.score < 10.0: # no room for a clamp beside a frame member
			R1M._tube(frame, "%sClamp" % hose[0], [[out.x, out.y - 2.0, out.z], [out.x, out.y - 10.0, out.z]], bore_r + 1.5, steel)


# A stay from the top of each tank to the nearest frame member, on a rubber bush.
static func _build_stays(frame: Node3D, bike: Node3D, half: float, high: float, ahead: float, steel: Material, rubber: Material) -> void:
	var faces := PackedVector3Array()
	for part: MeshInstance3D in bike.find_children("Frame*", "MeshInstance3D", true, false):
		if part.mesh != null:
			faces.append_array(_to(frame, part) * part.mesh.get_faces())
	var members := TriangleMesh.new()
	if faces.is_empty() or not members.create_from_faces(faces):
		push_warning("Radiator has no frame to hang from")
		return
	for side: float in [-1.0, 1.0]:
		var top := [side * (half + TANK * 0.5), ahead, high + 4.0]
		var start := Vector3(top[0], top[2], top[1]) * MM
		var best := Vector3.INF
		for x: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			for y: float in [-1.0, -0.5, 0.0, 0.5, 1.0, 2.0]:
				for z: float in [1.0, 0.0, -0.5, -1.0, -2.0]:
					if x == 0.0 and y == 0.0 and z == 0.0:
						continue
					var hit := members.intersect_segment(start, start + Vector3(x, y, z).normalized() * 400.0 * MM)
					if not hit.is_empty() and start.distance_to(hit.position) < start.distance_to(best):
						best = hit.position
		if best == Vector3.INF:
			push_warning("Radiator stay found no frame member")
			continue
		var end := best / MM
		var name_end := "Right" if side < 0.0 else "Left"
		R1M._cable(frame, "RadiatorStay" + name_end, [top, [end.x, end.z, end.y]], 4.0, steel)
		if start.distance_to(best) > 20.0 * MM: # closer than that the bush would sit inside the member
			R1M._tube(frame, "RadiatorStayBush" + name_end, [[top[0], top[1], high + 2.0], [top[0], top[1], high + 10.0]], 9.0, rubber)


# Back from `from` ([across, ahead, up] mm) to a casing: the first way the whole hose is clear, else the least obstructed one.
# Falls back to any engine part, so a hose never ends in the air. score: blocked rays of five.
static func _reach(all: TriangleMesh, casings: TriangleMesh, from: Vector3) -> Dictionary:
	var out := Vector3(from.x, from.z, from.y) * MM
	var best := {"point": Vector3(from.x, from.y - 60.0, from.z), "via": Vector3(from.x, from.y - 12.0, from.z), "score": 100.0}
	for bend: Vector3 in [Vector3(0, 0, -14), Vector3(0, -12, -45), Vector3(0, 35, -35), Vector3(0, -55, -30), Vector3(-45, -10, -30), Vector3(45, -10, -30), Vector3(0, -95, -45), Vector3(0, 70, -55), Vector3(-90, 0, -40)]:
		var start := out + bend * MM
		var lead := _blocked(all, out, start) # the piece between the tank and the bend
		if lead >= best.score:
			continue
		for surface: TriangleMesh in [casings, all]:
			for inward in [1.0, 0.8, 0.6, 0.4, 0.2, 0.0, 1.2, -0.3, 1.5]:
				for drop in [0.0, -30.0, 30.0, -60.0, 60.0, -90.0, 90.0, 140.0]:
					for depth in [-20.0, 60.0, -90.0]:
						var hit := surface.intersect_segment(start, Vector3(from.x * inward, from.z + drop, depth) * MM)
						if hit.is_empty():
							continue
						var end: Vector3 = hit.position
						var blocked := lead + _blocked(all, start, end - (end - start).normalized() * 9.0 * MM)
						if blocked < best.score:
							var p := end / MM
							var v := start / MM
							best = {"point": Vector3(p.x, p.z, p.y), "via": Vector3(v.x, v.z, v.y), "score": blocked}
						if blocked == 0.0:
							return best
			if best.score < 100.0:
				break
	if best.score == 100.0:
		push_warning("Radiator hose found no engine part to join")
	return best


# How many of five parallel lines, a hose's width apart, cross something between `start` and `end`.
static func _blocked(all: TriangleMesh, start: Vector3, end: Vector3) -> float:
	var blocked := 0.0
	for off: Vector3 in [Vector3.ZERO, Vector3(14, 0, 0), Vector3(-14, 0, 0), Vector3(0, 14, 0), Vector3(0, -14, 0)]:
		if not all.intersect_segment(start + off * MM, end + off * MM).is_empty():
			blocked += 1.0
	return blocked


static func _faces(frame: Node3D, sources: Array, near: AABB) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for source: Node3D in sources:
		for part: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
			if part.mesh == null or frame.is_ancestor_of(part):
				continue
			var to := _to(frame, part)
			var box := to * part.get_aabb()
			if near.encloses(box):
				faces.append_array(to * part.mesh.get_faces())
			elif near.intersects(box):
				faces.append_array(_clip(to * part.mesh.get_faces(), near))
	return faces


# the triangles of `faces` that reach into `near`
static func _clip(faces: PackedVector3Array, near: AABB) -> PackedVector3Array:
	var kept := PackedVector3Array()
	for i in range(0, faces.size(), 3):
		if near.intersects(_bounds(faces, i).grow(0.0001)):
			kept.append_array(faces.slice(i, i + 3))
	return kept


static func _bounds(faces: PackedVector3Array, i: int) -> AABB:
	return AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2])


# `part` in `frame`'s space; works before the nodes are in the tree's transform pass.
static func _to(frame: Node3D, part: Node3D) -> Transform3D:
	return frame.global_transform.affine_inverse() * part.global_transform
