extends RefCounted

const MeshFinish := preload("res://scripts/model/parts/mesh_finish.gd")
const EDGE := 0.01 # ESTIMATE: 1 mm off a turned corner at most, see docs/mesh_finish_references.md


# Build around local Y. The section runs from the inner lower edge around the outside.
static func build(section: PackedVector2Array, start := 0.0, sweep := TAU, segments := 40,
		shape_point := Callable()) -> ArrayMesh:
	if not shape_point.is_valid():
		section = _break_corners(section)
	var groups := _smooth_rows(section)
	var whole := sweep >= TAU - 0.0001 # the last step ends on the very points the first began on, so no seam shows
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in section.size() - 1:
		surface.set_smooth_group(groups[row])
		var p := section[row]
		var q := section[row + 1]
		for step in segments:
			var a := Vector2.from_angle(start + sweep * float(step) / segments)
			var b := Vector2.from_angle(start + sweep * float(0 if whole and step == segments - 1 else step + 1) / segments)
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


# Rows that meet at less than the crease angle are one curved skin and share a smooth group.
static func _smooth_rows(section: PackedVector2Array) -> PackedInt32Array:
	var groups := PackedInt32Array([0])
	for row in range(1, section.size() - 1):
		groups.append(groups[-1] + (1 if _turn(section[row - 1], section[row], section[row + 1]) > MeshFinish.CREASE else 0))
	if groups[-1] > 0 and section[0].is_equal_approx(section[-1]) and _turn(section[-2], section[0], section[1]) <= MeshFinish.CREASE:
		var last := groups[-1]
		for row in groups.size():
			if groups[row] == last:
				groups[row] = 0
	return groups


static func _turn(a: Vector2, b: Vector2, c: Vector2) -> float:
	return 0.0 if a.is_equal_approx(b) or b.is_equal_approx(c) else absf(rad_to_deg((b - a).angle_to(c - b)))


# Takes the sharp corner off a turned section. Rows under 2 mm (ring lands, threads, gaskets) keep theirs.
static func _break_corners(section: PackedVector2Array) -> PackedVector2Array:
	var closed := section[0].is_equal_approx(section[-1])
	var last := section.size() - 1
	var out := PackedVector2Array()
	for i in section.size():
		var before := section[i - 1] if i > 0 else section[last - 1]
		var after := section[i + 1] if i < last else section[1]
		var room := minf(section[i].distance_to(before), section[i].distance_to(after))
		if (not closed and (i == 0 or i == last)) or section[i].x <= 0.0 or room < 0.02 or _turn(before, section[i], after) < 60.0:
			out.append(section[i])
			continue
		var cut := minf(EDGE, room * 0.15)
		if i > 0:
			out.append(section[i].move_toward(before, cut))
		if i < last:
			out.append(section[i].move_toward(after, cut))
	if closed and not out[0].is_equal_approx(out[-1]):
		out.append(out[0]) # the first corner's own cut
	return out


static func ring(outer: float, inner: float, width: float, start := 0.0, sweep := TAU, segments := 40) -> ArrayMesh:
	var half := width * 0.5
	return build(PackedVector2Array([Vector2(inner, -half), Vector2(outer, -half),
		Vector2(outer, half), Vector2(inner, half), Vector2(inner, -half)]), start, sweep, segments)


static func triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
