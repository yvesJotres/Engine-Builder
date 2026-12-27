@tool
extends CylinderMesh
# A cylinder with its rims broken. Same size and bounds. Six sides or fewer is a hex, square or cone point: flat sides.

const EDGE := 0.01 # ESTIMATE: 1 mm at most, and no more than SHARE of the radius or length
const SHARE := 0.15

static var _made := {}


func _create_mesh_array() -> Array:
	var key := [top_radius, bottom_radius, height, radial_segments, cap_top, cap_bottom]
	if not _made.has(key):
		if _made.size() > 1024:
			_made.clear()
		_made[key] = _build(top_radius, bottom_radius, height, radial_segments, cap_top, cap_bottom)
	return _made[key]


static func _build(top: float, bottom: float, length: float, count: int, close_top: bool, close_bottom: bool) -> Array:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	var half := length * 0.5
	var cut_top := minf(EDGE, SHARE * minf(top, length)) if close_top else 0.0
	var cut_bottom := minf(EDGE, SHARE * minf(bottom, length)) if close_bottom else 0.0
	var slope := (bottom - top) / maxf(length, 0.00001)
	var up_r := top + slope * cut_top
	var low_r := bottom - slope * cut_bottom
	for i in count:
		var around := [float(i) / count, float(i + 1) / count]
		var rays := around.map(func(share: float) -> Vector3: return Vector3(sin(TAU * share), 0, cos(TAU * share)))
		if i == count - 1:
			rays[1] = Vector3(0, 0, 1)
		var base := points.size()
		for k in 2: # per edge of this side: upper, lower, top rim, bottom rim
			var ray: Vector3 = rays[k]
			var facing: Vector3 = ((rays[0] + rays[1]) as Vector3).normalized() if count <= 6 else ray
			var out := (facing + Vector3.UP * slope).normalized()
			points.append_array([ray * up_r + Vector3.UP * (half - cut_top), ray * low_r - Vector3.UP * (half - cut_bottom),
				ray * (top - cut_top) + Vector3.UP * half, ray * (bottom - cut_bottom) - Vector3.UP * half])
			normals.append_array([out, out, Vector3.UP, Vector3.DOWN])
			for v in 2:
				tangents.append_array([facing.z, 0, -facing.x, 1])
			tangents.append_array([1, 0, 0, 1, -1, 0, 0, 1])
			uvs.append_array([Vector2(around[k], 0), Vector2(around[k], 0.5), Vector2(0.25 + ray.x * 0.25, 0.75 + ray.z * 0.25), Vector2(0.75 + ray.x * 0.25, 0.75 - ray.z * 0.25)])
		var a := base
		var b := base + 4
		order.append_array([a, b, a + 1, b, b + 1, a + 1])
		if close_top and top > 0.0:
			order.append_array([a + 2, b + 2, a, b + 2, b, a])
			points.append(Vector3.UP * half)
			normals.append(Vector3.UP)
			tangents.append_array([1, 0, 0, 1])
			uvs.append(Vector2(0.25, 0.75))
			order.append_array([points.size() - 1, b + 2, a + 2])
		if close_bottom and bottom > 0.0:
			order.append_array([a + 1, b + 1, a + 3, b + 1, b + 3, a + 3])
			points.append(Vector3.DOWN * half)
			normals.append(Vector3.DOWN)
			tangents.append_array([-1, 0, 0, 1])
			uvs.append(Vector2(0.75, 0.75))
			order.append_array([points.size() - 1, a + 3, b + 3])
	# Godot draws the side whose corners run clockwise
	for t in range(0, order.size(), 3):
		var p := points[order[t]]
		var turned := (points[order[t + 1]] - p).cross(points[order[t + 2]] - p)
		if turned.dot(normals[order[t]] + normals[order[t + 1]] + normals[order[t + 2]]) > 0.0:
			var swap := order[t + 1]
			order[t + 1] = order[t + 2]
			order[t + 2] = swap
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = order
	return arrays
