class_name ExhaustR1MModel
extends RefCounted
# What the 2015 YZF-R1/R1M's exhaust looks like where it is not a round tube: the box under the swingarm link, the silencer with its end
# cap, the two heat shields, clamps, sensor, valve and brackets. Frame and sources: ExhaustR1M and docs/exhaust_references.md.

const EngineR1M := preload("res://scripts/model/engine/engine_r1m.gd")
const MM := Units.MM_TO_SCENE
# the box's half section, half width and height, bottom to top, at each station from the front flange to the back
const BOX := [
	[-206, [[80, -262], [126, -240], [150, -192], [146, -160], [116, -136], [50, -130]]],
	[-300, [[80, -262], [126, -238], [149, -190], [145, -156], [116, -126], [50, -118]]],
	[-405, [[80, -262], [124, -236], [145, -183], [141, -152], [112, -122], [50, -114]]],
	[-423, [[78, -258], [120, -232], [142, -181], [138, -152], [109, -123], [50, -115]]],
	[-446, [[70, -234], [108, -218], [132, -179], [128, -154], [100, -127], [48, -119]]],
	[-456, [[58, -220], [92, -208], [120, -179], [116, -158], [90, -134], [44, -127]]],
	[-459, [[40, -206], [70, -198], [96, -178], [92, -163], [70, -146], [36, -140]]]]
# the silencer's section in its own frame, [across, v]: the outer face leans in towards the bottom
const CAN := [[-255, 64], [-229, -66], [-166, -66], [-174, 64]]
# lower shield, front to back: top edge, shoulder, crease, bottom edge
const LOWER := [
	[[-138, -300, -84], [-160, -286, -110], [-174, -261, -157], [-162, -212, -191]],
	[[-140, -330, -82], [-166, -320, -112], [-181, -303, -151], [-163, -262, -191]],
	[[-146, -368, -82], [-176, -366, -108], [-190, -360, -143], [-164, -330, -191]],
	[[-164, -412, -76], [-194, -410, -102], [-201, -407, -133], [-165, -392, -191]],
	[[-190, -455, -58], [-214, -455, -86], [-216, -455, -116], [-169, -446, -190]],
	[[-207, -484, -44], [-226, -489, -70], [-227, -492, -98], [-184, -478, -172]],
	[[-212, -501, -39], [-231, -506, -64], [-232, -513, -87], [-196, -496, -155]],
	[[-216, -508, -73], [-233, -520, -84], [-233, -538, -100], [-208, -505, -141]]]
# upper shield, back to front: top edge, shoulder, bottom edge
const UPPER := [
	[[-214, -633, 70], [-256, -629, 46], [-257, -632, 10], [-250, -630, -19]],
	[[-203, -596, 45], [-257, -601, 17], [-259, -610, -22], [-247, -617, -45]],
	[[-201, -567, 20], [-255, -574, -6], [-253, -588, -40], [-240, -607, -66]],
	[[-200, -541, -8], [-249, -548, -31], [-247, -560, -58], [-232, -575, -83]],
	[[-205, -537, -50], [-236, -538, -62], [-240, -541, -76], [-230, -541, -100]],
	[[-216, -520, -70], [-232, -520, -73], [-233, -522, -80], [-229, -526, -88]]]
const LOWER_BOLTS := [[-172, -291, -174, 138], [-199, -410, -114, 118], [-190, -470, -147, 165]] # last: how far out the part behind it is
const UPPER_BOLT := [-250, -558, -26, 206]
const HANGER := [-593, 28] # the silencer's rubber mount


# The parts drawn here instead of as tubes. Returns true when it has drawn this pipe.
static func draw(exhaust: Exhaust, layout: ExhaustLayout, pipe: ExhaustLayout.Pipe, metal: StandardMaterial3D) -> bool:
	if pipe.style == "r1_box":
		metal.metallic = 0.3 # duller than the shields, as in Cycle World photo 08
		metal.roughness = 0.65
		metal.albedo_color = Color(0.50, 0.473, 0.448) # sets the box to the photo's brightness and warmth against the shield
		metal.cull_mode = BaseMaterial3D.CULL_DISABLED
		_box(exhaust, layout.r1_box_origin, metal)
		return true
	if not layout.r1 and not pipe.style == "in_can" and pipe.box.is_empty():
		return false
	match pipe.kind:
		"primary":
			metal.albedo_color = Color(0.47, 0.37, 0.37) # titanium, browned by the heat
		"secondary":
			metal.albedo_color = Color(0.55, 0.47, 0.42)
		"mid":
			metal.albedo_color = Color(0.62, 0.57, 0.52)
		"catalyst":
			return pipe.style == "in_can" and layout.r1_box
		"muffler":
			return layout.r1_box and pipe.name == "silencer front"
	return false

