@tool
extends BoxMesh
# A box with its edges broken. Same size and bounds. The narrow strips between faces blend from one face to the next.

const EDGE := 0.02 # ESTIMATE: 2 mm at most, and no more than SHARE of the thinnest side
const SHARE := 0.12

static var _made := {}


func _create_mesh_array() -> Array:
	if not _made.has(size):
		if _made.size() > 1024:
			_made.clear()
		_made[size] = _build(size)
	return _made[size]


static func _build(size: Vector3) -> Array:
	var plain := BoxMesh.new()
	plain.size = size
	var arrays := plain.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var cut := minf(EDGE, SHARE * minf(size.x, minf(size.y, size.z)))
	var at := {} # [corner signs, axis of the face] -> vertex
	for i in points.size():
		var corner := points[i].sign()
		at[[corner, normals[i].abs().max_axis_index()]] = i
		points[i] -= (corner - normals[i]) * cut
	arrays[Mesh.ARRAY_VERTEX] = points
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for su: float in [-1.0, 1.0]:
			for sv: float in [-1.0, 1.0]:
				var low := Vector3.ZERO
				low[u] = su
				low[v] = sv
				var high := low
				low[axis] = -1.0
				high[axis] = 1.0
				_face(order, points, low + high, [at[[low, u]], at[[high, u]], at[[high, v]]])
				_face(order, points, low + high, [at[[low, u]], at[[high, v]], at[[low, v]]])
				for corner: Vector3 in ([low, high] if axis == 0 else []):
					_face(order, points, corner, [at[[corner, 0]], at[[corner, 1]], at[[corner, 2]]])
	arrays[Mesh.ARRAY_INDEX] = order
	return arrays


static func _face(order: PackedInt32Array, points: PackedVector3Array, out: Vector3, corners: Array) -> void:
	var turned := (points[corners[1]] - points[corners[0]]).cross(points[corners[2]] - points[corners[0]])
	order.append_array([corners[0], corners[2], corners[1]] if turned.dot(out) > 0.0 else corners)
