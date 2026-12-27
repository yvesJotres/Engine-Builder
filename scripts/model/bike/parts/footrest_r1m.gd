class_name FootrestR1M
extends RefCounted

# The 2015 YZF-R1M's foot controls: hangers, folding pegs, brake pedal, shift lever with its rod and quick-shifter sensor,
# and the folded sidestand whose bracket carries the lever. Points are (ahead, up) mm from the swingarm pivot, read off
# side photos; widths come from the photo from above. Sources, scale and gaps: docs/brake_references.md

const MM := FrontR1M.MM
const PEG := RearR1M.PEG
const PEG_X := Vector2(214.0, 291.0) # the ribbed part, from the middle of the bike
const PIN_X := 200.0
const FEELER := Vector3(3.0, -14.0, -27.0) # tip bolt: out, ahead, up from its root to the ball
const POCKETS := [[Vector2(-98.7, -37.2), Vector2(-122.6, -29.3), Vector2(-141.4, -38.7), Vector2(-101.5, -39.3)],
	[Vector2(-130.3, -26.2), Vector2(-152.7, -26.5), Vector2(-157.2, -39.3), Vector2(-154.7, -39.8)]]

const PEDAL_PIVOT := Vector2(-166.0, -32.0) # hidden by the hanger, so an estimate: clear of the silencer's arm behind it
const PEDAL := [Vector2(-181, -38), Vector2(-177, -26), Vector2(-166, -20), Vector2(-155, -25), Vector2(-150, -43.5), Vector2(-114.8, -46.5), Vector2(-92.9, -52.1), Vector2(-73, -59.9), Vector2(-57, -66), Vector2(-59, -74), Vector2(-74.7, -70.8),
	Vector2(-92.3, -66.1), Vector2(-109.9, -59.3), Vector2(-131.8, -55.8), Vector2(-156, -52), Vector2(-178, -47)]
const PEDAL_X := Vector2(165.5, 172.5) # behind the hanger. ESTIMATE
const TOE := [Vector2(-66.3, -65.1), Vector2(-46.3, -75.1)]
const TOE_X := Vector2(175.5, 221.0)

const LEVER_PIVOT := Vector2(58.3, -139.5)
const LEVER_BALL := Vector2(110.4, -130.0)
const LEVER_TOE := Vector2(-51.2, -88.2)
const LEVER := [Vector2(99.1, -123.3), Vector2(86.0, -124.6), Vector2(76.8, -126.0), Vector2(68.1, -122.2), Vector2(59.0, -122.2), Vector2(47.2, -119.4), Vector2(27.0, -109.9), Vector2(4.9, -104.3), Vector2(-14.4, -100.6),
	Vector2(-31.7, -92.3), Vector2(-43.1, -85.9), Vector2(-50.0, -81.0), Vector2(-57.0, -85.0), Vector2(-56.0, -92.0), Vector2(-38.5, -98.7), Vector2(-18.2, -107.5), Vector2(-0.9, -115.7), Vector2(18.3, -121.5), Vector2(32.5, -128.6),
	Vector2(46.0, -137.0), Vector2(47.5, -145.0), Vector2(52.9, -150.5), Vector2(60.4, -151.0), Vector2(68.5, -147.0), Vector2(73.4, -142.4), Vector2(84.9, -134.9), Vector2(98.0, -133.2)]
const LEVER_EYE := Vector2(5.3, -110.5)
const LEVER_X := Vector2(179.0, 185.0)
const RUBBER_X := Vector2(185.0, 228.0)
const SHAFT_ARM := Vector2(28.7, -1.1) # the clamp arm on the shift shaft, to its ball
const SHAFT_TURN := 0.26 # how far a shift turns the shaft, as on the other bikes
const LEVER_TURN := 0.143 # the lever's stroke that gives it, through the two arms' lengths

const BRACKET := [Vector2(88.0, -152.9), Vector2(69.7, -154.2), Vector2(62, -149), Vector2(60, -119), Vector2(12, -119), Vector2(9.5, -150.0), Vector2(0.9, -165.3), Vector2(2.4, -179.8), Vector2(16.3, -183.9), Vector2(32.3, -176.1),
	Vector2(35.5, -181.7), Vector2(47.1, -180.1), Vector2(66.4, -183.8), Vector2(75.2, -186.1), Vector2(82.9, -185.5), Vector2(86.9, -176.4), Vector2(85.6, -167.7)]
