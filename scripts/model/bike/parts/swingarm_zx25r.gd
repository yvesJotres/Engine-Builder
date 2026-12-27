extends RefCounted

# Upper/lower silhouette, relative to the photographed pivot-to-axle line.
# Stations 0 and 8 land on the existing pivot boss and axle housing. The first
# two bays are partly behind the rearsets. See docs/zx25r_swingarm_references.md.
const RIGHT := [[0, 0], [0, 0], [62, -18], [96, 4], [111, 18],
	[100, 21], [75, 10], [42, -11], [0, 0]]
const LEFT := [[0, 0], [0, 0], [30, -35], [35, -32], [34, -32],
	[31, -32], [28, -30], [23, -27], [0, 0]]


static func fit(chassis: Node3D) -> void:
	for side: int in [-1, 1]:
		var arm := chassis.get_node("Swingarm%d" % side) as MeshInstance3D
		var original: Array = arm.get_meta("path")
		var start: Vector3 = original.front()
		var end: Vector3 = original.back()
		var contour := RIGHT if side < 0 else LEFT
		var path: Array = []
		var sections: Array = []
		for i in original.size():
			var station: Vector3 = original[i]
			var fraction := float(i) / float(original.size() - 1)
			station.y = lerpf(start.y, end.y, fraction)
			var width := _section_width(fraction)
			var depth := lerpf(BikeSwingarm.PIVOT_H, BikeSwingarm.AXLE_H, fraction) * BikeSwingarm.PAIR_ARM_SCALE.y
			if i >= 2 and i < contour.size() - 1:
				var edges: Array = contour[i]
				station.y += (edges[0] + edges[1]) * 0.5 * Units.MM_TO_SCENE
				depth = (edges[0] - edges[1]) * Units.MM_TO_SCENE
			path.append(station)
			sections.append(Vector2(width, depth))
		arm.mesh = BikeSwingarm._swept_arm(path, sections)
		arm.set_meta("cover_rail", [path, sections])
		chassis.get_node("AxleHousing%d" % side).material_override = arm.material_override
		chassis.get_node("AxlePlate%d" % side).material_override = arm.material_override


static func add_covers(host: Node3D, material: Material) -> void:
	var chassis := host.get_node("Chassis") as Node3D
	var plastic: BaseMaterial3D = material.duplicate()
	plastic.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rear: Vector3 = host.rear_axle
	var radius: float = host._rear_tire_radius
	var half: float = host._rear_half
	var hugger := SurfaceTool.new()
	hugger.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous := PackedVector3Array()
	for i in 13:
		var along := i / 12.0
		var ring := PackedVector3Array()
		for j in 9:
			var across := j / 4.0 - 1.0
			var angle := deg_to_rad(lerpf(29.0, 60.0 - 8.0 * absf(across), along))
			var shell_r := radius + 0.13 + (0.06 + along * along * 0.26) * (1.0 - absf(across))
			ring.append(rear + Vector3(across * (half + 0.05), sin(angle) * shell_r, cos(angle) * shell_r))
		for j in previous.size() - 1:
			_quad(hugger, previous[j], previous[j + 1], ring[j + 1], ring[j])
		previous = ring
	_finish(chassis, "SwingarmHugger", hugger, plastic)
	for side: int in [-1, 1]:
		var shoulder := rear + Vector3(side * (half + 0.05), sin(deg_to_rad(29.0)) * (radius + 0.13),
			cos(deg_to_rad(29.0)) * (radius + 0.13))
		var mount := _blade_top(chassis, side, shoulder.z + 0.28)
		BikeChassis.add_member(chassis, "SwingarmHuggerStay%d" % side, mount, shoulder, 0.044, material)
	_chain_guard(host, chassis, plastic)


