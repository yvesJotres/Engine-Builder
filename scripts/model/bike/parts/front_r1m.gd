class_name FrontR1M
extends RefCounted

# The 2015 YZF-R1M's front end: Ohlins fork legs, floating 320 mm discs and radial four-piston calipers.
# Outlines traced from side photos straightened to millimetres; sources, scale and gaps: docs/front_suspension_references.md
# Everything across the bike (plate thicknesses, the gaps beside the disc) is an estimate: no front view was measured.

const MM := 0.01

# Along the leg from the axle, mm.
const SEAL := 185.0
const COLLAR := Vector2(191.0, 227.0)
const NECK_END := 280.0
const STEP := 565.0
const LEG := 728.0 # the cap's top is 9 mm above this
const LOWER_YOKE := 472.0 # read on the bare 2015 R1, whose yoke shows
const TOP_YOKE := 702.0 # its top face is just under the caps
const CLIP_ON := 650.0

# The foot, seen from the bike's left: (behind the leg's axis, up the leg), mm.
const WEB := [Vector2(0, 86), Vector2(16, 89), Vector2(30, 98), Vector2(45, 109), Vector2(65.8, 122), Vector2(75, 108.9), Vector2(68, 102), Vector2(64, 88),
	Vector2(63.5, 72), Vector2(67, 58), Vector2(73, 47), Vector2(92, 40), Vector2(126.1, 36.1), Vector2(136.5, 21.4), Vector2(110, 11), Vector2(85, 13),
	Vector2(50, 10), Vector2(30, 6), Vector2(22, 0), Vector2(0, 0)]
const RIBS := [[Vector2(14, 78), Vector2(66, 111), Vector2(62, 118), Vector2(12, 87)], [Vector2(18, 9), Vector2(112, 13), Vector2(112, 21), Vector2(18, 17)]]
const CLAMP := [Vector2(-23, 22), Vector2(-23, -6), Vector2(-32, -12), Vector2(-32, -27), Vector2(18, -27), Vector2(23, -10), Vector2(23, 22)]
const WEB_X := Vector2(14, 36) # outboard of the disc's middle

# The caliper: (from the axle, along the disc towards its upper end), mm, about a line this far round from square to the leg.
const CALIPER_TURN := 35.1
const BODY := [Vector2(124, -61), Vector2(171, -61), Vector2(171, -44), Vector2(166, -38), Vector2(163, -30), Vector2(164, -12), Vector2(172, -6), Vector2(174, 3),
	Vector2(171, 11), Vector2(165, 16), Vector2(166, 40), Vector2(168, 46), Vector2(168, 62), Vector2(124, 62), Vector2(124, 46), Vector2(131, 40),
	Vector2(126, 28), Vector2(125, 18), Vector2(129, 4), Vector2(126, -6), Vector2(125, -24), Vector2(130, -36), Vector2(124, -43)]
const BRIDGES := [[Vector2(163, -61), Vector2(171, -61), Vector2(171, -44), Vector2(163, -38)], [Vector2(163, -8), Vector2(172, -6), Vector2(174, 3), Vector2(171, 11), Vector2(163, 13)],
	[Vector2(163, 40), Vector2(168, 46), Vector2(168, 62), Vector2(163, 62)]]
const PAD := [Vector2(127, -34), Vector2(157, -34), Vector2(157, 35), Vector2(127, 35)]
const PISTONS := [Vector3(144.5, 20, 18.5), Vector3(143.5, -20.5, 16.5)] # the caps on the body: x and y as above, then the radius
const MOUNT_BOLTS := [53.0, -52.0] # 105 mm apart on the photos
const GAP := 8.5 # from the disc's middle to a half

# The disc, from its centre.
const DISC := 160.0
const RING := 125.0
const DRILLED := [148.5, 132.0, 142.0, 151.5, 135.5, 151.5, 142.0, 132.0] # one eighth of a turn, the first in line with a button
const DRILL := 2.9
const BUTTONS := 8
const BUTTON_AT := 111.5
const BUTTON := 9.0
const BOLT_AT := 75.0
const SLOTS := Vector2(39, 49) # the ABS ring's, from the axle
const SLOT_COUNT := 48
const DISC_TURN := 26.6 # degrees the disc is turned on the wheel; a button then lines up with a wheel bolt