const BRACKET_SCREWS := [Vector2(81.5, -157.0), Vector2(39.8, -157.2), Vector2(40.7, -174.0), Vector2(78.5, -179.5)]
const BRACKET_X := Vector2(151.0, 163.0) # beside the exhaust box
const STAND_PIVOT := Vector2(16.7, -159.7)
const STAND := [Vector2(4, -145.8), Vector2(-21.6, -151.1), Vector2(-102.4, -146.7), Vector2(-202.5, -139.0), Vector2(-222.0, -136.0), Vector2(-222.0, -152.0), Vector2(-102.5, -162.0), Vector2(-21.6, -174.0), Vector2(-2.5, -178.0)]
const STAND_FOOT := [Vector2(-215.2, -136.9), Vector2(-223.7, -127.3), Vector2(-238.6, -128.3), Vector2(-234.4, -152.8), Vector2(-225.9, -168.8), Vector2(-219.6, -168.8), Vector2(-213.1, -153.9)]
const STAND_X := Vector2(151.0, 162.0)
const STAND_SPLAY := 0.06 # it runs outward to the rear
const SPRING := [Vector2(11.5, -121.4), Vector2(-18.4, -139.4), Vector2(-79.0, -147.8), Vector2(-103.5, -152.2)] # hook, cover, cover, hook
const TANG := [Vector2(-138.6, -153.0), Vector2(-129.0, -136.0)]


static func _finish(color: Color, metallic: float, roughness: float) -> Material:
	return Materials.custom(color, roughness, metallic)


# out, ahead, up in mm, on the given side
static func _spot(side: int, x: float, p: Vector2) -> Vector3:
	return Vector3(side * x, p.y, p.x) * MM


static func _node(parent: Node3D, part_name: String, mesh: Mesh, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var part := FrontR1M._part(parent, part_name, mesh, material)
	part.position = at
	return part


static func _inset(points: PackedVector2Array, by: float) -> PackedVector2Array:
	var turn := 1.0 if Geometry2D.is_polygon_clockwise(points) else -1.0
	var out := PackedVector2Array()
	for i in points.size():
		var a := (points[i] - points[i - 1]).normalized()
		var b := (points[(i + 1) % points.size()] - points[i]).normalized()
		var n := (a.orthogonal() + b.orthogonal())
		out.append(points[i] + n.normalized() * by * -turn / maxf(n.length() * 0.5, 0.6))
	return out


# The traced corners rounded off, with a round end of radius `boss` about each bolt.
static func _rounded(outline: Array, bolts := [], boss := 0.0) -> Array:
	var shape: PackedVector2Array = preload("res://scripts/model/engine/engine_r1m.gd").smooth(outline.map(func(p: Vector2) -> Array: return [p.x, p.y]), 2)
	for bolt: Vector2 in bolts:
		for piece in Geometry2D.merge_polygons(shape, FrontR1M._circle(bolt, boss, 28)):
			if piece.size() > 20 and Geometry2D.is_polygon_clockwise(piece) == Geometry2D.is_polygon_clockwise(shape):
				shape = piece
				break
	return Array(shape)


# A casting: a plate with its outer edge bevelled. pockets are sunk into the outer face by the depth of the bevel.
static func _cast(outline: Array, holes: Array, near: float, far: float, bevel: float, pockets := []) -> ArrayMesh:
	var step := near + (far - near) * (1.0 - bevel / absf(far - near))
	var side := signf(far - near)
	var edge := PackedVector2Array(outline)
	var cuts: Array = holes.map(func(h: Array) -> PackedVector2Array: return PackedVector2Array(h))
	var top := _inset(edge, bevel)
	var top_cuts: Array = cuts.map(func(h: PackedVector2Array) -> PackedVector2Array: return _inset(h, -bevel))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.append_from(FrontR1M.plate(edge, cuts, near * MM, step * MM, RearR1M.SIDE_ON), 0, Transform3D.IDENTITY)
	surface.append_from(FrontR1M.plate(top, top_cuts + pockets.map(func(h: Array) -> PackedVector2Array: return PackedVector2Array(h)), step * MM, far * MM, RearR1M.SIDE_ON), 0, Transform3D.IDENTITY)
	var loops := [[edge, top, 1.0]]
	for i in cuts.size():
		loops.append([cuts[i], top_cuts[i], -1.0])
	for loop: Array in loops:
		var low: PackedVector2Array = loop[0]
		var high: PackedVector2Array = loop[1]
		var facing: float = loop[2] * (-1.0 if Geometry2D.is_polygon_clockwise(low) else 1.0)
		for i in low.size():
			var j := (i + 1) % low.size()
			var out := Vector2(low[j].y - low[i].y, low[i].x - low[j].x).normalized() * facing
			var normal := Vector3(side, out.y, out.x).normalized()
			var quad := [Vector3(step, low[i].y, low[i].x) * MM, Vector3(step, low[j].y, low[j].x) * MM, Vector3(far, high[j].y, high[j].x) * MM, Vector3(far, high[i].y, high[i].x) * MM]
			FrontR1M._triangle(surface, [quad[0], quad[1], quad[2]], normal)
			FrontR1M._triangle(surface, [quad[0], quad[2], quad[3]], normal)
	return preload("res://scripts/model/parts/mesh_finish.gd").commit(surface, 40.0, true)


# A slab across the bike's length: outline in (out, up), between two stations ahead.
static func _cheek(parent: Node3D, part_name: String, side: int, outline: Array, from: float, to: float, material: Material, at: Vector3) -> void:
	var points := PackedVector2Array()
	for p: Vector2 in outline:
		points.append(Vector2(p.y, -side * p.x) * MM)
	var part := _node(parent, part_name, FrontR1M.plate(points, [], from * MM, to * MM), material, at)
	part.basis = Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0))