static func draw_can(exhaust: Exhaust, pipe: ExhaustLayout.Pipe, metal: StandardMaterial3D, bore: float) -> void:
	metal.albedo_color = Color(0.55, 0.53, 0.51)
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	var first := exhaust.get_child_count()
	_silencer(exhaust, Vector3.ZERO, metal, bore / MM)
	var stock_axis := ExhaustR1M.can_inlet().direction_to(ExhaustR1M.can_end())
	var axis := pipe.pts[0].direction_to(pipe.pts[-1])
	var rotation := Basis(Quaternion(stock_axis, axis))
	var placement := Transform3D(rotation, pipe.pts[0] - rotation * ExhaustR1M.can_inlet())
	for i in range(first, exhaust.get_child_count()):
		var shell := exhaust.get_child(i) as Node3D
		shell.transform = placement * shell.transform


static func dress(exhaust: Exhaust, layout: ExhaustLayout, steel: Material) -> void:
	var crank := _crank(layout)
	var plate := Exhaust._metal(Color(0.10, 0.10, 0.11), 0.6, 0.3)
	var rubber := Exhaust._metal(Color(0.12, 0.12, 0.13), 0.9, 0.0)
	for side in [-1, 1]:
		var x: float = side * ExhaustR1M.LANE
		# slip joint and its clamp, the ring behind the sensor, and the gusset between the pair of headers
		_rod(exhaust, crank, "HeaderClamp%d" % side, [x, -50, -225.2], [x, -76, -224], ExhaustR1M.PIPE_R + 2.6, steel, true)
		_rod(exhaust, crank, "HeaderClampLug%d" % side, [x + side * 20, -63, -199], [x + side * 34, -63, -205], 6.0, steel)
		_rod(exhaust, crank, "PipeRing%d" % side, [x, -139, -219.2], [x, -143, -218.6], ExhaustR1M.PIPE_R + 3.0, steel, true)
		var web := EngineR1M.slab([[96, -234], [88, -228], [58, -228], [50, -234], [58, -240], [88, -240]], x - 4.0, x + 4.0, 1.0)
		exhaust._add_mesh(web, steel, "HeaderGusset%d" % side, crank)
		# the rubber mount under the frame leg stands at [-231, -130] in the side photo; the two plates it joins are ESTIMATES
		exhaust._add_mesh(EngineR1M.slab([[-250, -84], [-221, -84], [-219, -138], [-231, -145], [-245, -138]], side * 136.6 - 0.8, side * 136.6 + 0.8, 0.2), steel, "SilencerHanger%d" % side, crank)
		exhaust._add_mesh(EngineR1M.slab([[-250, -162], [-212, -162], [-219, -121], [-231, -115], [-243, -121]], side * 129.0 - 1.5, side * 129.0 + 1.5, 0.2), steel, "SilencerBracket%d" % side, crank)
		_rod(exhaust, crank, "SilencerRubber%d" % side, [side * 131, -231, -130], [side * 141, -231, -130], 11.0, rubber)
		_rod(exhaust, crank, "SilencerBolt%d" % side, [side * 125, -231, -130], [side * 146, -231, -130], 6.0, steel)
	var boss := Node3D.new()
	boss.name = "LambdaBoss"
	boss.position = ExhaustR1M.at(crank, -ExhaustR1M.LANE - 17.0, -112, -201)
	boss.quaternion = Quaternion(Vector3.UP, Vector3(-0.62, 0.78, 0.0).normalized())
	exhaust.add_child(boss)
	for part in [["Collar", 0.085, 0.10, 0.0], ["Sensor", 0.055, 0.34, 0.2]]:
		var node := MeshInstance3D.new()
		node.name = part[0]
		node.mesh = Exhaust._drum(part[1], part[2])
		node.material_override = steel
		node.position.y = part[3]
		boss.add_child(node)
	_dress_can(exhaust, crank, steel, plate, rubber)
	_dress_valve(exhaust, crank, steel, plate, rubber)

