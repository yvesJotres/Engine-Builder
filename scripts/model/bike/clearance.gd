class_name BikeClearance
extends RefCounted

# Is one part of the bike inside another? The swingarm is a casting that wraps the axle and the pivot tube, so "clipping"
# has to mean a vertex of one part ending up inside the solid of another, with the parts that are meant to pass through
# each other named out on purpose.
#
# Other parts are approximated by the primitive they are drawn with: a cylinder is the finite cylinder it really is, a box
# is its AABB, a tyre is a disc, and anything else (the tank shell, a swept mesh) is its AABB. That is coarse, but it is the
# same coarse model the exhaust clearance check uses, and a vertex inside a box that is really a hollow shell still counts
# as suspicious.

const SAMPLE_LIMIT := 4000 # a mesh with more vertices than this is sampled evenly rather than exhaustively


# Every violation of `gate` against the rest of the bike. `allowed` names the parts a gate part may legitimately pass
# through (the axle through an axle housing, the pivot tube through a pivot boss).
static func violations(drivetrain: Node3D, gate_prefixes: Array, allowed_prefixes: Array,
		joint_zones: Array = []) -> Array:
	var gates := []
	var others := []
	for node in drivetrain.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var path := str(drivetrain.get_path_to(mi))
		if _matches(path, gate_prefixes):
			gates.append({"path": path, "node": mi})
		elif not _matches(path, allowed_prefixes):
			others.append(_solid_of(mi))
	var out := []
	for gate in gates:
		var samples := _samples(gate["node"])
		for sample in samples:
			for other in others:
				var depth: float = _inside(other, sample)
				# a joint zone is where two parts are bolted through each other on purpose: the swingarm straddles the
				# frame at the pivot, and nothing is wrong with that
				if depth > 0.0 and _in_zone(joint_zones, other["name"], sample):
					continue
				if depth > 0.005: # half a millimetre: parts are drawn overlapping at a joint
					out.append({"part": gate["path"], "inside": other["name"], "at": sample, "depth": depth})
					break
		if out.size() > 400:
			return out # enough to act on; a report of thousands is noise
	return out


static func _in_zone(zones: Array, other_name: String, point: Vector3) -> bool:
	for zone in zones:
		if not _matches(other_name, zone["of"]):
			continue
		if point.distance_to(zone["at"]) <= float(zone["radius"]):
			return true
	return false


static func _matches(path: String, prefixes: Array) -> bool:
	for prefix in prefixes:
		if path.contains(prefix):
			return true
	return false


static func _samples(mi: MeshInstance3D) -> Array:
	var arrays: Array = mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var out := []
	var stride := maxi(1, int(ceil(float(verts.size()) / float(SAMPLE_LIMIT))))
	for i in range(0, verts.size(), stride):
		out.append(mi.global_transform * verts[i])
	return out


static func _solid_of(mi: MeshInstance3D) -> Dictionary:
	var name := str(mi.name)
	if mi.has_meta("sheath_radius"):
		return {"kind": "sheath", "name": name, "route": mi.get_meta("route"),
			"radius": mi.get_meta("sheath_radius"), "inverse": mi.global_transform.affine_inverse(),
			"box": mi.global_transform * mi.mesh.get_aabb()}
	if mi.mesh is CylinderMesh:
		# the cylinder as it is actually drawn: a flat-ended, possibly tapered tube. A capsule was used before, which is only
		# right for a long thin tube - for a short fat one (the rear hub is 91 mm wide and 130 mm across) the hemispherical
		# end adds the whole radius past each face, so it claimed solid the mesh does not have and everything near the hub
		# looked like it was inside it.
		var shape := mi.mesh as CylinderMesh
		var axis: Vector3 = (mi.global_transform.basis * Vector3.UP).normalized()
		var half: float = shape.height * 0.5
		return {"kind": "cylinder", "name": name, "a": mi.global_position - axis * half,
			"b": mi.global_position + axis * half, "r0": shape.bottom_radius, "r1": shape.top_radius}
	if mi.mesh is TorusMesh:
		var torus := mi.mesh as TorusMesh
		return {"kind": "disc", "name": name, "centre": mi.global_position, "outer": torus.outer_radius,
			"half_width": mi.mesh.get_aabb().size.y * absf(mi.scale.y) * 0.5}
	return {"kind": "box", "name": name, "box": mi.global_transform * mi.mesh.get_aabb()}


# How deep a point sits inside a solid; 0 or less means it is outside.
static func _inside(solid: Dictionary, point: Vector3) -> float:
	match solid["kind"]:
		"sheath":
			var box: AABB = solid["box"]
			if not box.has_point(point):
				return -1.0
			var local: Vector3 = solid["inverse"] * point
			var route: PackedVector3Array = solid["route"]
			var distance := INF
			for i in route.size() - 1:
				var nearest := Geometry3D.get_closest_point_to_segment(local, route[i], route[i + 1])
				distance = minf(distance, local.distance_to(nearest))
			return float(solid["radius"]) - distance
		"cylinder":
			# how deep inside a flat-ended, possibly tapered tube a point is: the nearer of the wall depth and the cap depth
			var ab: Vector3 = solid["b"] - solid["a"]
			var length: float = ab.length()
			if length < 1e-9:
				return float(solid["r0"]) - point.distance_to(solid["a"])
			var t: float = clampf((point - solid["a"]).dot(ab) / (length * length), 0.0, 1.0)
			var wall: float = lerpf(float(solid["r0"]), float(solid["r1"]), t) - point.distance_to(solid["a"] + ab * t)
			var ax: float = (point - solid["a"]).dot(ab) / length
			return minf(wall, minf(ax, length - ax))
		"disc":
			var dx: float = absf(point.x - solid["centre"].x)
			var radial: float = Vector2(point.y - solid["centre"].y, point.z - solid["centre"].z).length()
			var out: float = maxf(0.0, radial - float(solid["outer"]))
			var side: float = maxf(0.0, dx - float(solid["half_width"]))
			return -Vector2(out, side).length()
		_:
			var box: AABB = solid["box"]
			return -_box_signed_distance(point, box)


static func _box_signed_distance(p: Vector3, box: AABB) -> float:
	var centre := box.get_center()
	var half := box.size * 0.5
	var q := Vector3(absf(p.x - centre.x) - half.x, absf(p.y - centre.y) - half.y, absf(p.z - centre.z) - half.z)
	var outside := Vector3(maxf(q.x, 0.0), maxf(q.y, 0.0), maxf(q.z, 0.0)).length()
	var inside: float = minf(maxf(q.x, maxf(q.y, q.z)), 0.0)
	return outside + inside