static func add_rearset(controls: Node3D, pivot: Vector3, side: int, steel: Material) -> void:
	var black := _finish(Color(0.07, 0.07, 0.075), 0.35, 0.5)
	var alloy := _finish(Color(0.72, 0.72, 0.73), 0.85, 0.38)
	var hx := RearR1M.HANGER_X * 100.0
	var right := side < 0
	_node(controls, "RearsetHanger%d" % side, _cast(_rounded(RearR1M.HANGER_RIGHT if right else RearR1M.HANGER_LEFT, RearR1M.HANGER_BOLTS, 14.5), [_rounded(RearR1M.HANGER_RIGHT_HOLE)] if right else [], side * hx.x, side * hx.y, 2.0, POCKETS), black, pivot)
	_node(controls, "HeelGuard%d" % side, _cast(_rounded(RearR1M.GUARD_RIGHT if right else RearR1M.GUARD_LEFT), [_rounded(RearR1M.GUARD_RIGHT_HOLE if right else RearR1M.GUARD_LEFT_HOLE)], side * hx.y, side * (hx.y + 4.0), 1.2), black, pivot)
	for i in 2:
		var bolt: Vector2 = RearR1M.HANGER_BOLTS[i]
		BikeChassis.add_member(controls, "RearsetBoss%s%d" % ["Upper" if i == 0 else "", side], pivot + _spot(side, 150, bolt), pivot + _spot(side, hx.x, bolt), 0.10, black)
		BikeChassis.add_member(controls, "RearsetWasher%d_%d" % [i, side], pivot + _spot(side, hx.y - 0.5, bolt), pivot + _spot(side, hx.y + 1.0, bolt), 0.085, black)
		_socket_bolt(controls, "RearsetBolt%d_%d" % [i, side], pivot, side, bolt, 160.0, hx.y + 5.0, 7.2, steel)
		# the guard's bolt goes into an ear that stands off the hanger's upper edge
		var ear: Vector2 = RearR1M.GUARD_BOLTS[side][i]
		var foot := _nearest_on(RearR1M.HANGER_RIGHT if right else RearR1M.HANGER_LEFT, ear)
		var across := (foot - ear).orthogonal().normalized() * 7.0 if foot.distance_to(ear) > 0.5 else Vector2(7, 0)
		var toward := (foot - ear).normalized() * 6.0
		_node(controls, "GuardEar%d_%d" % [i, side], FrontR1M.plate(Geometry2D.convex_hull(PackedVector2Array([foot + across + toward, foot - across + toward]) + FrontR1M._circle(ear, 7.0, 16)), [], side * (hx.x + 1.5) * MM, side * hx.y * MM, RearR1M.SIDE_ON), black, pivot)
		_socket_bolt(controls, "GuardBolt%d_%d" % [i, side], pivot, side, ear, hx.x, hx.y + 7.5, 8.0 if right else 5.0, steel if right else black)

	# the peg folds on a pin between two cheeks cast onto the hanger's end
	var hinge := pivot + _spot(0, 0, PEG)
	hinge.x = 0
	var cheek := [Vector2(hx.x, 17), Vector2(hx.y + 4, 16), Vector2(207, 10), Vector2(210, 3), Vector2(210, -6), Vector2(205, -11), Vector2(hx.y, -14), Vector2(hx.x, -14)]
	_cheek(controls, "PegCheekFront%d" % side, side, cheek, 7.5, 15.0, black, hinge)
	_cheek(controls, "PegCheekRear%d" % side, side, cheek, -17.5, -10.0, black, hinge)
	_cheek(controls, "RearsetHinge%d" % side, side, [Vector2(192.5, 7), Vector2(206, 8), Vector2(215, 8), Vector2(215, -8), Vector2(206, -7), Vector2(192.5, -7)], -9.5, 7.0, alloy, hinge)
	var pin := hinge + Vector3(side * PIN_X * MM, 0, 0)
	BikeChassis.add_member(controls, "PegPin%d" % side, pin + Vector3(0, 0, -0.195), pin + Vector3(0, 0, 0.155), 0.038, steel)
	BikeChassis.add_member(controls, "PegPinHead%d" % side, pin + Vector3(0, 0, 0.15), pin + Vector3(0, 0, 0.168), 0.062, steel)
	var coil := PackedVector3Array()
	for i in 49: # the spring that holds the peg down, wound round the pin behind the tongue
		var a := TAU * i / 16.0
		coil.append(pin + Vector3(cos(a) * 0.052, sin(a) * 0.052, -0.098 + 0.002 * i / 4.8))
	CableMesh.add(controls, "PegSpring%d" % side, coil, 0.008, steel)
	_node(controls, "Footpeg%d" % side, _peg(side), alloy, hinge)
	# the feeler bolt under the tip touches down first
	var root := hinge + Vector3(side * 286.0, -5.0, -3.0) * MM
	var way := Vector3(side * FEELER.x, FEELER.z, FEELER.y) * MM
	BikeChassis.add_member(controls, "PegEnd%d" % side, root - way * 0.08, root + way * 0.16, 0.048, alloy)
	BikeChassis.add_member(controls, "PegFeeler%d" % side, root, root + way, 0.025, steel)
	var ball := SphereMesh.new()
	ball.radius = 0.055
	ball.height = 0.11
	_node(controls, "PegFeelerBall%d" % side, ball, steel, root + way)


