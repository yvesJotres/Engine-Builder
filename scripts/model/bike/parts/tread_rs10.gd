class_name TreadRS10
extends RefCounted

# The Bridgestone Battlax RS10 tread: a slick crown with a few separate cuts, unlike the swept panels in BikeTyre.
# Traced from the maker's head-on pictures of the 120/70 front and the 190/55 rear; the number of repeats is counted on a side
# photo of the R1M (docs/tyre_references.md). Each outline runs round one cut on one side of the tyre:
# x is the angle round the wheel in degrees, forward rotation positive, y the distance from the centre line as a share of the
# half width. The other side is the mirror image, half a repeat on.
# shortcut: every cut has a flat floor at BikeTyre.TREAD_DEPTH; slope the wide ends when a groove section is found

const END := 0.85 # the crown skin runs this far out, past the last cut
const REPEATS := {true: 11, false: 6} # front, rear
const STEPS := {true: 11, false: 20} # facets per repeat
const ROWS := 9 # facets from the centre line to END

const FRONT := [
	[Vector2(-23.73, 0.443), Vector2(-21.24, 0.529), Vector2(-19.03, 0.577), Vector2(-17.0, 0.648), Vector2(-15.13, 0.717),
		Vector2(-13.59, 0.781), Vector2(-11.85, 0.851), Vector2(-12.93, 0.781), Vector2(-14.01, 0.704), Vector2(-15.61, 0.640),
		Vector2(-17.26, 0.581), Vector2(-19.08, 0.538), Vector2(-20.61, 0.506), Vector2(-22.44, 0.458)],
	[Vector2(-17.42, 0.149), Vector2(-15.22, 0.207), Vector2(-12.23, 0.270), Vector2(-9.38, 0.265), Vector2(-7.76, 0.282),
		Vector2(-5.12, 0.332), Vector2(-3.07, 0.395), Vector2(-1.31, 0.464), Vector2(-0.06, 0.573), Vector2(1.48, 0.693),
		Vector2(3.17, 0.745), Vector2(4.56, 0.818), Vector2(2.85, 0.701), Vector2(1.03, 0.573), Vector2(-0.42, 0.497),
		Vector2(-1.28, 0.454), Vector2(-2.47, 0.358), Vector2(-3.22, 0.277), Vector2(-5.68, 0.244), Vector2(-7.44, 0.234),
		Vector2(-10.69, 0.209), Vector2(-12.49, 0.207), Vector2(-14.28, 0.177)],
]
const REAR := [
	[Vector2(-25.45, 0.391), Vector2(-17.72, 0.342), Vector2(-14.53, 0.322), Vector2(-11.42, 0.299), Vector2(-5.37, 0.262),
		Vector2(0.56, 0.219), Vector2(6.46, 0.185), Vector2(12.59, 0.147), Vector2(10.79, 0.167), Vector2(7.68, 0.236),
		Vector2(5.18, 0.293), Vector2(2.94, 0.293), Vector2(-1.52, 0.300), Vector2(-6.30, 0.319), Vector2(-9.65, 0.344),
		Vector2(-13.10, 0.390), Vector2(-15.03, 0.414), Vector2(-17.22, 0.446), Vector2(-18.09, 0.475)],
	[Vector2(14.84, 0.804), Vector2(15.53, 0.764), Vector2(17.10, 0.675), Vector2(19.28, 0.579), Vector2(21.62, 0.465),
		Vector2(25.73, 0.344), Vector2(29.18, 0.376), Vector2(33.04, 0.410), Vector2(31.23, 0.421), Vector2(27.35, 0.441),
		Vector2(25.03, 0.466), Vector2(23.00, 0.510), Vector2(20.76, 0.570), Vector2(18.60, 0.640), Vector2(16.97, 0.711),
		Vector2(15.77, 0.773)],
	[Vector2(-10.57, 0.799), Vector2(-9.85, 0.763), Vector2(-6.72, 0.652), Vector2(-6.24, 0.651), Vector2(-6.11, 0.664),
		Vector2(-9.01, 0.762), Vector2(-10.26, 0.813)],
]


static func steps_around(front: bool) -> int:
	return REPEATS[front] * STEPS[front]


