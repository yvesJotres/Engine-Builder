class_name ClipCheck
extends RefCounted

# Does any part of the model sit inside any other part? This is the whole-bike version of ExhaustClearance: every mesh is
# sampled at its vertices, every other mesh is reduced to the solid it is drawn with (cylinder -> capsule, box -> oriented
# box, torus -> disc), and a vertex that lands inside another solid is a clip unless the pair is on the
# allow-list as a joint.
#
# The allow-list is the design: a nut grips a stud, a brake hose banjo sits in its master cylinder, a header starts inside
# its own port. Everything else has to be clear, and "it looked fine in the viewport" is not a measurement.
#
# Sampling is by vertex, because every mesh here is dense enough for that to be honest: a cylinder has 16-20 segments, a
# swept arm has its ring corners. It cannot see two surfaces crossing in the middle of a long thin face - if that matters,
# sample edges too, and say so.

const CELL := 0.6 # spatial hash granularity, scene units
const MAX_SAMPLES := 3000 # per mesh; longer meshes are sampled evenly


# Scans everything under the given roots. Returns {"pairs": [{a, b, worst, count, at}], "checked": n}.
#   allowed: Array of [prefixA, prefixB] pairs that are meant to overlap, matched on node path.
#   across_only: compare parts belonging to different roots only. Every root is an assembly - engine, chassis, exhaust,
#     tank - and inside an assembly parts are nested by design: a piston sits in its bore, a flame fills its chamber, a
#     tread block wraps its carcass. Clipping BETWEEN assemblies is what this is for.
static func scan(roots: Array, allowed: Array = [], across_only := true) -> Dictionary:
	var solids := []
	var group_of := {}
	for i in roots.size():
		_gather_solids(roots[i], solids)
		# every mesh belongs to an assembly, not just the ones solid enough to be a container, or an unnamed surface
		# would compare as if it belonged to no assembly at all
		for node in roots[i].find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi != null and mi.mesh != null:
				group_of[_path_of(roots[i], mi)] = i
	var grid := _grid(solids)
	var pairs := {}
	var checked := 0
	for root in roots:
		for node in root.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			# stable identity: the assembly name plus the path inside it. Godot's own paths carry an instance id
			# (@Node3D@15), which changes every run and would make a baseline worthless.
			var path := _path_of(root, mi)
			for sample in _samples(mi):
				checked += 1
				var key := _cell(sample)
				for offset in _neighbour_offsets():
					if not grid.has(key + offset):
						continue
					for solid in grid[key + offset]:
						if solid["path"] == path:
							continue
						if across_only and int(group_of.get(path, -1)) == int(group_of.get(solid["path"], -2)):
							continue
						if _allowed(path, solid["path"], allowed):
							continue
						var depth: float = _inside(solid, sample)
						if depth <= 0.004: # 0.4 mm: joints are drawn touching
							continue
						_record(pairs, path, solid["path"], depth, sample)
	return {"pairs": _sorted(pairs), "checked": checked}


static func _record(pairs: Dictionary, a: String, b: String, depth: float, at: Vector3) -> void:
	var key := a if a < b else b
	var other := b if a < b else a
	if not pairs.has(key + "|" + other):
		pairs[key + "|" + other] = {"a": key, "b": other, "worst": 0.0, "count": 0, "at": at}
	var entry: Dictionary = pairs[key + "|" + other]
	entry["count"] = int(entry["count"]) + 1
	if depth > float(entry["worst"]):
		entry["worst"] = depth
		entry["at"] = at


static func _sorted(pairs: Dictionary) -> Array:
	var out := []
	for key in pairs.keys():
		out.append(pairs[key])
	out.sort_custom(func(x, y): return float(x["worst"]) > float(y["worst"]))
	return out


static func _allowed(a: String, b: String, allowed: Array) -> bool:
	for rule in allowed:
		var first: String = str(rule[0])
		var second: String = str(rule[1])
		if (a.contains(first) and b.contains(second)) or (a.contains(second) and b.contains(first)):
			return true
	return false


static func _path_of(root: Node, mi: Node) -> String:
	var path := "%s/%s" % [str(root.name), str(root.get_path_to(mi))]
	# unnamed nodes carry a per-run instance id (@MeshInstance3D@163), which would make any baseline useless; they
	# collapse to @anon so the pair still names the parent it belongs to
	var re := RegEx.new()
	re.compile("@[A-Za-z0-9_]+@[0-9]+")
	return re.sub(path, "@anon", true)


static func _gather_solids(root: Node, out: Array) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var solid := _solid_of(mi)
		if not solid.is_empty():
			solid["path"] = _path_of(root, mi)
			out.append(solid)


