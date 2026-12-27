class_name ChainLink
extends RefCounted

# A roller chain's side plate: a waisted figure-eight, built from tangent circles and extruded along the chain plane.
#
# The shape is exact rather than eyeballed. Two end circles of radius `end_r` sit on the pin centres, pitch/2 either side, and
# two waist circles of radius `waist_r` sit on the centre line at +/-y_waist, each tangent to both end circles. Tangency gives
#
#     y_waist = sqrt((end_r + waist_r)^2 - (pitch/2)^2)
#     theta   = atan2(y_waist, pitch/2)
#
# and theta is the angle at which every arc meets its neighbour, so the perimeter is four arcs with no booleans and no seams.
# If (end_r + waist_r) <= pitch/2 the square root goes imaginary, which means the waist has pinched shut, so the reach is
# clamped just past that and a bad ratio produces a stadium instead of a broken mesh.
#
# Local axes, matching the link basis the chain uses: X is across the bike (plate thickness), Y is the plate's height, Z runs
# along the chain. Scene units.

const ARC_POINTS := 14 # samples per arc


# The plate outline in the height/along-chain plane, going round the shape once:
#   right end -> top waist -> left end -> bottom waist
static func plate_outline(pitch: float, end_r: float, waist_r := -1.0) -> PackedVector2Array:
	var half := pitch * 0.5
	var waist := waist_r if waist_r > 0.0 else end_r * (0.30 / 0.42)
	var reach := maxf(end_r + waist, half * 1.02)
	var y_waist := sqrt(reach * reach - half * half)
	var theta := atan2(y_waist, half)
	var out := PackedVector2Array()
	_arc(out, Vector2(0.0, half), end_r, -theta, theta) # right lobe, round the outside
	_arc(out, Vector2(y_waist, 0.0), waist, -theta, -(PI - theta)) # top waist, into the cutout
	_arc(out, Vector2(0.0, -half), end_r, theta, TAU - theta) # left lobe
	_arc(out, Vector2(-y_waist, 0.0), waist, PI - theta, theta) # bottom waist
	if _signed_area(out) < 0.0: # keep the winding anticlockwise, so the extruded rim faces out
		out.reverse()
	return out


static func _arc(out: PackedVector2Array, centre: Vector2, radius: float, from_angle: float, to_angle: float) -> void:
	for i in ARC_POINTS + 1:
		var a := lerpf(from_angle, to_angle, float(i) / float(ARC_POINTS))
		out.append(centre + Vector2(sin(a), cos(a)) * radius)


static func _signed_area(points: PackedVector2Array) -> float:
	var total := 0.0
	for i in points.size():
		var p := points[i]
		var q := points[(i + 1) % points.size()]
		total += p.x * q.y - q.x * p.y
	return total * 0.5


# The plate solid: the outline extruded by `thickness` along X, with flat faces and a rim per segment.
static func plate_mesh(pitch: float, thickness: float, end_r := -1.0, waist_r := -1.0) -> ArrayMesh:
	var lobe := end_r if end_r > 0.0 else pitch * 0.42
	var outline := plate_outline(pitch, lobe, waist_r)
	var half_t := thickness * 0.5
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var centre := Vector2.ZERO
	for p in outline:
		centre += p
	centre /= float(outline.size())
	for side in [-1.0, 1.0]:
		var normal := Vector3(side, 0.0, 0.0)
		var base := verts.size()
		verts.append(Vector3(side * half_t, centre.x, centre.y))
		normals.append(normal)
		for i in outline.size():
			verts.append(Vector3(side * half_t, outline[i].x, outline[i].y))
			normals.append(normal)
		for i in outline.size():
			var a := base + 1 + i
			var b := base + 1 + (i + 1) % outline.size()
			if side > 0.0:
				indices.append_array([base, a, b])
			else:
				indices.append_array([base, b, a])
	for i in outline.size():
		var p := outline[i]
		var q := outline[(i + 1) % outline.size()]
		var edge := q - p
		if edge.length() < 1e-9:
			continue
		var normal := Vector3(0.0, edge.y, -edge.x).normalized()
		var base := verts.size()
		for corner in [Vector3(-half_t, p.x, p.y), Vector3(half_t, p.x, p.y),
				Vector3(half_t, q.x, q.y), Vector3(-half_t, q.x, q.y)]:
			verts.append(corner)
			normals.append(normal)
		indices.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, preload("res://scripts/model/parts/mesh_finish.gd").smooth(preload("res://scripts/model/parts/mesh_finish.gd").wind(arrays)))
	return mesh


# The pin head washers on the outside of an outer plate, as one flat ring each.
static func pin_boss_mesh(roller_r: float, thickness: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = roller_r * 0.62
	mesh.bottom_radius = roller_r * 0.62
	mesh.height = thickness
	mesh.radial_segments = 12
	return mesh
