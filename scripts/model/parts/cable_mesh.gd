class_name CableMesh
extends RefCounted

# A constant-section sheath with rounded bends. Guide points define the routing
# envelope. Rounding stays inside each bend and preserves both terminal anchors.
static func add(parent: Node3D, part_name: String, points: PackedVector3Array, radius: float, material: Material) -> MeshInstance3D:
	var route := PackedVector3Array()
	for point in points:
		if route.is_empty() or route[-1].distance_squared_to(point) > 0.00001:
			route.append(point)
	if route.size() < 2:
		return null
	var section := _round_bends(route)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 8
	var normal := Vector3.UP
	for i in section.size():
		var prev := section[maxi(0, i - 1)]
		var next := section[mini(i + 1, section.size() - 1)]
		var tangent := (next - prev).normalized()
		if tangent.is_zero_approx():
			tangent = (section[i] - prev).normalized()
		normal -= tangent * tangent.dot(normal)
		if normal.length_squared() < 0.001:
			normal = tangent.cross(Vector3.UP if absf(tangent.y) < 0.9 else Vector3.RIGHT)
		normal = normal.normalized()
		var across := tangent.cross(normal)
		for j in SIDES:
			var angle := TAU * j / SIDES
			var outward := normal * cos(angle) + across * sin(angle)
			surface.set_normal(outward)
			surface.add_vertex(section[i] + outward * radius)
		if i == 0:
			continue
		for j in SIDES:
			var a := (i - 1) * SIDES + j
			var b := (i - 1) * SIDES + (j + 1) % SIDES
			var c := a + SIDES
			var d := b + SIDES
			for index in [a, c, b, b, c, d]:
				surface.add_index(index)
	var sheath := MeshInstance3D.new()
	sheath.name = part_name
	sheath.mesh = surface.commit()
	sheath.material_override = material
	sheath.set_meta("route", section)
	sheath.set_meta("sheath_radius", radius)
	parent.add_child(sheath)
	return sheath


static func _round_bends(points: PackedVector3Array) -> PackedVector3Array:
	var route := PackedVector3Array([points[0]])
	for i in range(1, points.size() - 1):
		var corner := points[i]
		var before := points[i - 1] - corner
		var after := points[i + 1] - corner
		var trim := minf(0.32, minf(before.length(), after.length()) * 0.35)
		var a := corner + before.normalized() * trim
		var b := corner + after.normalized() * trim
		for j in 6:
			var t := j / 5.0
			route.append(a.lerp(corner, t).lerp(corner.lerp(b, t), t))
	route.append(points[-1])
	return route