# These parts follow the R1M link pipe and its slip joint.
static func dress_link(exhaust: Exhaust, crank: Vector3, steel: Material) -> void:
	var satin := Exhaust._metal(Color(0.76, 0.75, 0.73), 0.45, 0.5)
	satin.cull_mode = BaseMaterial3D.CULL_DISABLED
	exhaust._add_mesh(_sheet(crank, LOWER), satin, "SilencerShieldLower")
	exhaust._add_mesh(_sheet(crank, UPPER), satin, "SilencerShieldUpper")
	var bolts := LOWER_BOLTS + [UPPER_BOLT]
	for i in bolts.size():
		var b: Array = bolts[i]
		_rod(exhaust, crank, "ShieldPost%d" % i, [-b[3], b[1], b[2]], b, 6.0, steel)
		_rod(exhaust, crank, "ShieldWasher%d" % i, b, [b[0] - 2, b[1], b[2]], 10.0, steel)
		_rod(exhaust, crank, "ShieldBolt%d" % i, [b[0] - 2, b[1], b[2]], [b[0] - 6, b[1], b[2]], 6.5, steel)
	_rod(exhaust, crank, "SilencerClamp", [-201, -576, -69], [-200, -563, -76], ExhaustR1M.OUT_R + 3.0, steel, true)
	_rod(exhaust, crank, "SilencerClampBolt", [-212, -588, -104], [-188, -588, -104], 5.0, steel)
	exhaust._add_mesh(EngineR1M.slab([[-584, -92], [-576, -112], [-592, -112], [-596, -98]], -207.0, -193.0, 1.5), steel, "SilencerClampLug", crank)


static func _dress_can(exhaust: Exhaust, crank: Vector3, steel: Material, plate: Material, rubber: Material) -> void:
	# Cap screws and the stock can's attachment to the footrest plate.
	for q: Array in [[-257, 279, 37], [-238, 279, -44]]:
		var from := ExhaustR1M.on_can(crank, q[0] + 6.0, q[1], q[2])
		exhaust._add_mesh(Exhaust._drum(0.05, 0.14), steel, "CapScrew", from, Vector3.RIGHT)
	exhaust._add_mesh(EngineR1M.slab([[-432, -40], [-478, -40], [-588, 13], [-606, 26], [-596, 42], [-580, 40], [-478, -4], [-432, -20]], -176.8, -171.0, 1.0), plate, "SilencerArm", crank)
	_rod(exhaust, crank, "SilencerArmBolt", [-169, -438, -30], [-182, -438, -30], 3.5, steel) # to the hanger's back face. Its place is an ESTIMATE, the hanger hides it
	exhaust._add_mesh(EngineR1M.slab([[-622, 6], [-578, -32], [-578, 30], [-592, 42], [-606, 34]], -200.0, -195.0, 0.5), steel, "SilencerLug", crank)
	_rod(exhaust, crank, "SilencerMountRubber", [-174, HANGER[0], HANGER[1]], [-206, HANGER[0], HANGER[1]], 11.0, rubber)
	_rod(exhaust, crank, "SilencerMountBolt", [-171, HANGER[0], HANGER[1]], [-211, HANGER[0], HANGER[1]], 7.0, steel)
static func _dress_valve(exhaust: Exhaust, crank: Vector3, steel: Material, plate: Material, rubber: Material) -> void:
	# the exhaust valve in the pipe between the shields. shortcut: its cables end in a clip on the frame, until a source shows the motor
	_rod(exhaust, crank, "ValveShaft", [-184, -516, -103], [-190, -503, -52], 5.0, steel)
	_rod(exhaust, crank, "ValvePulley", [-189, -505, -60], [-190, -503, -52], 19.0, plate)
	for k in 2:
		var y := -58 + k * 4
		var route := PackedVector3Array()
		for q: Array in [[-200 + k * 26, -512, y], [-198 + k * 22, -492, y + 1], [-163 + k * 5, -472, y + 3], [-158, -455 + k * 5, -26], [-152, -400 + k * 6, 0], [-146, -350 + k * 6, 24], [-141, -316, 40 + k * 7]]:
			route.append(ExhaustR1M.at(crank, q[0], q[1], q[2]))
		CableMesh.add(exhaust, "ValveCable%d" % k, route, 2.6 * MM, rubber)
	_rod(exhaust, crank, "ValveCableClip", [-141, -319, 43], [-141, -312, 43], 5.0, plate)


