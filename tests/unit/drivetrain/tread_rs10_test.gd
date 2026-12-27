extends SceneTree

# The RS10 tread: skin and cut floors tile the crown with no hole or overlap, and nothing stands outside the tyre.


func _init() -> void:
	for front: bool in [true, false]:
		var width := 1.2 if front else 2.0
		var radius := 2.999 if front else 3.259
		var parts := TreadRS10.meshes(radius, width, front)
		var area := [0.0, 0.0] # over the flat map: angle by width
		for i in 2:
			var faces := parts[i].get_faces()
			assert(faces.size() > 0)
			for k in range(0, faces.size(), 3):
				var flat := []
				for v: Vector3 in [faces[k], faces[k + 1], faces[k + 2]]:
					assert(Vector2(v.x, v.z).length() <= radius + 1e-4)
					flat.append(Vector2(atan2(v.z, v.x), v.y))
				for p in [1, 2]:
					flat[p].x = flat[0].x + wrapf(flat[p].x - flat[0].x, -PI, PI)
				var normal := (faces[k + 1] - faces[k]).cross(faces[k + 2] - faces[k]).normalized()
				var out := Vector3(faces[k].x, 0, faces[k].z).normalized()
				if i == 0 and ((faces[k + 1] - faces[k]).cross(faces[k + 2] - faces[k]).length()) > 0.003 * faces[k].distance_to(faces[k + 1]): # not a sliver under 0.3 mm high
					assert(normal.dot(out) < 0.0, "skin faces out")
				var piece := absf((flat[1] - flat[0]).cross(flat[2] - flat[0])) * 0.5
				var depths := [faces[k], faces[k + 1], faces[k + 2]].map(func(v: Vector3) -> float: return _depth(v, radius, width))
				if i == 0 or depths.min() > BikeTyre.TREAD_DEPTH * 0.9:
					area[i] += piece # walls have a corner at the surface
		var whole := TAU * width * TreadRS10.END
		assert(absf(area[0] + area[1] - whole) < whole * 0.002, "front %s: %f + %f of %f" % [front, area[0], area[1], whole])
		assert(area[1] > whole * 0.01 and area[1] < whole * 0.15, "a few cuts in a slick crown")
	for flanged in [false, true]: # a barrel drawn inside out shows its far wall through its near one
		var faces := BikeRim.barrel_mesh(2.159, 1.524, 0.022, flanged).get_faces()
		var volume := 0.0
		for k in range(0, faces.size(), 3):
			volume -= faces[k].dot(faces[k + 1].cross(faces[k + 2])) / 6.0
		assert(volume > 0.1, "barrel faces out")
	print("tread_rs10_test: PASS")
	quit()


func _depth(v: Vector3, radius: float, width: float) -> float:
	var crown := width * BikeTyre.CROWN_RADIUS_SHARE
	return radius - crown + sqrt(crown * crown - v.y * v.y) - Vector2(v.x, v.z).length()