# [the crown's skin with the cuts left out, the cuts' floors and walls], round the same axis as BikeTyre's carcass.
static func meshes(outer_r: float, width: float, front: bool) -> Array[ArrayMesh]:
	var half := width * 0.5
	var crown_r := width * BikeTyre.CROWN_RADIUS_SHARE
	var pitch: float = TAU / REPEATS[front]
	# flat map of the crown: x along the circumference, y across, both in scene units
	var cuts: Array[PackedVector2Array] = []
	for outline: Array in (FRONT if front else REAR):
		for side: int in [-1, 1]:
			for turn in [-1, 0, 1, 2]:
				var flat := PackedVector2Array()
				for p: Vector2 in outline:
					flat.append(Vector2((deg_to_rad(p.x) + pitch * (turn + (0.5 if side > 0 else 0.0))) * outer_r, p.y * half * side))
				cuts.append(flat)
	var point := func(p: Vector2, depth: float) -> Vector3:
		var radius := outer_r - depth - crown_r + sqrt(crown_r * crown_r - p.y * p.y)
		return Vector3(cos(p.x / outer_r) * radius, p.y, sin(p.x / outer_r) * radius)
	var normal := func(p: Vector2) -> Vector3:
		var up := sqrt(1.0 - (p.y / crown_r) ** 2)
		return Vector3(cos(p.x / outer_r) * up, p.y / crown_r, sin(p.x / outer_r) * up)
	var skin := [PackedVector3Array(), PackedVector3Array()] # corners and normals, three per triangle
	var floors := [PackedVector3Array(), PackedVector3Array()]
	var cell := Vector2(pitch * outer_r / STEPS[front], half * END / ROWS)
	for i: int in STEPS[front]:
		for j in range(-ROWS, ROWS):
			var low := Vector2(i, j) * cell
			var high := low + cell
			var square := PackedVector2Array([low, Vector2(high.x, low.y), high, Vector2(low.x, high.y)])
			var left: Array[PackedVector2Array] = [square]
			for cut in cuts:
				var next: Array[PackedVector2Array] = []
				for piece in left:
					next.append_array(Geometry2D.clip_polygons(piece, cut))
				left = next
				for piece in Geometry2D.intersect_polygons(square, cut):
					_fill(floors, piece, point, normal, BikeTyre.TREAD_DEPTH)
					for k in piece.size():
						var a := piece[k]
						var b := piece[(k + 1) % piece.size()]
						var mid := (a + b) * 0.5
						if minf(minf(absf(mid.x - low.x), absf(mid.x - high.x)), minf(absf(mid.y - low.y), absf(mid.y - high.y))) < 1e-4:
							continue # the facet's own edge: the cut carries on in the next one
						# the wall faces into the cut
						var inward := (b - a).orthogonal().normalized()
						if not Geometry2D.is_point_in_polygon(mid + inward * 1e-3, piece):
							inward = -inward
						var facing: Vector3 = point.call(mid + inward * 0.01, 0.0) - point.call(mid, 0.0)
						facing = facing.normalized()
						var corners := [point.call(a, 0.0), point.call(b, 0.0), point.call(b, BikeTyre.TREAD_DEPTH), point.call(a, BikeTyre.TREAD_DEPTH)]
						_triangle(floors, [corners[0], corners[1], corners[2]], [facing, facing, facing])
						_triangle(floors, [corners[0], corners[2], corners[3]], [facing, facing, facing])
			for piece in left:
				_fill(skin, piece, point, normal, 0.0)
	return [_repeat(skin, REPEATS[front]), _repeat(floors, REPEATS[front])]


static func _fill(into: Array, piece: PackedVector2Array, point: Callable, normal: Callable, depth: float) -> void:
	var order := Geometry2D.triangulate_polygon(piece)
	for t in range(0, order.size(), 3):
		var corners := []
		var normals := []
		for k in 3:
			corners.append(point.call(piece[order[t + k]], depth))
			normals.append(normal.call(piece[order[t + k]]))
		_triangle(into, corners, normals)


static func _triangle(into: Array, corners: Array, normals: Array) -> void:
	# Godot draws the side whose corners run clockwise
	var turned: Vector3 = (corners[1] - corners[0]).cross(corners[2] - corners[0])
	for k: int in ([0, 2, 1] if turned.dot(normals[0]) > 0.0 else [0, 1, 2]):
		into[0].append(corners[k])
		into[1].append(normals[k])


static func _repeat(piece: Array, times: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	for n in times:
		var turn := Basis(Vector3.UP, -TAU * n / times) # the map's angle runs from +X to +Z
		verts.append_array(Transform3D(turn) * (piece[0] as PackedVector3Array))
		normals.append_array(Transform3D(turn) * (piece[1] as PackedVector3Array))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