static var _meshes := {} # the discs are drilled once, not on every rebuild


static func _polar(r: float, degrees: float) -> Vector2:
	return Vector2.from_angle(deg_to_rad(degrees)) * r


static func _circle(centre: Vector2, radius: float, steps := 12) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in steps:
		points.append(centre + Vector2.from_angle(TAU * i / steps) * radius)
	return points


# A flat plate between two planes across the axle, with holes right through. The outline's x runs along local Y, its y along
# local Z; `to` turns drawing millimetres into those. The faces are cut into strips at every hole's middle, so that no strip
# has a hole inside it: triangulate_polygon cannot fill those.
static func plate(outline: PackedVector2Array, holes: Array, near: float, far: float, to := Transform2D.IDENTITY) -> ArrayMesh:
	outline = to * outline
	holes = holes.map(func(hole: PackedVector2Array) -> PackedVector2Array: return to * hole)
	var box := _bounds(outline)
	var cuts := [box.position.x, box.end.x]
	for hole: PackedVector2Array in holes:
		cuts.append(_bounds(hole).get_center().x)
	cuts.sort()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in cuts.size() - 1:
		if cuts[i + 1] - cuts[i] < 1e-4:
			continue
		var strip := Rect2(cuts[i], box.position.y - 1.0, cuts[i + 1] - cuts[i], box.size.y + 2.0)
		var pieces := Geometry2D.intersect_polygons(outline, PackedVector2Array([strip.position, Vector2(strip.end.x, strip.position.y), strip.end, Vector2(strip.position.x, strip.end.y)]))
		for hole: PackedVector2Array in holes:
			if not _bounds(hole).intersects(strip):
				continue
			var left: Array[PackedVector2Array] = []
			for piece in pieces:
				left.append_array(Geometry2D.clip_polygons(piece, hole))
			pieces = left
		for piece in pieces:
			var order := Geometry2D.triangulate_polygon(piece)
			for t in range(0, order.size(), 3):
				for face: Array in [[near, -1.0], [far, 1.0]]:
					_triangle(surface, [order[t], order[t + 1], order[t + 2]].map(func(k: int) -> Vector3: return Vector3(face[0], piece[k].x, piece[k].y)),
						Vector3(signf(far - near) * face[1], 0, 0))
	_wall(surface, outline, near, far, 1.0)
	for hole: PackedVector2Array in holes:
		_wall(surface, hole, near, far, -1.0)
	return preload("res://scripts/model/parts/mesh_finish.gd").commit(surface, 40.0, true)


static func _bounds(points: PackedVector2Array) -> Rect2:
	var box := Rect2(points[0], Vector2.ZERO)
	for point in points:
		box = box.expand(point)
	return box


static func _wall(surface: SurfaceTool, points: PackedVector2Array, near: float, far: float, facing: float) -> void:
	if Geometry2D.is_polygon_clockwise(points):
		facing = -facing
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		if a.is_equal_approx(b):
			continue
		var out := Vector2(b.y - a.y, a.x - b.x).normalized() * facing
		var normal := Vector3(0, out.x, out.y)
		var corners := [Vector3(near, a.x, a.y), Vector3(near, b.x, b.y), Vector3(far, b.x, b.y), Vector3(far, a.x, a.y)]
		_triangle(surface, [corners[0], corners[1], corners[2]], normal)
		_triangle(surface, [corners[0], corners[2], corners[3]], normal)


static func _triangle(surface: SurfaceTool, corners: Array, normal: Vector3) -> void:
	# Godot draws the side whose corners run clockwise
	var turned: Vector3 = (corners[1] - corners[0]).cross(corners[2] - corners[0])
	for k: int in ([0, 2, 1] if turned.dot(normal) > 0.0 else [0, 1, 2]):
		surface.set_normal(normal)
		surface.add_vertex(corners[k])


