extends SceneTree


func _init() -> void:
	var teeth := 45
	var ring := Sprocket.ring_mesh(teeth, 0.08)
	var vertices: PackedVector3Array = ring.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	assert(vertices.size() == Sprocket.outline(teeth).size() * 24)
	var normals: PackedVector3Array = ring.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	for i in range(0, normals.size(), 24):
		for j in range(12):
			assert(normals[i + j].x * signf(vertices[i + j].x) > 0.999)
		for j in range(12, 24):
			assert(absf(normals[i + j].x) < 0.0001)
			var radial := Vector2(vertices[i + j].y, vertices[i + j].z)
			var normal := Vector2(normals[i + j].y, normals[i + j].z)
			assert(radial.dot(normal) > 0.0 if j < 18 else radial.dot(normal) < 0.0)
	for vertex in vertices:
		assert(Vector2(vertex.y, vertex.z).length() >= Sprocket.ring_inner_radius(teeth) - 0.00001)
		assert(is_equal_approx(absf(vertex.x), 0.04))
	var sprocket := Sprocket.build(teeth, 0.08, null)
	root.add_child(sprocket)
	assert(sprocket.has_node("WheelCarrier"))
	for i in 6:
		var bolt := sprocket.get_node("MountingBolt%d" % i) as MeshInstance3D
		var arm := sprocket.get_node("CarrierArm%d" % i) as MeshInstance3D
		var distance := Vector2(bolt.position.y, bolt.position.z).length()
		var arm_outer := Vector2(arm.position.y, arm.position.z).length() + (arm.mesh as BoxMesh).size.y * 0.5
		var nut := sprocket.get_node("SprocketNut%d" % i) as MeshInstance3D
		assert(absf(distance + (nut.mesh as CylinderMesh).top_radius - arm_outer) < 0.0001) # the arm carries the whole nut face
		assert(bolt.position.x + (bolt.mesh as CylinderMesh).height * 0.5 > 0.04)

	await process_frame
	var plate := sprocket.get_node("PerforatedPlate") as CSGCombiner3D
	var mesh: Mesh = plate.get_meshes()[1]
	var r := Sprocket.pitch_radius(teeth)
	assert(not intersects(mesh, Vector3(-1, 0, 0), Vector3(1, 0, 0)))
	assert(not intersects(mesh, Vector3(-1, r * 0.56, 0), Vector3(1, r * 0.56, 0)))
	assert(intersects(mesh, Vector3(-1, r * 0.56 * cos(PI / 6.0), r * 0.56 * sin(PI / 6.0)), Vector3(1, r * 0.56 * cos(PI / 6.0), r * 0.56 * sin(PI / 6.0))))

	sprocket.free()
	print("rear sprocket ring: PASS")
	quit()


func intersects(mesh: Mesh, from: Vector3, to: Vector3) -> bool:
	var faces := mesh.get_faces()
	for i in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(from, to, faces[i], faces[i + 1], faces[i + 2]) != null:
			return true
	return false