static func _crank(layout: ExhaustLayout) -> Vector3:
	for pipe in layout.pipes:
		if pipe.kind == "collector":
			return pipe.pts[0] - ExhaustR1M.at(Vector3.ZERO, 0, ExhaustR1M.FACE, -190)
	return Vector3.ZERO


static func _box(exhaust: Exhaust, crank: Vector3, metal: Material) -> void:
	var rings: Array[PackedVector3Array] = []
	for row: Array in BOX:
		var half := PackedVector2Array()
		for q: Array in row[1]:
			half.append(Vector2(q[0], q[1]))
		for i in range(row[1].size() - 1, -1, -1):
			half.append(Vector2(-row[1][i][0], row[1][i][1]))
		var ring := PackedVector3Array()
		for q in _rounded(half, 14.0):
			ring.append(ExhaustR1M.at(crank, q.x, row[0], q.y))
		rings.append(ring)
	exhaust._add_mesh(_skin(rings, true, true), metal, "SilencerBox")
	var lip := rings[0].duplicate()
	lip.append(lip[0])
	exhaust._add_tube(lip, 3.0 * MM, metal, "SilencerBoxFlange")
	for side in [-1.0, 1.0]:
		var seam := PackedVector3Array()
		for row: Array in BOX.slice(0, 6):
			seam.append(ExhaustR1M.at(crank, side * (row[1][2][0] - 2.0), row[0], row[1][2][1]))
		exhaust._add_tube(seam, 2.5 * MM, metal, "SilencerBoxSeam%d" % int(side))
		_rod(exhaust, crank, "SilencerBoxRib%d" % int(side), [side * 137, -338, -213], [side * 122, -337, -243], 4.0, metal)


static func _silencer(exhaust: Exhaust, crank: Vector3, metal: StandardMaterial3D, bore: float) -> void:
	var corners := PackedVector2Array()
	for q: Array in CAN:
		corners.append(Vector2(q[0], q[1]))
	var outline := PackedVector2Array()
	var bends := _rounded(corners, 24.0, 8)
	for i in bends.size(): # points along the flats too, or the round outlet is cut off square there
		var next := bends[(i + 1) % bends.size()]
		var parts := maxi(1, ceili(bends[i].distance_to(next) / 6.0))
		for k in parts:
			outline.append(bends[i].lerp(next, float(k) / parts))
	var middle := Vector2(ExhaustR1M.CAN_X, 0.0)
	var sleeve: Array[PackedVector3Array] = [_round_ring(crank, outline, middle, -30.0, 30.5)]
	for row in [[-14.0, 0.80], [-2.0, 0.95], [8.0, 1.0], [ExhaustR1M.CAN_SKIN, 1.0]]:
		sleeve.append(_can_ring(crank, outline, middle, row[0], row[0], row[1]))
	exhaust._add_mesh(_skin(sleeve, true, false), metal, "SilencerSleeve")
	# the pressed end cap: 43 mm deep at the bottom, 66 mm at the top, drawn in to the outlet
	var cap: Array[PackedVector3Array] = []
	for row in [[0.0, 1.012], [0.35, 1.0], [0.75, 0.92], [0.94, 0.85], [1.0, 0.78]]:
		cap.append(_can_ring(crank, outline, middle, ExhaustR1M.CAN_SKIN + 43.0 * row[0], ExhaustR1M.CAN_SKIN + 66.0 * row[0], row[1]))
	cap.append(_round_ring(crank, outline, middle + Vector2(-5.0, 0.0), ExhaustR1M.CAN_SKIN + 44.0, bore + 5.0))
	cap.append(_round_ring(crank, outline, middle + Vector2(-5.0, 0.0), ExhaustR1M.CAN_SKIN + 30.0, bore + 1.0))
	var bright := metal.duplicate() as StandardMaterial3D
	bright.albedo_color = Color(0.74, 0.73, 0.71)
	exhaust._add_mesh(_skin(cap, true, false), bright, "SilencerCap")
	var axis := ExhaustR1M.on_can(crank, 0, 0, 0).direction_to(ExhaustR1M.on_can(crank, 0, 1, 0))
	exhaust._disc(ExhaustR1M.on_can(crank, ExhaustR1M.CAN_X - 4.0, 247, 0), axis, 0.30, 0.0, Exhaust._metal(Exhaust.SOOT, 0.95, 0.0), "MufflerBaffle")


