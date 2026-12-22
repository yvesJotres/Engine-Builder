extends RefCounted


# Build around local Y. The section runs from the inner lower edge around the outside.
static func build(section: PackedVector2Array, start := 0.0, sweep := TAU, segments := 40,
		shape_point := Callable()) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in section.size() - 1:
		surface.set_smooth_group(row)
		var p := section[row]
		var q := section[row + 1]
		for step in segments:
			var a := Vector2.from_angle(start + sweep * float(step) / segments)
			var b := Vector2.from_angle(start + sweep * float(step + 1) / segments)
			var v0 := Vector3(p.x * a.x, p.y, p.x * a.y)
			var v1 := Vector3(p.x * b.x, p.y, p.x * b.y)
			var v2 := Vector3(q.x * a.x, q.y, q.x * a.y)
			var v3 := Vector3(q.x * b.x, q.y, q.x * b.y)
			if shape_point.is_valid():
				v0 = shape_point.call(v0)
				v1 = shape_point.call(v1)
				v2 = shape_point.call(v2)
				v3 = shape_point.call(v3)
			if p.x > 0.0:
				triangle(surface, v0, v1, v2)
			if q.x > 0.0:
				triangle(surface, v1, v3, v2)
	if sweep < TAU - 0.0001:
		# A split ring also has two machined end faces.
		var cap := section
		if section[0].is_equal_approx(section[-1]):
			cap = section.slice(0, section.size() - 1)
		var indices := Geometry2D.triangulate_polygon(cap)
		surface.set_smooth_group(section.size())
		for step in range(0, indices.size(), 3):
			var a := cap[indices[step]]
			var b := cap[indices[step + 1]]
			var c := cap[indices[step + 2]]
			for angle in [start, start + sweep]:
				var ray := Vector2.from_angle(angle)
				var va := Vector3(a.x * ray.x, a.y, a.x * ray.y)
				var vb := Vector3(b.x * ray.x, b.y, b.x * ray.y)
				var vc := Vector3(c.x * ray.x, c.y, c.x * ray.y)
				if shape_point.is_valid():
					va = shape_point.call(va)
					vb = shape_point.call(vb)
					vc = shape_point.call(vc)
				if angle == start:
					triangle(surface, va, vb, vc)
				else:
					triangle(surface, va, vc, vb)
	surface.generate_normals()
	surface.index()
	return surface.commit()


static func ring(outer: float, inner: float, width: float, start := 0.0, sweep := TAU, segments := 40) -> ArrayMesh:
	var half := width * 0.5
	return build(PackedVector2Array([Vector2(inner, -half), Vector2(outer, -half),
		Vector2(outer, half), Vector2(inner, half), Vector2(inner, -half)]), start, sweep, segments)


static func triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
