extends RefCounted

# The stock 2020 ZX-25R underbelly shell. Section stations are in scene units,
# with z forward of the rear axle and y above Ground.Y. See ZX-25R exhaust references.
const SHELL := [
	[5.46, -0.70, 1.98, 0.34, 0.31],
	[5.24, -0.69, 1.95, 0.69, 0.38],
	[4.97, -0.66, 1.93, 1.16, 0.52],
	[4.45, -0.60, 1.96, 1.31, 0.59],
	[3.92, -0.62, 1.97, 1.27, 0.61],
	[3.53, -0.70, 1.98, 1.09, 0.57],
	[3.28, -0.85, 1.98, 0.77, 0.45],
	[3.13, -0.90, 1.99, 0.42, 0.30],
]
const SEGMENTS := 32
# Five pressings across the underside, counted on the loose K698 assembly.
# Stations, shoulder width and depth are estimated from the photo.
const PRESSING_STATIONS := [4.94, 4.59, 4.24, 3.89, 3.54]
const PRESSING_HALF_WIDTH := 0.075
const PRESSING_DEPTH := 0.042


static func fitted(id: String, spec: EngineSpec, layout: ExhaustLayout) -> bool:
	return (
		id in ["kawasaki_zx25r", "kawasaki_zx25r_se"] and spec.vehicle_type != "car"
		and spec.header == "stock" and spec.exhaust_header_model == "bike"
		and spec.exhaust_catalyst_model == "auto" and spec.catalytic_converter
		and spec.exhaust_route == "underbody" and spec.muffler_style == "stock"
		and spec.underbody_joint == "integrated"
		and not spec.db_killer and spec.slip_on_outlet_mm <= 0.0 and spec.exhaust_outlets != "twin"
		and spec.exhaust_anchors.is_empty() and spec.muffler_diameter_mm <= 0.0 and spec.muffler_length_mm <= 0.0
		and layout.pipes.size() >= 2 and layout.pipes[-2].kind == "muffler"
		and layout.pipes[-2].oval != 1.0 and layout.pipes[-1].kind == "tail"
	)


static func dress(exhaust: Exhaust, layout: ExhaustLayout, rear: Vector3) -> Dictionary:
	var can := layout.pipes[-2]
	var tail := layout.pipes[-1]
	for child: Node in exhaust.get_children():
		var part := str(child.name)
		if (part.begins_with("Pipe_" + can.name.replace(" ", ""))
				or part.begins_with("Pipe_" + tail.name.replace(" ", ""))
				or part in ["ChamberSeam", "OutletShroud", "MufflerBaffle", "MufflerCore"]):
			(child as Node3D).hide()
	var shell := Exhaust._metal(Color("#71665b"), 0.41, 0.68)
	var seam := Exhaust._metal(Color("#4a4039"), 0.53, 0.68)
	var bright := Exhaust._metal(Color("#b8b7ad"), 0.29, 0.76)
	var bore := Exhaust._metal(Color("#252423"), 0.71, 0.30)
	bright.cull_mode = BaseMaterial3D.CULL_DISABLED
	var origin := Vector3(0.0, Ground.Y, rear.z)
	var points := PackedVector3Array()
	for row: Array in SHELL:
		var centre := origin + Vector3(row[1], row[2], row[0])
		points.append(centre)
	exhaust._add_pipe_mesh(can, _surface(_case_rings(origin), true), shell, "_ZX25RCase", points)

	# The two stampings meet at one peripheral weld with a shallow pressed lip.
	var edge := PackedVector3Array()
	for i in SHELL.size():
		edge.append(points[i] + Vector3(SHELL[i][3] + 0.007, 0, 0))
	for i in range(SHELL.size() - 1, -1, -1):
		edge.append(points[i] - Vector3(SHELL[i][3] + 0.007, 0, 0))
	edge.append(edge[0])
	var seam_radii := PackedFloat32Array()
	seam_radii.resize(edge.size())
	seam_radii.fill(0.026)
	exhaust._add_mesh(Exhaust._tube(edge, seam_radii, false), seam, "ZX25RCaseSeam")
	var inlet := can.pts[0]
	exhaust._add_mesh(Exhaust._tube(PackedVector3Array([inlet, points[0]]),
		PackedFloat32Array([can.radii[0] + Exhaust.WALL, 0.34]), false), shell, "ZX25RCaseInlet")

	# The nested lip surrounds an open, recessed round outlet.
	var tip := origin + Vector3(tail.pts[-1].x, 3.05, 2.65)
	var axis := Vector3(-0.59, 0.38, -0.71).normalized()
	var throat := tip - axis * 0.10
	var elbow := points[-2] + Vector3(-0.52, 0.29, 0.11)
	var radius: float = tail.radii[-1]
	var nozzle_path := PackedVector3Array([elbow, tip - axis * 0.38, throat])
	var nozzle_radii := PackedFloat32Array([radius, radius, radius])
	exhaust._add_pipe_mesh(tail, Exhaust._tube(nozzle_path, nozzle_radii, false, Exhaust.WALL), shell, "_ZX25RNozzle", nozzle_path)
	exhaust._add_mesh(Exhaust._tube(nozzle_path, nozzle_radii, false, Exhaust.WALL, true), bore, "ZX25ROutletBore")
	var collar_path := PackedVector3Array([tip - axis * 0.57, tip - axis * 0.40, tip - axis * 0.10,
		tip - axis * 0.05, tip - axis * 0.020, tip])
	var collar_radii := PackedFloat32Array([radius + 0.08, radius + 0.15, radius + 0.17,
		radius + 0.192, radius + 0.184, radius + 0.16])
	exhaust._add_mesh(Exhaust._tube(collar_path, collar_radii, false, 0.055), bright, "ZX25ROutletCollar")
	exhaust._add_mesh(Exhaust._tube(collar_path, collar_radii, false, 0.055, true), bore, "ZX25ROutletCollarBore")
	exhaust._disc(tip, axis, collar_radii[-1], collar_radii[-1] - 0.055, bright, "ZX25ROutletLip")
	exhaust._disc(tip - axis * 0.058, axis, radius + 0.111, radius + 0.067, shell, "ZX25ROutletBezel")
	exhaust._disc(throat, axis, radius, radius - Exhaust.WALL, shell, "ZX25ROutletInnerLip")
	_shield(exhaust, origin, bright)
	return {"tip": tip, "axis": axis}


