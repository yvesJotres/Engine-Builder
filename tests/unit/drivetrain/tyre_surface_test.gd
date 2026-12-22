extends SceneTree


func _init() -> void:
	for width in [1.1, 1.5, 1.8, 2.0]:
		var radius := 3.1
		var tyre := BikeTyre.build(radius, width, 2.159, StandardMaterial3D.new())
		var tread := tyre.get_node("Tread") as MeshInstance3D
		var floor_mesh := tyre.get_node("TreadFloor") as MeshInstance3D
		var edge: float = width * 0.5 * BikeTyre.TREAD_END
		var shoulders := PackedVector3Array()
		var shell := tyre.mesh.get_faces()
		for i in range(0, shell.size(), 3):
			# A face bridging the two shoulders would fill the groove recess.
			assert(shell[i].y * shell[i + 1].y > 0 and shell[i].y * shell[i + 2].y > 0)
		for vertex in tyre.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if is_equal_approx(absf(vertex.y), edge):
				shoulders.append(vertex)
		assert(shoulders.size() == 2 * BikeTyre.STEPS_AROUND)
		var crown := PackedVector3Array()
		for part in [tread, floor_mesh]:
			var vertices: PackedVector3Array = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for vertex in vertices:
				var radial := Vector2(vertex.x, vertex.z).length()
				assert(radial <= radius + 0.00001)
				if is_zero_approx(vertex.y) and part == floor_mesh:
					assert(is_equal_approx(radial, radius - BikeTyre.TREAD_DEPTH))
				if is_equal_approx(absf(vertex.y), edge):
					crown.append(vertex)
		for shoulder in shoulders:
			var matched := false
			for vertex in crown:
				if shoulder.distance_squared_to(vertex) < 1e-10:
					matched = true
					break
			assert(matched)
		tyre.free()
	print("tyre_surface_test: PASS")
	quit()
