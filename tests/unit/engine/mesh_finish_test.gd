extends SceneTree
# Broken edges must not change a part's size, every face must be lit from the side it is drawn, and true corners must stay.

const Finish := preload("res://scripts/model/parts/mesh_finish.gd")
const Revolved := preload("res://scripts/model/parts/revolved_mesh.gd")


func _init() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(1, 2, 0.5)
	var rod := CylinderMesh.new()
	rod.top_radius = 0.2
	rod.bottom_radius = 0.3
	rod.height = 1.0
	var hex := CylinderMesh.new()
	hex.radial_segments = 6
	var host := Node3D.new()
	root.add_child(host)
	for mesh: Mesh in [box, rod, hex]:
		var plain := mesh.get_aabb()
		var part := MeshInstance3D.new()
		part.mesh = mesh
		host.add_child(part)
		Finish.apply(host)
		assert(mesh.get_script() != null, "a plain part is finished")
		var now := mesh.get_aabb() # a taper loses under 0.1 mm of its widest rim to the edge break
		assert(plain.grow(1e-4).encloses(now) and now.grow(0.002).encloses(plain), "%s changed size: %s, was %s" % [mesh.get_class(), now, plain])
		_lit(mesh)
	box.size = Vector3(2, 2, 2)
	assert(box.get_aabb().size.is_equal_approx(Vector3(2, 2, 2)), "a finished box still follows its size")
	assert(_sides(hex) == 6, "a hex keeps six flat sides, has %d" % _sides(hex))
	_lit(Revolved.ring(0.5, 0.3, 0.2))
	assert(Revolved.ring(0.5, 0.3, 0.2).get_aabb().is_equal_approx(AABB(Vector3(-0.5, -0.1, -0.5), Vector3(1, 0.2, 1))), "a ring keeps its size")
	# a fold of 30 degrees shades as one skin, a fold of 90 stays a corner
	for fold: Array in [[30.0, true], [90.0, false]]:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var turned := Vector3(cos(deg_to_rad(fold[0])), -sin(deg_to_rad(fold[0])), 0)
		for p: Vector3 in [Vector3.ZERO, Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3.ZERO, turned, Vector3(0, 0, 1)]:
			surface.add_vertex(p)
		var normals: PackedVector3Array = Finish.commit(surface).surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		assert(normals[0].is_equal_approx(normals[3]) == fold[1], "a %d degree fold" % fold[0])
	print("mesh_finish_test: PASS")
	quit()


func _lit(mesh: Mesh) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
	for t in range(0, order.size(), 3):
		var out := (points[order[t + 2]] - points[order[t]]).cross(points[order[t + 1]] - points[order[t]])
		assert(out.dot(normals[order[t]] + normals[order[t + 1]] + normals[order[t + 2]]) >= -1e-6, "triangle %d is lit from behind" % (t / 3))


func _sides(mesh: Mesh) -> int:
	var seen := {}
	for normal: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]:
		if absf(normal.y) < 0.01:
			seen[Vector3i((normal * 100.0).round())] = true
	return seen.size()