static func _shield(exhaust: Exhaust, origin: Vector3, steel: Material) -> void:
	# Side section stations from the studio bike and Downloads rear three-quarter still.
	var rows := [[2.88, 3.02, 2.67, 1.64], [3.19, 2.80, 2.19, 1.78],
		[3.56, 2.65, 1.96, 1.91], [4.00, 2.60, 1.86, 1.99],
		[4.47, 2.48, 1.96, 1.98], [4.91, 2.43, 2.14, 1.89],
		[5.18, 2.47, 2.31, 1.70]]
	var rings: Array[PackedVector3Array] = []
	for row: Array in rows:
		var edge := PackedVector3Array()
		for j in 9:
			var t := j / 8.0
			var bow := sin(t * PI) * 0.15
			edge.append(origin + Vector3(-row[3] - bow, lerpf(row[1], row[2], t), row[0]))
		rings.append(edge)
	exhaust._add_mesh(_surface(rings, false), steel, "ZX25RHeatShield")
	for i: int in [2, 5]:
		var at := rings[i][6] + Vector3.LEFT * 0.01
		exhaust._add_mesh(Exhaust._drum(0.052, 0.031), steel, "ZX25RShieldScrew%d" % i, at, Vector3.LEFT)


static func _case_rings(origin: Vector3) -> Array[PackedVector3Array]:
	var stations := PackedFloat32Array()
	for section: Array in SHELL:
		stations.append(section[0])
	for z: float in PRESSING_STATIONS:
		for across: float in [-1.0, -0.47, 0.0, 0.47, 1.0]:
			stations.append(z + across * PRESSING_HALF_WIDTH)
	stations.sort()
	stations.reverse()
	var rings: Array[PackedVector3Array] = []
	var section_index := 0
	for z: float in stations:
		while section_index < SHELL.size() - 2 and z < SHELL[section_index + 1][0]:
			section_index += 1
		var front: Array = SHELL[section_index]
		var rear: Array = SHELL[section_index + 1]
		var share := clampf(inverse_lerp(front[0], rear[0], z), 0.0, 1.0)
		var centre := origin + Vector3(lerpf(front[1], rear[1], share), lerpf(front[2], rear[2], share), z)
		var radius := Vector2(lerpf(front[3], rear[3], share), lerpf(front[4], rear[4], share))
		var depression := 0.0
		for pressing: float in PRESSING_STATIONS:
			depression = maxf(depression, 1.0 - smoothstep(0.026, PRESSING_HALF_WIDTH, absf(z - pressing)))
		rings.append(_shell_ring(centre, radius, depression * PRESSING_DEPTH))
	return rings


static func _shell_ring(centre: Vector3, radius: Vector2, depression: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in SEGMENTS + 1:
		var angle := TAU * i / SEGMENTS
		var x := cos(angle)
		var y := sin(angle)
		var underside := smoothstep(0.20, 0.67, -y)
		ring.append(centre + Vector3(radius.x * signf(x) * pow(absf(x), 0.56),
			radius.y * signf(y) * pow(absf(y), 0.56) + depression * underside, 0))
	return ring


static func _surface(rings: Array[PackedVector3Array], capped: bool) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, rings.size()):
		for j in rings[i].size() - 1:
			for v in [rings[i - 1][j], rings[i - 1][j + 1], rings[i][j],
					rings[i][j], rings[i - 1][j + 1], rings[i][j + 1]]:
				surface.add_vertex(v)
	if capped:
		for end: int in [0, rings.size() - 1]:
			var ring := rings[end]
			var centre := (ring[0] + ring[SEGMENTS / 2]) * 0.5
			for j in SEGMENTS:
				surface.add_vertex(centre)
				surface.add_vertex(ring[j + 1] if end == 0 else ring[j])
				surface.add_vertex(ring[j] if end == 0 else ring[j + 1])
	surface.generate_normals()
	return surface.commit()
