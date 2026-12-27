extends RefCounted

# Side coordinates are pixels from the 2020 KRT studio profile. The third
# coordinate is an estimated half-width in mm. See zx25r_bodywork_references.md.
const PHOTO_SCALE := 1380.0 / (1980.0 - 593.0)
const TYRE_CLEARANCE := 0.15


static func applies(id: String) -> bool:
	return Presets.oe_parts(id).get("bodywork_model") == "side_ram_air_fairing"


static func build(host: Node3D, se: bool) -> Node3D:
	var body := Node3D.new()
	var paint := _material(Color("#68ab2e") if se else Color("#20232a"), 0.27)
	var graphite := _material(Color("#25282d"), 0.47)
	var trim := _material(Color("#111318"), 0.38)
	var vinyl := _material(Color("#222328"), 0.82)
	var glass := _material(Color(0.22, 0.27, 0.31, 0.68 if se else 0.32), 0.18)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var lamp := _material(Color("#546575"), 0.18)
	lamp.metallic = 0.45
	var reflector := _material(Color("#a8c4d2"), 0.25)
	var tail_lens := _material(Color("#851924"), 0.21)

	# The upper cowl wraps back from the nose. Separate dark housings define the lamps
	# and leave a central ram-air opening.
	_pair(body, "NoseBrow", [[1746, 298, 16], [1852, 342, 116], [1940, 415, 167],
		[2065, 504, 145], [2127, 590, 38], [2015, 549, 147], [1945, 516, 198],
		[1840, 457, 180]], paint, true)
	_pair(body, "HeadlightHousing", [[1915, 511, 207], [2027, 519, 148], [2127, 594, 54],
		[2098, 640, 43], [1990, 612, 157]], trim)
	_pair(body, "HeadlightLens", [[1950, 535, 201], [2021, 541, 157], [2100, 592, 68],
		[2084, 620, 63], [2000, 594, 160]], lamp)
	_pair(body, "HeadlightReflector", [[2018, 553, 157], [2053, 570, 122],
		[2046, 591, 123], [2013, 574, 164]], reflector)
	_pair(body, "NoseChin", [[1975, 613, 184], [2098, 634, 62], [2121, 687, 25],
		[2040, 679, 111], [1962, 658, 198]], paint, true)
	_strip(body, "NoseBridge", [[2074, 542, 46], [2142, 591, 44], [2117, 605, 43]], paint, true)
	_strip(body, "RamIntakeDuct", [[2078, 569, 43], [2110, 609, 42], [2097, 632, 40]], trim, false)
	_strip(body, "Windscreen", [[1796, 285, 75], [1836, 309, 109], [1900, 357, 126],
		[1976, 430, 133], [2041, 486, 87]], glass, false, 35.0)
	_strip(body, "CockpitLiner", [[1700, 497, 116], [1765, 469, 142], [1835, 473, 153],
		[1924, 505, 123], [2040, 579, 61]], trim)
	_cluster(body, trim)
	_pair(body, "NoseSideJoin", [[1708, 511, 206], [1839, 456, 179], [1946, 516, 198],
		[1980, 569, 232], [1840, 549, 233]], trim)

	# The upper and lower panels have a recessed opening beside the radiator.
	_pair(body, "MainCowling", [[1533, 548, 179], [1671, 570, 213], [1812, 505, 227],
		[1977, 560, 232], [2052, 676, 181], [1927, 722, 220], [1814, 850, 241],
		[1638, 817, 259], [1542, 782, 256], [1633, 672, 244]], graphite)
	_pair(body, "SidePanelSpear", [[1624, 585, 230], [1778, 566, 233], [1920, 608, 240],
		[1800, 594, 244], [1700, 610, 248]], paint, true)
	_pair(body, "RadiatorVentLiner", [[1503, 620, 193], [1600, 630, 212], [1564, 731, 215],
		[1499, 841, 216], [1442, 794, 210]], trim)
	_pair(body, "UpperAirGuide", [[1283, 591, 165], [1533, 534, 188], [1775, 496, 217],
		[1878, 550, 219], [1652, 594, 239], [1494, 652, 210], [1369, 654, 203]], graphite)
	_pair(body, "LowerCowling", [[1538, 789, 256], [1814, 846, 241], [1686, 956, 228],
		[1658, 1059, 218], [1670, 1220, 167], [1552, 1217, 147], [1257, 1080, 205],
		[1235, 1030, 226], [1388, 930, 256]], graphite)
	_strip(body, "BellyUndertray", [[1280, 1218, 164], [1450, 1222, 166],
		[1552, 1217, 147], [1670, 1220, 167]], trim, false, -8.0)
	_pair(body, "SidePanelBellyAccent", [[1280, 1028, 228], [1346, 982, 240],
		[1521, 1062, 220], [1597, 1171, 185], [1470, 1124, 200]], paint, true)
	if se:
		_pair(body, "KrtLowerStripe", [[1322, 1058, 223], [1470, 1124, 201],
			[1597, 1171, 186], [1623, 1218, 159], [1462, 1154, 187]],
			_material(Color("#952b2a"), 0.43))
	_pair(body, "KneePanel", [[1110, 592, 106], [1235, 586, 165], [1417, 626, 211],
		[1490, 687, 218], [1339, 721, 201], [1143, 696, 167], [1030, 644, 144]], trim)

	# Tail cross-sections meet the rider pad and close around the undertray.
	_pair(body, "TailCowl", [[448, 382, 48], [594, 390, 103], [736, 418, 115],
		[830, 556, 118], [960, 620, 141], [1127, 696, 157], [923, 697, 149],
		[804, 661, 138], [683, 556, 131], [550, 490, 105]], paint, true)
	if se:
		_pair(body, "TailStripe", [[516, 420, 79], [688, 444, 115], [757, 477, 121],
			[777, 507, 125], [689, 468, 121], [557, 446, 93]], reflector)
	_strip(body, "TailUndertray", [[460, 420, 56], [550, 495, 99], [673, 560, 115],
		[801, 672, 123], [944, 732, 121], [1099, 716, 136]], trim)
	_strip(body, "Taillight", [[466, 405, 62], [494, 441, 77], [541, 474, 86],
		[577, 481, 92]], tail_lens, false, 4.0)
	_loft(body, "RiderSeat", [[810, 537, 605, 119], [855, 554, 623, 132],
		[942, 573, 637, 143], [1019, 575, 628, 136], [1083, 571, 615, 116],
		[1110, 571, 603, 103]], vinyl)
	_loft(body, "TailCowlPillion" if se else "PillionSeat",
		[[468, 383, 427, 50], [534, 388, 454, 84], [640, 395, 470, 105],
		[724, 416, 493, 109], [768, 466, 525, 107]], paint if se else vinyl, se)
	_strip(body, "SeatBridge", [[763, 468, 105], [803, 530, 112],
		[841, 578, 119]], trim)
	_strip(body, "PlateHanger", [[613, 509, 68], [496, 535, 52], [381, 549, 52],
		[340, 608, 76], [298, 729, 82]], trim)

	var front := host.front_axle as Vector3
	var fork: BikeRunningGear = host._running_gear
	var head := BikeForks.head_position(front, fork, host._front_tire_radius) - front
	var rake := deg_to_rad(fork.rake_deg)
	var leg_axis := Vector3(0.0, cos(rake), -sin(rake))
	for side: float in [-1.0, 1.0]:
		var bracket := head + Vector3(side * 0.30, 0.18, 0.85)
		BikeChassis.add_member(body, "NoseHeadMount%d" % int(side),
			head + Vector3(side * 0.12, -0.25, 0.26), bracket, 0.055, trim)
		BikeChassis.add_member(body, "NoseCarrier%d" % int(side), bracket,
			_point(Vector3(1794, 478, 128), side), 0.055, trim)
		BikeChassis.add_member(body, "MirrorStay%d" % int(side), _point(Vector3(1883, 420, 119), side),
			_point(Vector3(1910, 345, 285), side), 0.05, trim)
		var fender_r: float = host._front_tire_radius + TYRE_CLEARANCE
		var fender_half: float = host._front_half + 0.13
		# The fork legs sit aft of the crown on this assembly. Attach at the
		# fender's sides, outboard of the tyre, so no stay crosses its tread.
		var fork_offset: float = host._front_half + fork.fork_leg_offset()
		BikeChassis.add_member(body, "FenderStay%d" % int(side),
			Vector3(side * (fork_offset - fork.fork_foot_radius() + 0.015), 0.0, 0.0)
				+ leg_axis * (BikeForks.FOOT_TOP - 0.16),
			Vector3(side * fender_half, fender_r * 0.97, -fender_r * 0.24), 0.045, trim)
	_pair(body, "MirrorHousing", [[1909, 311, 285], [1951, 298, 333], [1994, 332, 354],
		[1976, 373, 319], [1916, 370, 273]], trim)
	_front_fender(body, host._front_tire_radius, host._front_half, trim)
	return body