static func _part(parent: Node3D, part_name: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.material_override = material
	parent.add_child(part)
	return part


# side: +1 for the rider's left. The leg's rod, tubes, casting and the arms that carry the caliper.
static func add_leg(host: Node3D, parent: Node3D, side: int, steel: Material) -> void:
	var parts: BikeRunningGear = host._running_gear
	var ends := BikeForks.leg(host, side)
	var axis := BikeForks.leg_basis(ends).y
	var at := func(mm: float) -> Vector3: return ends[0] + axis * mm * MM
	var gold := Materials.custom(Color(0.80, 0.60, 0.14), 0.30, 0.55)
	var cast := Materials.alu()
	var inner := parts.fork_stanchion_radius
	var outer := parts.fork_outer_radius()
	BikeChassis.add_member(parent, "ForkLower%d" % side, at.call(50.0), at.call(SEAL + 20.0), inner, Materials.custom(Color(0.72, 0.66, 0.50), 0.18, 0.75))
	BikeChassis.add_member(parent, "ForkDustSeal%d" % side, at.call(SEAL), at.call(COLLAR.x), inner + 0.03, Materials.tyre())
	BikeChassis.add_member(parent, "ForkSealCollar%d" % side, at.call(COLLAR.x), at.call(COLLAR.y), 0.27, gold)
	BikeChassis.add_member(parent, "ForkNeck%d" % side, at.call(COLLAR.y), at.call(NECK_END), 0.245, gold, 0.29)
	BikeChassis.add_member(parent, "ForkBody%d" % side, at.call(NECK_END), at.call(STEP), 0.29, gold)
	BikeChassis.add_member(parent, "ForkUpper%d" % side, at.call(STEP), ends[1], outer, gold)
	BikeChassis.add_member(parent, "ForkAxleCasting%d" % side, at.call(0.0), at.call(90.0), parts.fork_foot_radius(), cast, 0.235)
	# from here on in the leg's own frame: x across the bike, y up the leg, z forward
	var foot := Node3D.new()
	foot.name = "ForkFoot%d" % side
	foot.transform = Transform3D(BikeForks.leg_basis(ends), ends[0])
	parent.add_child(foot)
	var disc_x: float = side * (host._front_half + 0.06) - ends[0].x
	var from_side := Transform2D(Vector2(0, -MM), Vector2(MM, 0), Vector2.ZERO) # (behind, up) to (up, forward)
	var near := disc_x + side * WEB_X.x * MM
	var far := disc_x + side * WEB_X.y * MM
	_part(foot, "CaliperArm", plate(PackedVector2Array(WEB), [], near, far, from_side), cast)
	for i in RIBS.size():
		_part(foot, "ArmRib%d" % i, plate(PackedVector2Array(RIBS[i]), [], far - side * 0.02, far + side * 0.05, from_side), cast)
	var half := BikeForks.BOSS_HALF
	_part(foot, "PinchClamp", plate(PackedVector2Array(CLAMP), [], -half, half, from_side), cast)
	BikeChassis.add_member(parent, "ForkAxleBoss%d" % side, ends[0] - Vector3(half, 0, 0), ends[0] + Vector3(half, 0, 0), 0.215, cast)
	for i in 2:
		var bolt := Vector3((i - 0.5) * 0.24, -0.20, 0.0)
		BikeChassis.add_member(foot, "PinchBolt%d" % i, bolt - Vector3(0, 0, 0.20), bolt + Vector3(0, 0, 0.36), 0.045, steel)


static func add_disc(wheel: Node3D, x: float, steel: Material, dark: Material, suffix: String, has_abs: bool) -> void:
	var side := signf(x)
	if _meshes.is_empty():
		_build_disc()
	var rotor := _part(wheel, "BrakeRotor" + suffix, _meshes.ring, Materials.brake_track(steel))
	rotor.position.x = x
	rotor.rotation_degrees.x = DISC_TURN
	var carrier := _part(wheel, "RotorCarrier" + suffix, _meshes.carrier, dark)
	carrier.position.x = x - side * BikeBrakes.CARRIER_OFFSET
	carrier.rotation_degrees.x = DISC_TURN
	for i in BUTTONS:
		var at := _polar(BUTTON_AT, 360.0 * i / BUTTONS) * MM
		BikeChassis.add_member(rotor, "Bobbin%d" % i, Vector3(-0.055, at.x, at.y), Vector3(0.050, at.x, at.y), BUTTON * MM, steel)
		BikeChassis.add_member(rotor, "BobbinBore%d" % i, Vector3(-0.056, at.x, at.y), Vector3(0.051, at.x, at.y), BUTTON * 0.45 * MM, dark)
	# five bosses on the hub reach out to the carrier; the bolts go through it into them
	var hub := wheel.get_node_or_null("Rim/RimHub") as MeshInstance3D
	var from: float = side * ((hub.mesh as CylinderMesh).height * 0.5 - 0.02) if hub != null else 0.0
	var face := carrier.position.x - side * BikeBrakes.CARRIER_THICKNESS * 0.5
	var star := PackedVector2Array()
	for i in 5:
		for p: Vector2 in [Vector2(36, -36), Vector2(63, -11), Vector2(80, -9), Vector2(85, 0), Vector2(80, 9), Vector2(63, 11)]:
			star.append(_polar(p.x, DISC_TURN + 72.0 * i + p.y) * MM)
		var at := _polar(BOLT_AT, DISC_TURN + 72.0 * i) * MM
		BikeChassis.add_member(wheel, "RotorBolt%d%s" % [i, suffix], Vector3(face - side * 0.10, at.x, at.y), Vector3(face + side * 0.095, at.x, at.y), 0.055, steel)
	_part(wheel, "DiscMount" + suffix, plate(star, [_circle(Vector2.ZERO, 0.24, 24)], from, face), dark)
	if has_abs:
		var tone := _part(carrier, "ABSToneRing" + suffix, _meshes.tone, steel)
		tone.position.x = side * (BikeBrakes.CARRIER_THICKNESS + BikeBrakes.TONE_RING_THICKNESS) * 0.5


static func _build_disc() -> void:
	var to := Transform2D().scaled(Vector2(MM, MM))
	var bore := PackedVector2Array()
	var rim := PackedVector2Array()
	var hub := PackedVector2Array()
	var drilled := []
	var windows := []
	for i in BUTTONS:
		var turn := 360.0 * i / BUTTONS
		# the ring comes in to an ear at every button, and the carrier has a notch round the ear
		for p: Vector2 in [Vector2(RING, -15), Vector2(RING, -7.5), Vector2(120, -5.5), Vector2(112, -5), Vector2(106, -4), Vector2(104.5, 0), Vector2(106, 4), Vector2(112, 5),
				Vector2(120, 5.5), Vector2(RING, 7.5), Vector2(RING, 15), Vector2(RING, 22.5)]:
			bore.append(_polar(p.x, turn + p.y))
		for p: Vector2 in [Vector2(107.5, -15), Vector2(107.5, -6), Vector2(103.5, -3), Vector2(103.5, 3), Vector2(107.5, 6), Vector2(107.5, 15), Vector2(107.5, 22.5)]:
			rim.append(_polar(p.x, turn + p.y))
		windows.append(PackedVector2Array([Vector2(100.5, 9.5), Vector2(102, 16), Vector2(102, 29), Vector2(100.5, 35.5), Vector2(92, 30), Vector2(86.5, 22.5), Vector2(92, 15)].map(
			func(p: Vector2) -> Vector2: return _polar(p.x, turn + p.y))))
		windows.append(PackedVector2Array([Vector2(87, -3.5), Vector2(98, 0), Vector2(87, 3.5), Vector2(83, 3), Vector2(83, -3)].map(
			func(p: Vector2) -> Vector2: return _polar(p.x, turn + p.y))))
		for k in DRILLED.size():
			drilled.append(_circle(_polar(DRILLED[k], turn - 45.0 * k / DRILLED.size()), DRILL, 8))
	for i in 5:
		for p: Vector2 in [Vector2(62, -7), Vector2(62, 7), Vector2(70, 14), Vector2(77, 21), Vector2(77, 36), Vector2(77, 51), Vector2(70, 58)]:
			hub.append(_polar(p.x, 72.0 * i + p.y))
	# the ABS ring, held by a tab under each wheel bolt
	var tabs := PackedVector2Array()
	for i in 5:
		for p: Vector2 in [Vector2(52, -36), Vector2(52, -24), Vector2(54, -12), Vector2(76, -6), Vector2(81, 0), Vector2(76, 6), Vector2(54, 12), Vector2(52, 24)]:
			tabs.append(_polar(p.x, 72.0 * i + p.y))
	var slots := [_circle(Vector2.ZERO, 35.0, 48)]
	var wide := 360.0 / SLOT_COUNT * 0.25
	for i in SLOT_COUNT:
		var turn := 360.0 * i / SLOT_COUNT
		slots.append(PackedVector2Array([_polar(SLOTS.x, turn - wide), _polar(SLOTS.y, turn - wide), _polar(SLOTS.y, turn + wide), _polar(SLOTS.x, turn + wide)]))
	var half := BikeBrakes.TONE_RING_THICKNESS * 0.5
	_meshes.tone = plate(tabs, slots, -half, half, to)
	half = BikeBrakes.ROTOR_THICKNESS * 0.5
	_meshes.ring = plate(_circle(Vector2.ZERO, DISC, 128), [bore] + drilled, -half, half, to)
	half = BikeBrakes.CARRIER_THICKNESS * 0.5
	_meshes.carrier = plate(rim, [hub] + windows, -half, half, to)


# The caliper's local X is the axle, Y points out from it and Z runs along the disc, up at its upper end.
static func add_caliper(parent: Node3D, part_name: String, centre: Vector3, side: float, rake_deg: float, steel: Material, dark: Material) -> Node3D:
	var angle := deg_to_rad(180.0 - CALIPER_TURN + rake_deg)
	var radial := Vector3(0.0, sin(angle), cos(angle))
	var caliper := Node3D.new()
	caliper.name = part_name
	caliper.transform = Transform3D(Basis(Vector3.RIGHT, radial, Vector3.RIGHT.cross(radial)), centre + radial * DISC * MM)
	parent.add_child(caliper)
	var body := Materials.alu()
	var to := Transform2D(Vector2(MM, 0), Vector2(0, MM), Vector2(-DISC * MM, 0))
	for half: float in [-1.0, 1.0]:
		var x := half * GAP * MM
		_part(caliper, "Half%d" % (1 if half > 0.0 else 0), plate(PackedVector2Array(BODY), [], x, half * (0.30 if half == side else 0.27), to), body)
		_part(caliper, "Pad%d" % (1 if half > 0.0 else 0), plate(PackedVector2Array(PAD), [], half * 0.034, x + half * 0.03, to), dark)
	for i in BRIDGES.size():
		_part(caliper, "Bridge%d" % i, plate(PackedVector2Array(BRIDGES[i]), [], -0.10, 0.10, to), body)
	for i in PISTONS.size():
		var cap: Vector3 = PISTONS[i]
		var at := to * Vector2(cap.x, cap.y)
		BikeChassis.add_member(caliper, "PistonCap%d" % i, Vector3(side * 0.28, at.x, at.y), Vector3(side * 0.325, at.x, at.y), cap.z * MM, steel)
	# the bolts run in along the disc's radius, through the caliper's ends into the fork's arms
	for i in MOUNT_BOLTS.size():
		var along: float = MOUNT_BOLTS[i]
		var bolt := func(r: float) -> Vector3:
			var at := to * Vector2(r, along)
			return Vector3(side * 0.21, at.x, at.y)
		BikeChassis.add_member(caliper, "MountBolt%d" % i, bolt.call(110.0), bolt.call(170.0), 0.05, steel)
		BikeChassis.add_member(caliper, "MountBoltHead%d" % i, bolt.call(168.0), bolt.call(178.0), 0.08, steel)
	return caliper