static func _solid_of(mi: MeshInstance3D) -> Dictionary:
	var path := str(mi.name)
	if mi.mesh is CylinderMesh:
		var shape := mi.mesh as CylinderMesh
		var axis: Vector3 = (mi.global_transform.basis * Vector3.UP).normalized()
		# the node's scale is part of the solid: the combustion flame is a unit cylinder scaled to 1 mm when it is idle,
		# and reading the mesh radius alone made it a metre-wide container that swallowed the exhaust
		var node_scale: Vector3 = mi.global_transform.basis.get_scale()
		var half: float = shape.height * 0.5 * absf(node_scale.y)
		var a := mi.global_position - axis * half
		var b := mi.global_position + axis * half
		var r: float = shape.top_radius * maxf(absf(node_scale.x), absf(node_scale.z))
		return {"kind": "capsule", "path": path, "a": a, "b": b, "radius": r, "box": _capsule_box(a, b, r)}
	if mi.has_meta("tyre_radius"):
		var tyre_half: float = float(mi.get_meta("tyre_width")) * 0.5
		var tyre_r: float = float(mi.get_meta("tyre_radius"))
		var tyre_box := AABB(mi.global_position - Vector3(tyre_half, tyre_r, tyre_r),
			Vector3(tyre_half * 2.0, tyre_r * 2.0, tyre_r * 2.0))
		return {"kind": "disc", "path": path, "centre": mi.global_position, "outer": tyre_r,
			"half_width": tyre_half, "box": tyre_box}
	if mi.mesh is TorusMesh:
		var torus := mi.mesh as TorusMesh
		var half_width: float = mi.mesh.get_aabb().size.y * absf(mi.scale.y) * 0.5
		var box := AABB(mi.global_position - Vector3(half_width, torus.outer_radius, torus.outer_radius),
			Vector3(half_width * 2.0, torus.outer_radius * 2.0, torus.outer_radius * 2.0))
		return {"kind": "disc", "path": path, "centre": mi.global_position, "outer": torus.outer_radius,
			"half_width": half_width, "box": box}
	if mi.mesh is BoxMesh:
		# Index by world bounds, but test against the actual rotated box. The
		# corners of the world AABB can hang well below a tilted oil pan.
		var xf := mi.global_transform
		var local := mi.mesh.get_aabb()
		var scale := xf.basis.get_scale().abs()
		return {"kind": "box", "path": path, "box": xf * local,
			"rotation": xf.basis.orthonormalized().transposed(), "centre": xf * local.get_center(),
			"bounds": AABB(-local.size * scale * 0.5, local.size * scale)}
	# Anything else is a surface - a tread ring, a swept arm, a rotor - and its bounding box is not its shape. Treating
	# the tread's AABB as solid made every part near the wheel look like it was inside the tyre, so those meshes are only
	# tested as samplers, never as containers.
	return {}


static func _capsule_box(a: Vector3, b: Vector3, r: float) -> AABB:
	var box := AABB(a, Vector3.ZERO)
	box = box.expand(b)
	return box.grow(r)


static func _samples(mi: MeshInstance3D) -> Array:
	var arrays: Array = mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var out := []
	var stride := maxi(1, int(ceil(float(verts.size()) / float(MAX_SAMPLES))))
	for i in range(0, verts.size(), stride):
		out.append(mi.global_transform * verts[i])
	return out


static func _cell(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x / CELL), floori(p.y / CELL), floori(p.z / CELL))


static func _neighbour_offsets() -> Array:
	return [Vector3i.ZERO] # solids are inserted into every cell their bounds touch, so the own cell is enough


static func _grid(solids: Array) -> Dictionary:
	var grid := {}
	for solid in solids:
		var box: AABB = solid["box"]
		var lo := _cell(box.position)
		var hi := _cell(box.position + box.size)
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				for z in range(lo.z, hi.z + 1):
					var key := Vector3i(x, y, z)
					if not grid.has(key):
						grid[key] = []
					grid[key].append(solid)
	return grid


static func _inside(solid: Dictionary, point: Vector3) -> float:
	var box: AABB = solid["box"]
	if not box.has_point(point):
		return -1.0
	match solid["kind"]:
		"capsule":
			var ab: Vector3 = solid["b"] - solid["a"]
			var denom := ab.dot(ab)
			var t: float = 0.0 if denom < 1e-9 else clampf((point - solid["a"]).dot(ab) / denom, 0.0, 1.0)
			return float(solid["radius"]) - point.distance_to(solid["a"] + ab * t)
		"disc":
			var dx: float = absf(point.x - solid["centre"].x)
			var radial: float = Vector2(point.y - solid["centre"].y, point.z - solid["centre"].z).length()
			var out: float = maxf(0.0, radial - float(solid["outer"]))
			var side: float = maxf(0.0, dx - float(solid["half_width"]))
			return -Vector2(out, side).length()
		"box":
			return -_box_signed_distance(solid.rotation * (point - solid.centre), solid.bounds)
		_:
			return -_box_signed_distance(point, box)


static func _box_signed_distance(p: Vector3, box: AABB) -> float:
	var centre := box.get_center()
	var half := box.size * 0.5
	var q := Vector3(absf(p.x - centre.x) - half.x, absf(p.y - centre.y) - half.y, absf(p.z - centre.z) - half.z)
	var outside := Vector3(maxf(q.x, 0.0), maxf(q.y, 0.0), maxf(q.z, 0.0)).length()
	var inside: float = minf(maxf(q.x, maxf(q.y, q.z)), 0.0)
	return outside + inside