static func _cluster(body: Node3D, trim: Material) -> void:
	# First-generation analog tachometer and adjacent LCD from the cockpit frame.
	var cluster := Node3D.new()
	cluster.name = "InstrumentCluster"
	cluster.position = _point(Vector3(1785, 462, 0))
	cluster.rotation.x = deg_to_rad(-49.0)
	body.add_child(cluster)
	_box(cluster, "GaugeCase", Vector3.ZERO, Vector3(1.75, 0.19, 0.93), trim)
	var dial := MeshInstance3D.new()
	dial.name = "TachometerFace"
	var disc := CylinderMesh.new()
	disc.top_radius = 0.39
	disc.bottom_radius = 0.39
	disc.height = 0.045
	disc.radial_segments = 32
	dial.mesh = disc
	dial.position = Vector3(0.39, 0.115, 0)
	dial.material_override = _material(Color("#101217"), 0.32)
	cluster.add_child(dial)
	_box(cluster, "LCD", Vector3(-0.39, 0.123, 0), Vector3(0.58, 0.019, 0.48),
		_material(Color("#596562"), 0.26))
	var ticks := _material(Color("#a7abaa"), 0.57)
	var redline := _material(Color("#a52e25"), 0.57)
	for i in 13:
		var angle := lerpf(deg_to_rad(-130.0), deg_to_rad(130.0), i / 12.0)
		var tick := _box(cluster, "Tick%d" % i,
			Vector3(0.39 + sin(angle) * 0.32, 0.14, cos(angle) * 0.32),
			Vector3(0.016, 0.012, 0.048), redline if i >= 10 else ticks)
		tick.rotation.y = angle