static func _nearest_on(outline: Array, p: Vector2) -> Vector2:
	var best := Vector2.INF
	for i in outline.size():
		var q := Geometry2D.get_closest_point_to_segment(p, outline[i - 1], outline[i])
		if q.distance_to(p) < best.distance_to(p):
			best = q
	return best


static func _socket_bolt(parent: Node3D, part_name: String, pivot: Vector3, side: int, at: Vector2, from: float, to: float, head: float, material: Material) -> void:
	var length := (to - from) * MM
	var turned := PackedVector2Array([Vector2(0, -length * 0.5), Vector2(head * 0.55 * MM, -length * 0.5), Vector2(head * 0.55 * MM, length * 0.5 - 0.045), Vector2(head * MM, length * 0.5 - 0.045),
		Vector2(head * 0.96 * MM, length * 0.5 - 0.02), Vector2(head * 0.62 * MM, length * 0.5), Vector2(head * 0.42 * MM, length * 0.5), Vector2(head * 0.40 * MM, length * 0.5 - 0.025), Vector2(0, length * 0.5 - 0.025)])
	var bolt := _node(parent, part_name, preload("res://scripts/model/parts/revolved_mesh.gd").build(turned, 0.0, TAU, 24), material, pivot + _spot(side, (from + to) * 0.5, at))
	bolt.rotation.z = -side * PI * 0.5


