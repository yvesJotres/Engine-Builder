class_name TriBox
extends RefCounted

# Exact triangle-against-box overlap (separating axis test, Akenine-Moller), shared by the fit tests that check a part against
# the triangles of everything else on the bike: a bounding box round a diagonal frame tube would be a false alarm, this is not.


# True when triangle (a, b, c) and the box with this centre and half extents overlap.
static func intersects(a: Vector3, b: Vector3, c: Vector3, centre: Vector3, half: Vector3) -> bool:
	var v0 := a - centre
	var v1 := b - centre
	var v2 := c - centre
	var edges := [v1 - v0, v2 - v1, v0 - v2]
	var axes := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	# nine edge cross-product axes
	for e in edges:
		for ax in axes:
			var axis: Vector3 = (e as Vector3).cross(ax)
			if axis.length_squared() < 1e-14:
				continue
			var p0 := axis.dot(v0)
			var p1 := axis.dot(v1)
			var p2 := axis.dot(v2)
			var r := half.x * absf(axis.x) + half.y * absf(axis.y) + half.z * absf(axis.z)
			if minf(p0, minf(p1, p2)) > r or maxf(p0, maxf(p1, p2)) < -r:
				return false
	# the three box face axes
	if minf(v0.x, minf(v1.x, v2.x)) > half.x or maxf(v0.x, maxf(v1.x, v2.x)) < -half.x:
		return false
	if minf(v0.y, minf(v1.y, v2.y)) > half.y or maxf(v0.y, maxf(v1.y, v2.y)) < -half.y:
		return false
	if minf(v0.z, minf(v1.z, v2.z)) > half.z or maxf(v0.z, maxf(v1.z, v2.z)) < -half.z:
		return false
	# the triangle's own plane
	var n := (v1 - v0).cross(v2 - v0)
	var d := n.dot(v0)
	var r := half.x * absf(n.x) + half.y * absf(n.y) + half.z * absf(n.z)
	return absf(d) <= r


# [{"name": node path, "xf": world transform, "faces": triangle list}] of every visible mesh under root_node whose world
# bounding box meets limit. Meshes from MeshInstance3D and from root CSG shapes both count.
static func collect(root_node: Node, into: Array, limit: AABB) -> void:
	for n in root_node.find_children("*", "Node3D", true, false):
		var node := n as Node3D
		if not node.is_visible_in_tree():
			continue
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var world_box := node.global_transform * (node as MeshInstance3D).get_aabb()
			if world_box.intersects(limit):
				into.append({"name": str(node.get_path()), "xf": node.global_transform, "faces": (node as MeshInstance3D).mesh.get_faces()})
		elif node is CSGShape3D and (node as CSGShape3D).is_root_shape():
			# get_meshes() is a flat list: transform, mesh, transform, mesh, ...
			var listed: Array = (node as CSGShape3D).get_meshes()
			for i in range(0, listed.size() - 1, 2):
				var mesh := listed[i + 1] as Mesh
				if mesh == null:
					continue
				var xf: Transform3D = node.global_transform * (listed[i] as Transform3D)
				if (xf * mesh.get_aabb()).intersects(limit):
					into.append({"name": str(node.get_path()), "xf": xf, "faces": mesh.get_faces()})