static func _box(parent: Node3D, part: String, centre: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var item := MeshInstance3D.new()
	item.name = part
	item.mesh = box
	item.position = centre
	item.material_override = material
	parent.add_child(item)
	return item


static func _point(row: Vector3, side: float = 1.0) -> Vector3:
	return Vector3(side * row.z, (1364.0 - row.y) * PHOTO_SCALE - 292.9,
		(row.x - 1980.0) * PHOTO_SCALE) * Units.MM_TO_SCENE


static func _pair(body: Node3D, part: String, rows: Array, material: Material, painted := false) -> void:
	var contour := PackedVector2Array()
	for row: Array in rows:
		contour.append(Vector2(row[0], row[1]))
	var triangles := Geometry2D.triangulate_polygon(contour)
	for side: float in [-1.0, 1.0]:
		var vertices := PackedVector3Array()
		for row: Array in rows:
			vertices.append(_point(Vector3(row[0], row[1], row[2]), side))
		_mesh(body, part + ("Left" if side > 0 else "Right"), vertices, triangles, material, painted)


# Each full-width strip has a centre ridge and two outer edges.
static func _strip(body: Node3D, part: String, rows: Array, material: Material, painted := false, crown_mm := 0.0) -> void:
	var rings: Array[PackedVector3Array] = []
	for row: Array in rows:
		var edge := Vector3(row[0], row[1], row[2])
		rings.append(PackedVector3Array([_point(edge, -1), _point(Vector3(row[0], row[1], 0)) + Vector3.UP * crown_mm * Units.MM_TO_SCENE, _point(edge)]))
	_join(body, part, rings, material, painted, false)


static func _loft(body: Node3D, part: String, rows: Array, material: Material, painted := false) -> void:
	var rings: Array[PackedVector3Array] = []
	for row: Array in rows:
		var ring := PackedVector3Array()
		for i in 16:
			var angle := TAU * i / 16.0
			var centre: float = (row[1] + row[2]) * 0.5
			var radius: float = (row[2] - row[1]) * 0.5
			ring.append(_point(Vector3(row[0], centre - radius * sin(angle), row[3] * cos(angle))))
		rings.append(ring)
	_join(body, part, rings, material, painted, true)


static func _front_fender(body: Node3D, radius: float, tyre_half: float, material: Material) -> void:
	var rings: Array[PackedVector3Array] = []
	for i in 24:
		var angle := lerpf(deg_to_rad(57.0), deg_to_rad(126.0), i / 23.0)
		var ring := PackedVector3Array()
		for j in 9:
			var across := j / 4.0 - 1.0
			var r := radius + TYRE_CLEARANCE + 0.10 * (1.0 - across * across)
			ring.append(Vector3(across * (tyre_half + 0.13), sin(angle) * r, cos(angle) * r))
		rings.append(ring)
	_join(body, "FrontFender", rings, material, true, false)


static func _join(body: Node3D, part: String, rings: Array[PackedVector3Array], material: Material, painted: bool, closed: bool) -> void:
	var vertices := PackedVector3Array()
	var triangles := PackedInt32Array()
	var count := rings[0].size()
	for ring in rings:
		vertices.append_array(ring)
	for i in rings.size() - 1:
		for j in count if closed else count - 1:
			var a := i * count + j
			var b := i * count + (j + 1) % count
			triangles.append_array([a, b, a + count, b, b + count, a + count])
	if closed:
		var end := (rings.size() - 1) * count
		for j in range(1, count - 1):
			triangles.append_array([0, j + 1, j, end, end + j, end + j + 1])
	_mesh(body, part, vertices, triangles, material, painted)


static func _mesh(body: Node3D, part: String, vertices: PackedVector3Array, triangles: PackedInt32Array, material: Material, painted: bool) -> void:
	assert(not triangles.is_empty(), part + " has an invalid outline")
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point in vertices:
		surface.add_vertex(point)
	for index in triangles:
		surface.add_index(index)
	surface.generate_normals()
	var panel := MeshInstance3D.new()
	panel.name = part
	panel.mesh = surface.commit()
	panel.material_override = material
	if painted:
		panel.set_meta(&"appearance_part", "body")
	body.add_child(panel)


static func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