# Rows of teeth over the top of the peg, a plain tray under it that flares at the tip. Origin on the hinge's axis line.
static func _peg(side: int) -> ArrayMesh:
	const ROUND := 40
	const TEETH := 11
	var stations := []
	var pitch := (PEG_X.y - 7.0 - PEG_X.x) / TEETH
	for i in TEETH:
		for k: Array in [[0.0, 0.0], [0.22, 1.0], [0.62, 1.0], [0.84, 0.0]]:
			stations.append([PEG_X.x + (i + k[0]) * pitch, k[1], 0.0])
	stations.append([PEG_X.y - 7.0, 0.0, 0.3])
	stations.append([PEG_X.y - 4.0, 0.6, 1.0])
	stations.append([PEG_X.y, 0.6, 1.0])
	var ring := func(s: Array) -> PackedVector3Array:
		var out := PackedVector3Array()
		for j in ROUND:
			var a := TAU * j / ROUND
			var up := sin(a)
			var r := 8.6
			if up > -0.25: # five rows of teeth, cut apart along the peg
				r += 1.7 * s[1] * (1.0 if j % 4 < 2 else 0.35)
			var p := Vector2(cos(a) * r, up * r) # ahead, up
			if up <= -0.25:
				p = Vector2(cos(a) * (9.6 + 1.2 * s[2]), maxf(up * r, -7.0) - s[2])
			out.append(Vector3(side * s[0], p.y, p.x) * MM)
		return out
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := stations.map(ring)
	for i in rings.size() - 1:
		for j in ROUND:
			var k := (j + 1) % ROUND
			var a: Vector3 = rings[i][j]
			var b: Vector3 = rings[i][k]
			var c: Vector3 = rings[i + 1][k]
			var d: Vector3 = rings[i + 1][j]
			var middle := Vector3((a.x + c.x) * 0.5, 0, 0)
			for t: Array in [[a, b, c], [a, c, d]]:
				var n: Vector3 = (t[1] - t[0]).cross(t[2] - t[0]).normalized()
				if n.dot(t[0] - middle) < 0.0:
					n = -n
				FrontR1M._triangle(surface, t, n)
	for end: Array in [[0, -1.0], [rings.size() - 1, 1.0]]:
		var centre := Vector3(rings[end[0]][0].x, 0, 0)
		for j in ROUND:
			FrontR1M._triangle(surface, [centre, rings[end[0]][j], rings[end[0]][(j + 1) % ROUND]], Vector3(side * end[1], 0, 0))
	return preload("res://scripts/model/parts/mesh_finish.gd").commit(surface, 40.0, true)


# The brake pedal turns on a stud in the back of the hanger; its short arm carries the pushrod's clevis.
static func add_pedal(controls: Node3D, pivot: Vector3, side: int, steel: Material) -> Node3D:
	var alloy := _finish(Color(0.70, 0.70, 0.71), 0.8, 0.42)
	var pedal := Node3D.new()
	pedal.name = "RearBrakePedal"
	pedal.position = pivot + _spot(side, RearR1M.PEDAL_X * 100.0, PEDAL_PIVOT) # in line with the master cylinder
	controls.add_child(pedal)
	var here := -_spot(side, RearR1M.PEDAL_X * 100.0, PEDAL_PIVOT)
	_node(pedal, "Lever", _cast(_rounded(PEDAL), [], side * PEDAL_X.x, side * PEDAL_X.y, 1.5), alloy, here)
	var pad := (TOE[1] - TOE[0] as Vector2).normalized()
	var under := Vector2(pad.y, -pad.x) * 5.0
	_node(pedal, "ToePad", _cast([TOE[0], TOE[1], TOE[1] + under, TOE[0] + under], [], side * PEDAL_X.x, side * TOE_X.y, 1.5), alloy, here)
	_node(pedal, "ToeGrip", _knurl(side), alloy, here)
	BikeChassis.add_member(pedal, "Pivot", Vector3(-side * 0.05, 0, 0), Vector3(side * (RearR1M.HANGER_X.x - RearR1M.PEDAL_X), 0, 0), 0.10, steel)
	var clevis := RearR1M.at(Vector3.ZERO, 0.0, RearR1M.MASTER[0] - PEDAL_PIVOT)
	BikeChassis.add_member(pedal, "PushArm", Vector3.ZERO, clevis, 0.05, alloy)
	BikeChassis.add_member(pedal, "Clevis", clevis + Vector3(0.05, 0, 0), clevis - Vector3(0.05, 0, 0), 0.045, steel)
	return pedal


