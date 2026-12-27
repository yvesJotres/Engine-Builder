extends RefCounted
# How a part's surface is finished: curved skins shade as one surface, true corners stay corners, and sharp stock edges are
# broken. Edges are only ever cut inward, so no part grows. Edge sizes are ESTIMATES: docs/mesh_finish_references.md

const CREASE := 40.0 # degrees between two faces: below this they are one curved surface
const SoftBox := preload("res://scripts/model/parts/soft_box.gd")
const SoftCylinder := preload("res://scripts/model/parts/soft_cylinder.gd")
const CACHE_LIMIT := 1024

static var _cache := {}


# Every plain box, plain cylinder and CSG casting under `root`. Safe to call again.
static func apply(root: Node) -> void:
	for node: Node in root.find_children("*", "GeometryInstance3D", true, false):
		if node is CSGShape3D:
			if node.is_root_shape() and not node.autosmooth:
				node.smoothing_angle = CREASE
				node.autosmooth = true
			if node is CSGBox3D and node.name == "Casting" and not node.has_node("EdgeBreak"):
				_break_edges(node)
			continue
		var mesh: Mesh = null
		if node is MeshInstance3D:
			mesh = node.mesh
		elif node is MultiMeshInstance3D and node.multimesh != null:
			mesh = node.multimesh.mesh
		if mesh == null or mesh.get_script() != null:
			continue
		if mesh is BoxMesh and mesh.subdivide_width + mesh.subdivide_height + mesh.subdivide_depth == 0:
			mesh.set_script(SoftBox)
			mesh.request_update()
		elif mesh is CylinderMesh:
			mesh.set_script(SoftCylinder)
			mesh.request_update()


# The block, head and cam cover castings are cut from a box: keep only what lies inside the same box with broken edges.
static func _break_edges(casting: CSGBox3D) -> void:
	if casting.size[casting.size.min_axis_index()] < 0.1: # a gasket
		return
	var soft := BoxMesh.new()
	soft.size = casting.size
	soft.set_script(SoftBox)
	var inside := CSGMesh3D.new()
	inside.name = "EdgeBreak"
	inside.mesh = soft
	inside.material = casting.material
	inside.operation = CSGShape3D.OPERATION_INTERSECTION
	casting.add_child(inside)
	casting.move_child(inside, 0)


# Commits with normals smoothed over every edge flatter than `crease`. Faces look the way they are wound, or the way their
# given normals point when `given` is set.
static func commit(surface: SurfaceTool, crease := CREASE, given := false) -> ArrayMesh:
	var arrays := surface.commit_to_arrays()
	return _mesh(smooth(wind(arrays) if given else arrays, crease))


# Commits with the normals as given, turning any triangle wound against its own normals.
static func commit_wound(surface: SurfaceTool) -> ArrayMesh:
	return _mesh(wind(surface.commit_to_arrays()))


static func _mesh(arrays: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func smooth(arrays: Array, crease := CREASE) -> Array:
	var key := [hash(arrays[Mesh.ARRAY_VERTEX]), hash(arrays[Mesh.ARRAY_INDEX]), hash(arrays[Mesh.ARRAY_COLOR]), crease]
	if _cache.has(key):
		return _cache[key]
	arrays = _unindexed(arrays)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var faces := PackedVector3Array() # length is the triangle's area, so big faces rule and slivers do not
	var units := PackedVector3Array()
	var corners := PackedFloat32Array() # each corner counts by its angle, so which way a quad is split does not matter
	corners.resize(points.size())
	var around := {}
	for t in points.size() / 3:
		var a := points[t * 3]
		var n := (points[t * 3 + 2] - a).cross(points[t * 3 + 1] - a)
		faces.append(n)
		units.append(n.normalized())
		if n == Vector3.ZERO:
			continue
		for k in 3:
			var at := points[t * 3 + k]
			corners[t * 3 + k] = (points[t * 3 + (k + 1) % 3] - at).angle_to(points[t * 3 + (k + 2) % 3] - at)
			var spot := Vector3i((at * 10000.0).round())
			if around.has(spot):
				around[spot].append(t * 3 + k)
			else:
				around[spot] = [t * 3 + k]
	var limit := cos(deg_to_rad(crease))
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for i in points.size():
		var own := units[i / 3]
		var total := Vector3.ZERO
		for corner: int in around.get(Vector3i((points[i] * 10000.0).round()), []):
			if own.dot(units[corner / 3]) > limit:
				total += faces[corner / 3] * corners[corner]
		normals[i] = total.normalized() if total != Vector3.ZERO else (own if own != Vector3.ZERO else Vector3.UP)
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = null
	return _keep(key, arrays)


static func wind(arrays: Array) -> Array:
	var key := [hash(arrays[Mesh.ARRAY_VERTEX]), hash(arrays[Mesh.ARRAY_INDEX]), hash(arrays[Mesh.ARRAY_NORMAL])]
	if _cache.has(key):
		return _cache[key]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var order := PackedInt32Array(range(points.size())) if arrays[Mesh.ARRAY_INDEX] == null else PackedInt32Array(arrays[Mesh.ARRAY_INDEX])
	for t in range(0, order.size(), 3):
		var a := order[t]
		var b := order[t + 1]
		var c := order[t + 2]
		# Godot draws the side whose corners run clockwise
		if (points[b] - points[a]).cross(points[c] - points[a]).dot(normals[a] + normals[b] + normals[c]) > 0.0:
			order[t + 1] = c
			order[t + 2] = b
	arrays[Mesh.ARRAY_INDEX] = order
	return _keep(key, arrays)


static func _keep(key: Variant, arrays: Array) -> Array:
	if _cache.size() >= CACHE_LIMIT:
		_cache.clear()
	_cache[key] = arrays
	return arrays


static func _unindexed(arrays: Array) -> Array:
	if arrays[Mesh.ARRAY_INDEX] == null:
		return arrays.duplicate()
	var surface := SurfaceTool.new()
	surface.create_from_arrays(arrays)
	surface.deindex()
	return surface.commit_to_arrays()