static func _chain_guard(host: Node3D, chassis: Node3D, material: Material) -> void:
	var rear: Vector3 = host.rear_axle
	var drive_side := int(signf(host._chain_x))
	var envelope: float = host._dims.end_r
	var clearance: float = host._dims.pin_half + 0.05
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var front_z: float = rear.z + host._rear_tire_radius * 1.06
	var back_z: float = rear.z - host._rear_radius * 0.52
	var roof_front := _chain_top(host._path, front_z) + envelope + 0.34
	var roof_back := _chain_top(host._path, rear.z) + envelope + 0.38
	var inner: float = host._chain_x - drive_side * clearance
	var outer: float = host._chain_x + drive_side * clearance
	var previous := PackedVector3Array()
	for i in 13:
		var along := i / 12.0
		var z := lerpf(front_z, back_z, along)
		var y := lerpf(roof_front, roof_back, along) + smoothstep(0.82, 1.0, along) * 0.10
		var lip := lerpf(0.30, 0.045, smoothstep(0.82, 1.0, along))
		var ring := PackedVector3Array([Vector3(inner, y - 0.06, z), Vector3(inner, y, z),
			Vector3(outer, y, z), Vector3(outer, y - lip, z)])
		for j in previous.size() - 1:
			_quad(surface, previous[j], previous[j + 1], ring[j + 1], ring[j])
		previous = ring
	# The two outriggers leave the triangular side opening seen above the chain.
	for web: Vector2 in [Vector2(0.14, -0.51), Vector2(0.82, 0.57)]:
		var z := lerpf(front_z, back_z, web.x)
		var mount := _blade_top(chassis, drive_side, z + web.y)
		var y := lerpf(roof_front, roof_back, web.x) - 0.28
		_quad(surface, Vector3(outer, y, z + 0.15), Vector3(outer, y, z - 0.18),
			mount + Vector3(0, 0, -0.11), mount + Vector3(0, 0, 0.11))
	_finish(chassis, "SwingarmChainGuard", surface, material)


static func _chain_top(path: PackedVector2Array, z: float) -> float:
	var top := -INF
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		if z >= minf(a.y, b.y) and z <= maxf(a.y, b.y) and not is_equal_approx(a.y, b.y):
			top = maxf(top, lerpf(a.x, b.x, inverse_lerp(a.y, b.y, z)))
	return top


static func _blade_top(chassis: Node3D, side: int, z: float) -> Vector3:
	var rail: Array = chassis.get_node("Swingarm%d" % side).get_meta("cover_rail")
	var path: Array = rail[0]
	var at := inverse_lerp(path.front().z, path.back().z, z)
	var ring := BikeSwingarm._on_arm(rail, at)
	return ring[0] + Vector3.UP * (ring[1].y * 0.5 - 0.015)


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for point: Vector3 in [a, b, c, a, c, d]:
		surface.add_vertex(point)


static func _finish(parent: Node3D, part: String, surface: SurfaceTool, material: Material) -> void:
	surface.generate_normals()
	var instance := MeshInstance3D.new()
	instance.name = part
	instance.mesh = surface.commit()
	instance.material_override = material
	parent.add_child(instance)


# Preserve the generic casting's transverse envelope. The side photos only
# establish the vertical profile. Width still follows the existing pivot and
# axle packaging around the chain, tyre and brake disc.
static func _section_width(fraction: float) -> float:
	var pivot := BikeSwingarm.PIVOT_W * minf(BikeSwingarm.PAIR_ARM_SCALE.x, BikeSwingarm.PIVOT_CAP)
	var elbow := BikeSwingarm.ELBOW_W * BikeSwingarm.PAIR_ARM_SCALE.x
	var axle := BikeSwingarm.AXLE_W * BikeSwingarm.PAIR_ARM_SCALE.x
	return lerpf(pivot, elbow, fraction / BikeSwingarm.ELBOW_AT) if fraction < BikeSwingarm.ELBOW_AT else lerpf(
		elbow, axle, inverse_lerp(BikeSwingarm.ELBOW_AT, 1.0, fraction))