# Small pyramids over the toe pad's upper face.
static func _knurl(side: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along: Vector2 = TOE[1] - TOE[0]
	var normal := Vector2(-along.y, along.x).normalized()
	if normal.y < 0.0:
		normal = -normal
	const ROWS := 5
	const COLUMNS := 11
	var wide := (TOE_X.y - TOE_X.x - 3.0) / COLUMNS
	for i in COLUMNS:
		for j in ROWS:
			var corner := func(u: float, v: float, high: float) -> Vector3:
				var p: Vector2 = TOE[0] + along * lerpf(0.06, 0.94, (j + v) / ROWS) + normal * high
				return Vector3(side * (TOE_X.x + 1.5 + (i + u) * wide), p.y, p.x) * MM
			var tip: Vector3 = corner.call(0.5, 0.5, 1.4)
			var base := [corner.call(0.0, 0.0, 0.0), corner.call(1.0, 0.0, 0.0), corner.call(1.0, 1.0, 0.0), corner.call(0.0, 1.0, 0.0)]
			for k in 4:
				var n: Vector3 = (base[k] - tip).cross(base[(k + 1) % 4] - tip).normalized()
				FrontR1M._triangle(surface, [tip, base[k], base[(k + 1) % 4]], n if n.dot(Vector3(0, normal.y, normal.x)) > 0.0 else -n)
	return preload("res://scripts/model/parts/mesh_finish.gd").commit(surface, 40.0, true)


# The lever lies behind its pivot: lifting the toe drops the ball at its front end, and the rod pulls the shaft's arm down.
static func add_shift_lever(controls: Node3D, pivot: Vector3, steel: Material, rubber: Material) -> Node3D:
	var alloy := _finish(Color(0.74, 0.74, 0.75), 0.75, 0.42)
	var pedal := Node3D.new()
	pedal.name = "ShiftPedal"
	pedal.position = pivot + _spot(1, 0, LEVER_PIVOT)
	pedal.position.x = (LEVER_X.x + LEVER_X.y) * 0.5 * MM
	controls.add_child(pedal)
	var here := pivot - pedal.position
	_node(pedal, "Lever", _cast(_rounded(LEVER), [], LEVER_X.x, LEVER_X.y, 1.6), alloy, here)
	BikeChassis.add_member(pedal, "LeverHub", here + _spot(1, LEVER_X.x - 2.0, LEVER_PIVOT), here + _spot(1, LEVER_X.y + 1.5, LEVER_PIVOT), 0.125, alloy)
	_socket_bolt(pedal, "LeverEye", here, 1, LEVER_EYE, LEVER_X.x, LEVER_X.y + 1.0, 4.5, alloy)
	# the ribbed rubber on its toe pin, and the pin's domed end
	var section := PackedVector2Array([Vector2(0, 0)])
	var length := (RUBBER_X.y - RUBBER_X.x) * MM
	for i in 10:
		for k: Array in [[0.0, 0.072], [0.25, 0.082], [0.65, 0.082], [0.9, 0.072]]:
			section.append(Vector2(k[1], length * (i + k[0]) / 10.0))
	section.append_array(PackedVector2Array([Vector2(0.076, length), Vector2(0, length)]))
	var toe := _node(pedal, "ToePad", preload("res://scripts/model/parts/revolved_mesh.gd").build(section, 0.0, TAU, 28), rubber, here + _spot(1, RUBBER_X.x, LEVER_TOE))
	toe.rotation.z = -PI * 0.5
	var dome := SphereMesh.new()
	dome.radius = 0.055
	dome.height = 0.06
	var cap := _node(pedal, "ToeCap", dome, alloy, here + _spot(1, RUBBER_X.y, LEVER_TOE))
	cap.rotation.z = -PI * 0.5
	pedal.set_meta("ball", RearR1M.at(Vector3.ZERO, 0.0, LEVER_BALL - LEVER_PIVOT))
	pedal.set_meta("up", LEVER_TURN)
	BikeChassis.add_member(pedal, "ShiftPedalArm", RearR1M.at(Vector3.ZERO, 0.0, Vector2(94, -128.5) - LEVER_PIVOT), pedal.get_meta("ball"), 0.03, steel)
	_add_stand(controls, pivot, steel, rubber, alloy)
	return pedal


static func _boot(parent: Node3D, at: Vector3, rubber: Material) -> void:
	var shape := SphereMesh.new()
	shape.radius = 0.092
	shape.height = 0.215
	_node(parent, "RodEnd", shape, rubber, at).set_meta("part", "RodEnd")


# The bracket hangs under the frame's leg (how it is bolted there is hidden, so that is an estimate). The lever's bolt
# screws into it, and the sidestand folds back along the exhaust box.
static func _add_stand(controls: Node3D, pivot: Vector3, steel: Material, rubber: Material, alloy: Material) -> void:
	_node(controls, "StandBracket", _cast(_rounded(BRACKET), [], BRACKET_X.x, BRACKET_X.y, 2.0), alloy, pivot)
	BikeChassis.add_member(controls, "LeverPost", pivot + _spot(1, BRACKET_X.x, LEVER_PIVOT), pivot + _spot(1, LEVER_X.x - 2.0, LEVER_PIVOT), 0.10, alloy)
	BikeChassis.add_member(controls, "LeverPostWeb", pivot + _spot(1, BRACKET_X.y - 6.0, LEVER_PIVOT), pivot + _spot(1, BRACKET_X.y - 6.0, LEVER_PIVOT + Vector2(-8, -16)), 0.06, alloy)
	_socket_bolt(controls, "LeverBolt", pivot, 1, LEVER_PIVOT, LEVER_X.x - 2.0, LEVER_X.y + 5.0, 10.0, steel)
	for i in BRACKET_SCREWS.size():
		_socket_bolt(controls, "StandScrew%d" % i, pivot, 1, BRACKET_SCREWS[i], BRACKET_X.y - 5.0, BRACKET_X.y + 3.5, 4.8, steel)
	BikeChassis.add_member(controls, "StandPivotWasher", pivot + _spot(1, BRACKET_X.y, STAND_PIVOT), pivot + _spot(1, BRACKET_X.y + 2.0, STAND_PIVOT), 0.125, steel)
	var nut := CylinderMesh.new()
	nut.radial_segments = 6
	nut.rings = 0
	nut.height = 0.07
	nut.top_radius = 0.092
	nut.bottom_radius = 0.092
	var hex := _node(controls, "StandPivotNut", nut, steel, pivot + _spot(1, BRACKET_X.y + 5.5, STAND_PIVOT))
	hex.rotation.z = PI * 0.5
	BikeChassis.add_member(controls, "StandPivotBolt", pivot + _spot(1, BRACKET_X.x - 1.0, STAND_PIVOT), pivot + _spot(1, BRACKET_X.y + 12.0, STAND_PIVOT), 0.05, steel)
	var stand := Node3D.new()
	stand.name = "Sidestand"
	stand.position = pivot
	controls.add_child(stand)
	var leg := _node(stand, "StandLeg", _cast(STAND, [], STAND_X.x, STAND_X.y, 2.0), alloy)
	leg.basis = Basis(Vector3.RIGHT, Vector3.UP, Vector3(-STAND_SPLAY, 0, 1))
	_node(stand, "StandFoot", _cast(STAND_FOOT, [], 155.0, 187.0, 2.0), alloy)
	var splay := func(p: Vector2, out: float) -> Vector3: return _spot(1, out - STAND_SPLAY * p.x, p)
	BikeChassis.add_member(stand, "StandTang", splay.call(TANG[0], 159.0), splay.call(TANG[1], 175.0), 0.035, alloy)
	var knob := SphereMesh.new()
	knob.radius = 0.05
	knob.height = 0.10
	_node(stand, "StandTangEnd", knob, alloy, splay.call(TANG[1], 175.0))
	# the return spring, in its black sleeve, from a stud in the bracket to a lug on the leg
	var x := 169.0
	BikeChassis.add_member(controls, "StandSpringStud", pivot + _spot(1, BRACKET_X.y - 4.0, Vector2(14.5, -124)), pivot + _spot(1, x + 2.0, Vector2(14.5, -124)), 0.035, steel)
	BikeChassis.add_member(stand, "StandSpringLug", splay.call(SPRING[3], 157.0), splay.call(SPRING[3], x - 2.0), 0.04, alloy)
	CableMesh.add(stand, "StandSpring", PackedVector3Array([_spot(1, x, Vector2(14.5, -121)), _spot(1, x, SPRING[1]), _spot(1, x, SPRING[2]), splay.call(SPRING[3], x - 4.0)]), 0.012, steel)
	BikeChassis.add_member(stand, "StandSpringSleeve", _spot(1, x, SPRING[1]), _spot(1, x, SPRING[2]), 0.082, rubber)


# From the shaft's ball down to the lever's: the parts in the photo, top to bottom. Built hanging down local -Y.
static func build_rod(rod: Node3D, length: float, steel: Material) -> void:
	var black := _finish(Color(0.035, 0.035, 0.04), 0.1, 0.6)
	var tube := _finish(Color(0.05, 0.05, 0.055), 0.6, 0.3)
	var down := func(mm: float) -> Vector3: return Vector3(0, -mm * MM, 0)
	_boot(rod, Vector3.ZERO, black)
	_boot(rod, Vector3(0, -length, 0), black)
	BikeChassis.add_member(rod, "RodThread2", down.call(4.0), down.call(28.0), 0.03, steel)
	BikeChassis.add_member(rod, "RodNutUpper", down.call(20.0), down.call(26.0), 0.055, steel)
	BikeChassis.add_member(rod, "SensorNeck", down.call(26.0), down.call(48.0), 0.062, black)
	BikeChassis.add_member(rod, "SensorBody", down.call(46.0), down.call(88.0), 0.115, black)
	BikeChassis.add_member(rod, "SensorPlug", Vector3(0, -0.62, 0.06), Vector3(0, -0.62, 0.20), 0.085, black)
	BikeChassis.add_member(rod, "SensorCollar", down.call(80.0), down.call(90.0), 0.13, black)
	BikeChassis.add_member(rod, "SensorTaper", down.call(116.0), down.call(88.0), 0.075, black, 0.10)
	BikeChassis.add_member(rod, "RodThread", down.call(114.0), down.call(126.0), 0.03, steel)
	BikeChassis.add_member(rod, "RodNutLower", down.call(124.0), down.call(129.0), 0.055, steel)
	BikeChassis.add_member(rod, "Rod", down.call(128.0), Vector3(0, -length, 0), 0.048, tube, 0.062)


# The clamp arm on the shift shaft's splines, with its pinch bolt. arm: from the shaft to the ball.
static func build_shaft_arm(spindle: Node3D, x: float, arm: Vector3, steel: Material) -> void:
	var alloy := _finish(Color(0.70, 0.70, 0.71), 0.8, 0.42)
	BikeChassis.add_member(spindle, "ShiftClamp", Vector3(x - 0.06, 0, 0), Vector3(x + 0.06, 0, 0), 0.085, alloy)
	BikeChassis.add_member(spindle, "ShiftArm", Vector3(x, 0, 0), Vector3(x, 0, 0) + arm, 0.04, alloy)
	BikeChassis.add_member(spindle, "ShiftPinchBolt", Vector3(x, 0.02, -0.11), Vector3(x, 0.10, -0.11), 0.03, steel)
	BikeChassis.add_member(spindle, "ShiftClampLug", Vector3(x, 0.03, -0.14), Vector3(x, 0.03, -0.05), 0.05, alloy)