# The silencer's section at a station that may lean: low is the distance along the axis at the bottom edge, high at the top.
# The silencer stands about 13 mm further out at the back than at the front.
static func _can_ring(crank: Vector3, outline: PackedVector2Array, middle: Vector2, low: float, high: float, size: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for q in outline:
		var p := middle.lerp(q, size)
		var s := lerpf(low, high, (q.y + 66.0) / 132.0)
		ring.append(ExhaustR1M.on_can(crank, p.x + 8.0 - 13.0 * s / ExhaustR1M.CAN_SKIN, s, p.y))
	return ring


static func _round_ring(crank: Vector3, outline: PackedVector2Array, middle: Vector2, s: float, radius: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for q in outline:
		var p := middle + middle.direction_to(q) * radius
		ring.append(ExhaustR1M.on_can(crank, p.x, s, p.y))
	return ring


# A closed outline with its corners rounded; every corner gives the same number of points, so outlines can be skinned together.
static func _rounded(corners: PackedVector2Array, radius: float, steps := 5) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := corners.size()
	for i in n:
		var c := corners[i]
		var a := c.move_toward(corners[i - 1], minf(radius, c.distance_to(corners[i - 1]) * 0.45))
		var b := c.move_toward(corners[(i + 1) % n], minf(radius, c.distance_to(corners[(i + 1) % n]) * 0.45))
		for k in steps + 1:
			out.append(a.lerp(c, float(k) / steps).lerp(c.lerp(b, float(k) / steps), float(k) / steps))
	return out


# A pressed sheet through rows of points, smoothed both ways.
static func _sheet(crank: Vector3, rows: Array) -> ArrayMesh:
	const FINE := 6
	var lines: Array[PackedVector3Array] = []
	for row: Array in rows:
		var line := PackedVector3Array()
		for q: Array in row:
			line.append(ExhaustR1M.at(crank, q[0], q[1], q[2]))
		lines.append(_smooth_line(line, FINE))
	var across: Array[PackedVector3Array] = []
	for k in lines[0].size():
		var line := PackedVector3Array()
		for row in lines:
			line.append(row[k])
		across.append(_smooth_line(line, FINE))
	return _skin(across, false, false)


static func _smooth_line(points: PackedVector3Array, fine: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in points.size() - 1:
		var before := points[maxi(i - 1, 0)]
		var after := points[mini(i + 2, points.size() - 1)]
		for k in fine:
			out.append(points[i].cubic_interpolate(points[i + 1], before, after, float(k) / fine))
	out.append(points[-1])
	return out


static func _skin(rings: Array[PackedVector3Array], closed: bool, capped: bool) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := rings[0].size()
	for i in range(1, rings.size()):
		for k in (n if closed else n - 1):
			var m := (k + 1) % n
			for v in [rings[i - 1][k], rings[i - 1][m], rings[i][k], rings[i][k], rings[i - 1][m], rings[i][m]]:
				surface.add_vertex(v)
	if capped:
		for ring in [rings[0], rings[-1]]:
			var centre := Vector3.ZERO
			for v: Vector3 in ring:
				centre += v / n
			for k in n:
				for v: Vector3 in ([ring[k], centre, ring[(k + 1) % n]] if ring == rings[0] else [ring[k], ring[(k + 1) % n], centre]):
					surface.add_vertex(v)
	surface.index()
	surface.generate_normals()
	return surface.commit()


static func _rod(exhaust: Exhaust, crank: Vector3, label: String, from: Array, to: Array, radius: float, mat: Material, open := false) -> void:
	var a := ExhaustR1M.at(crank, from[0], from[1], from[2])
	var b := ExhaustR1M.at(crank, to[0], to[1], to[2])
	if open: # a band round a pipe
		exhaust._add_tube(PackedVector3Array([a, b]), radius * MM, mat, label)
		return
	exhaust._add_mesh(Exhaust._drum(radius * MM, a.distance_to(b)), mat, label, (a + b) * 0.5, a.direction_to(b))
