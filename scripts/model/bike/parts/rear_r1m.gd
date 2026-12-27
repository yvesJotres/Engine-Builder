class_name RearR1M
extends RefCounted

# The 2015 YZF-R1M's rear brake: the 220 mm disc, the one-piston sliding caliper on top of the arm, the master cylinder and
# its cup, and the footrest hangers that carry them. Outlines traced from side photos of the 2015 R1 and R1M, straightened
# to millimetres: (ahead, up). Sources, scale and gaps: docs/brake_references.md
# Everything across the bike is an estimate: no rear view was measured.

const MM := FrontR1M.MM

# From the rear axle.
const BODY := [Vector2(-49.1, 134.3), Vector2(-38.3, 136.7), Vector2(-26.3, 131.2), Vector2(-8.4, 129.3), Vector2(7.5, 134.6), Vector2(12.7, 137.5), Vector2(17.7, 138.1), Vector2(23.6, 135), Vector2(26.3, 127.4), Vector2(23.5, 120.3), Vector2(16.9, 117.5), Vector2(9.2, 111.4), Vector2(2.2, 104.4), Vector2(0.5, 88.5), Vector2(-6.3, 76.7), Vector2(-15.8, 73.5), Vector2(-24.3, 72.3), Vector2(-30.7, 64), Vector2(-32.2, 52.9), Vector2(-37.3, 47.9), Vector2(-42.4, 46.8), Vector2(-48.3, 49.8), Vector2(-51, 57.5), Vector2(-48.1, 65.1), Vector2(-42.7, 69.4), Vector2(-44.5, 79.4), Vector2(-49.2, 86.9), Vector2(-53.5, 92.9), Vector2(-60.1, 93.4), Vector2(-66.3, 97.1), Vector2(-67.8, 102.8), Vector2(-65, 108.8), Vector2(-58.5, 110.9), Vector2(-53, 110.3), Vector2(-55.1, 123.8)]
const PAD := [Vector2(-66.3, 97.1), Vector2(-62.1, 90.4), Vector2(-54.2, 86), Vector2(-48.4, 81.2), Vector2(-42.7, 70.1), Vector2(-21.4, 73.4), Vector2(-4, 79.3), Vector2(1.7, 99.6), Vector2(13, 100.5), Vector2(14.4, 107.3), Vector2(-8.4, 116), Vector2(-48.1, 110.5)]
const BRACKET := [Vector2(25.4, 132), Vector2(39.8, 123.4), Vector2(51.4, 113.8), Vector2(51.5, 88.7), Vector2(39.9, 45.2), Vector2(35.5, 17.8), Vector2(38.1, -10.4), Vector2(27.7, -42.8), Vector2(22.2, -54.8), Vector2(14.7, -59.6), Vector2(-5.9, -56), Vector2(-6.8, -39.1), Vector2(-19.2, -11.3), Vector2(-21.5, 7.1), Vector2(-26.3, 27.2), Vector2(-35.7, 43.5), Vector2(-47.6, 49.7), Vector2(-51, 57.7), Vector2(-45.9, 65.6), Vector2(-33.6, 63.6), Vector2(-25, 65.4), Vector2(-10.8, 67.4), Vector2(1.1, 74.5), Vector2(8.5, 84.9), Vector2(10, 98.7), Vector2(6.8, 114.4), Vector2(6.9, 128.4), Vector2(14.8, 137.3)]
const PINS := [Vector2(16.2, 128.5), Vector2(-41.3, 56.4)]
const PAD_PIN := Vector2(-59.2, 101.9)
const PISTON := Vector2(-18, 94)
const BOSS := [Vector2(-19, 115.1), Vector2(-21.2, 130)]
const BANJO := Vector2(-18.9, 136)
const WASHER := 1.5 # the sealing washer under the banjo, an estimate
const HOSE_OUT := Vector2(31, 150)
const BLEEDER := [Vector2(-38.8, 119.3), Vector2(-57.1, 130.7)]
const PICKUP := Vector2(2.1, -46.8)
const PICKUP_BOLT := Vector2(16.6, -45.8)
const PISTON_R := 18.7

# The disc, from its centre. The drilling repeats five times.
const DISC := 110.0
const DRILLED := [97.0, 84.0, 92.5, 101.0, 88.0, 101.0, 92.5, 84.0]
const DRILL := 3.5
const LOBE := -9.0 # degrees from the first hole to the middle of an opening
const BOLT_AT := 61.3 # the five bolts sit halfway between the openings
const SLOTS := Vector2(42.5, 48.8)
const INSET := 0.16 # the disc stands this much further in than on the other bikes: the bracket goes between it and the arm (estimate)

# From the swingarm pivot.
const HANGER_RIGHT := [Vector2(-151.8, 84), Vector2(-101.4, 67.1), Vector2(-65.7, 61.5), Vector2(-49, 59.9), Vector2(-41.4, 47.9), Vector2(-45.6, 34), Vector2(-64.4, 30.8), Vector2(-107.5, 13.6), Vector2(-108.9, -7.7), Vector2(-88.2, -22.3), Vector2(-63.5, -18.9), Vector2(-48.2, -17), Vector2(-36.2, -31.9), Vector2(-46.9, -47.8), Vector2(-96.8, -43.9), Vector2(-158.2, -47.7), Vector2(-191.3, -49.1), Vector2(-200.2, -34), Vector2(-197.2, -19.7), Vector2(-171.9, -2.1), Vector2(-170.8, 28.7), Vector2(-175.9, 35.6), Vector2(-160, 52.9), Vector2(-159.6, 71.8)]
const HANGER_RIGHT_HOLE := [Vector2(-143.6, 55.9), Vector2(-100.5, 44.7), Vector2(-102.6, 39.9), Vector2(-151.1, 10.6), Vector2(-154.3, 29.4)]
const GUARD_RIGHT := [Vector2(-252.1, 103.5), Vector2(-245.1, 106.6), Vector2(-218.9, 103.7), Vector2(-190.3, 97.8), Vector2(-147, 81.8), Vector2(-140.7, 72.6), Vector2(-146, 58.2), Vector2(-150.1, 41.4), Vector2(-156.5, 25.8), Vector2(-168.3, 25.3), Vector2(-183.2, 41.2), Vector2(-192.6, 39.7), Vector2(-216.1, 35.1), Vector2(-226.2, 50.1), Vector2(-246.5, 82.4)]
const GUARD_RIGHT_HOLE := [Vector2(-237.5, 94.6), Vector2(-189.7, 84.8), Vector2(-175.1, 73.5), Vector2(-200.6, 61.8)]
const HANGER_LEFT := [Vector2(-48.4, 59.1), Vector2(-62.6, 61.5), Vector2(-72, 56.8), Vector2(-199.9, -12.7), Vector2(-204.6, -23.4), Vector2(-203.5, -37.6), Vector2(-166.8, -44.7), Vector2(-91.1, -44.9), Vector2(-58, -46.1), Vector2(-39.1, -37.9), Vector2(-40.3, -23.7), Vector2(-53.3, -18.9), Vector2(-91.1, -21.2), Vector2(-119.5, -10.5), Vector2(-110, -2.3), Vector2(-105.2, 19), Vector2(-69.7, 31.9), Vector2(-56.7, 31.9), Vector2(-46, 42.5)]
const GUARD_LEFT := [Vector2(-101.6, 41.5), Vector2(-109.9, 50.9), Vector2(-164.2, 80.6), Vector2(-251.7, 105.6), Vector2(-255.2, 99.7), Vector2(-213.9, 50), Vector2(-176.2, 26.2), Vector2(-166.7, 8.5), Vector2(-158.4, 13.2), Vector2(-161.9, 33.3), Vector2(-157.2, 47.5), Vector2(-140.6, 48.6), Vector2(-109.9, 35.6)]
const GUARD_LEFT_HOLE := [Vector2(-166.6, 64.1), Vector2(-187.9, 75.9), Vector2(-244.6, 93.8), Vector2(-237.5, 80.8), Vector2(-190.3, 54.6), Vector2(-171.4, 57)]
const HANGER_BOLTS := [Vector2(-58.8, 47.2), Vector2(-52.4, -32.2)] # both photos, within 2 mm
const GUARD_BOLTS := {-1: [Vector2(-151.3, 72.2), Vector2(-165.2, 34.9)], 1: [Vector2(-109.9, 43.1), Vector2(-162.5, 15.6)]}
const PEG := Vector2(-186.6, -26.1)
const TOE := Vector2(-48.0, -75.0)
const MASTER := [Vector2(-199, -4.4), Vector2(-187.4, 29.2), Vector2(-169.6, 84.4), Vector2(-165.5, 98.8)] # clevis, boot, body top, outlet
const FEED_PORT := Vector2(-199.9, 72.5)
const FEED_HOSE := [Vector2(-123.5, 142), Vector2(-156.6, 141.8), Vector2(-179.8, 130.2), Vector2(-193.2, 110.7), Vector2(-200.6, 89.1)]
const CUP := [Vector2(-104.9, 139.2), Vector2(-106.3, 173.5), Vector2(-106.9, 188.1)]
const STRAP := [Vector2(-81.8, 165), Vector2(-75.1, 129.8), Vector2(-76.7, 109.6)]
const LINE_UP := [Vector2(-116.3, 84.3), Vector2(-87.7, 79.6), Vector2(-70.8, 99.2), Vector2(-71, 132.3)]
const LINE_BACK := [Vector2(-96.3, 143.1), Vector2(-94.2, 121.9), Vector2(-108.8, 102.4), Vector2(-143.2, 103.3), Vector2(-179.2, 116.0), Vector2(-210.8, 136.0), Vector2(-235.2, 152.7), Vector2(-261.5, 158.7)]
const CUP_R := 18.0
const FEED_R := 0.065 # the wide low-pressure hose

# Across the bike, scene units, all estimates.
const HANGER_X := Vector2(1.82, 1.90)
const MASTER_X := 1.69
const CUP_X := 2.23
const STRAP_X := 2.46
const PEG_X := Vector2(2.06, 2.91)
const PEDAL_X := 1.99
const MODULE := Vector3(-1.2, 2.10, -0.62) # the ABS unit, from the pivot: out of sight in the photos, so its place is an estimate

# The front lines, from the pivot: along the inside of the right-hand spar, under the tubes that cross it, then out over
# its top behind the headstock. Out of sight in the photos, so this route is an estimate.
const SPAR_LINES := [Vector3(-2.00, 2.55, 0.10), Vector3(-2.09, 2.50, 0.73), Vector3(-2.09, 2.71, 1.53), Vector3(-2.09, 2.93, 2.33),
	Vector3(-2.08, 2.98, 2.73), Vector3(-2.06, 3.23, 3.13), Vector3(-1.94, 3.73, 3.63), Vector3(-1.72, 4.12, 3.98),
	Vector3(-1.42, 4.49, 4.35), Vector3(-1.45, 4.63, 4.65), Vector3(-1.75, 4.45, 5.05)]
const SPAR_CLIPS := [1, 3] # at these points a clip holds both lines to the spar's inner wall
const SPAR_WALL := -2.18

const SIDE_ON := Transform2D(Vector2(0, MM), Vector2(MM, 0), Vector2.ZERO) # (ahead, up) to (up, ahead)

static var _meshes := {}


static func at(origin: Vector3, x: float, point: Vector2) -> Vector3:
	return Vector3(x, origin.y + point.y * MM, origin.z + point.x * MM)


static func add_disc(wheel: Node3D, x: float, steel: Material, dark: Material, has_abs: bool) -> void:
	if _meshes.is_empty():
		_build_disc()
	var side := signf(x)
	var half := BikeBrakes.ROTOR_THICKNESS * 0.5
	FrontR1M._part(wheel, "BrakeRotor", _meshes.ring, steel).position.x = x
	# the hub's own lobed flange carries the disc, and shows through its five openings
	var hub := wheel.get_node_or_null("Rim/RimHub") as MeshInstance3D
	var from: float = side * ((hub.mesh as CylinderMesh).height * 0.5 - 0.02) if hub != null else 0.0
	var face := x - side * half
	var carrier := FrontR1M._part(wheel, "RotorCarrier", FrontR1M.plate(_flange(), [FrontR1M._circle(Vector2.ZERO, 0.24, 24)], from, face), dark)
	for i in 5:
		for bolt: Array in [["RotorBolt", LOBE + 36.0, x + side * (half + 0.03), 0.08, steel], ["HubBolt", LOBE, face + side * 0.03, 0.045, steel]]:
			var p := FrontR1M._polar(BOLT_AT, 72.0 * i + bolt[1]) * MM
			BikeChassis.add_member(wheel, "%s%d" % [bolt[0], i], Vector3(face - side * 0.10, p.x, p.y), Vector3(bolt[2], p.x, p.y), bolt[3], bolt[4])
	if has_abs:
		FrontR1M._part(carrier, "ABSToneRing", _meshes.tone, steel).position.x = x + side * (half + BikeBrakes.TONE_RING_THICKNESS * 0.5)


static func _flange() -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 5:
		for p: Vector2 in [Vector2(55, -36), Vector2(61, -22), Vector2(61, -13), Vector2(66, -11), Vector2(72, -6), Vector2(74, 0), Vector2(72, 6), Vector2(66, 11), Vector2(61, 13), Vector2(61, 22)]:
			points.append(FrontR1M._polar(p.x, 72.0 * i + LOBE + p.y) * MM)
	return points


static func _build_disc() -> void:
	var to := Transform2D().scaled(Vector2(MM, MM))
	var bore := PackedVector2Array()
	var holes := []
	for i in 5:
		# an opening round each of the hub's lobes, and an ear for a bolt between them
		for p: Vector2 in [Vector2(53, -36), Vector2(53, -26), Vector2(59, -23), Vector2(61, -13), Vector2(66, -11), Vector2(72.5, -6), Vector2(74.4, 0), Vector2(72.5, 6), Vector2(66, 11),
				Vector2(61, 13), Vector2(59, 23), Vector2(53, 26)]:
			bore.append(FrontR1M._polar(p.x, 72.0 * i + LOBE + p.y))
		for k in DRILLED.size():
			holes.append(FrontR1M._circle(FrontR1M._polar(DRILLED[k], 72.0 * i - 9.0 * k), DRILL, 10))
	var half := BikeBrakes.ROTOR_THICKNESS * 0.5
	_meshes.ring = FrontR1M.plate(FrontR1M._circle(Vector2.ZERO, DISC, 128), [bore] + holes, -half, half, to)
	var slots := [FrontR1M._circle(Vector2.ZERO, 38.0, 48)]
	var count := BikeBrakes.TONE_RING_TEETH
	var wide := 360.0 / count * 0.25
	for i in count:
		var turn := 360.0 * i / count
		slots.append(PackedVector2Array([FrontR1M._polar(SLOTS.x, turn - wide), FrontR1M._polar(SLOTS.y, turn - wide), FrontR1M._polar(SLOTS.y, turn + wide), FrontR1M._polar(SLOTS.x, turn + wide)]))
	half = BikeBrakes.TONE_RING_THICKNESS * 0.5
	_meshes.tone = FrontR1M.plate(FrontR1M._circle(Vector2.ZERO, 54.0, 60), slots, -half, half, to)


# The bracket hangs on the axle, inside the arm; the caliper slides on it, on two pins. In the caliper's own frame x is
# across the bike from the disc's middle, y up and z ahead of the axle.
static func add_caliper(parent: Node3D, part_name: String, centre: Vector3, side: float, steel: Material, dark: Material) -> Node3D:
	var caliper := Node3D.new()
	caliper.name = part_name
	caliper.position = centre
	parent.add_child(caliper)
	var x := func(out: float) -> float: return side * out
	var spot := func(out: float, p: Vector2) -> Vector3: return at(Vector3.ZERO, side * out, p)
	var body := PackedVector2Array(BODY)
	var inside := FrontR1M._circle(Vector2.ZERO, DISC + 3.0, 96)
	FrontR1M._part(caliper, "Bracket", FrontR1M.plate(PackedVector2Array(BRACKET), [FrontR1M._circle(Vector2.ZERO, 14.0, 20)], x.call(0.05), x.call(0.12), SIDE_ON), dark)
	FrontR1M._part(caliper, "Half1", FrontR1M.plate(body, [], x.call(0.125), x.call(0.36), SIDE_ON), dark)
	# the piston's side reaches over the edge of the disc to the fixed jaw behind it
	for piece in Geometry2D.clip_polygons(body, inside):
		if FrontR1M._bounds(piece).get_area() > 300.0: # not the slivers
			FrontR1M._part(caliper, "Bridge", FrontR1M.plate(piece, [], x.call(-0.24), x.call(0.13), SIDE_ON), dark)
	FrontR1M._part(caliper, "Half0", FrontR1M.plate(PackedVector2Array(BODY.filter(func(p: Vector2) -> bool: return p.y > 72.0)), [], x.call(-0.24), x.call(-0.085), SIDE_ON), dark)
	for face: float in [-1.0, 1.0]:
		FrontR1M._part(caliper, "Pad%d" % (1 if face > 0.0 else 0), FrontR1M.plate(PackedVector2Array(PAD), [], x.call(face * 0.034), x.call(face * (0.13 if face > 0.0 else 0.09)), SIDE_ON), steel)
	BikeChassis.add_member(caliper, "PistonCap", spot.call(0.34, PISTON), spot.call(0.42, PISTON), PISTON_R * MM, dark)
	for i in PINS.size():
		BikeChassis.add_member(caliper, "SlidePin%d" % i, spot.call(0.06, PINS[i]), spot.call(0.40, PINS[i]), 0.055, steel)
	BikeChassis.add_member(caliper, "PadPin", spot.call(-0.20, PAD_PIN), spot.call(0.39, PAD_PIN), 0.045, steel)
	BikeChassis.add_member(caliper, "HoseBoss", spot.call(0.25, BOSS[0]), spot.call(0.25, BOSS[1]), 0.075, dark)
	BikeChassis.add_member(caliper, "Bleeder", spot.call(0.25, BLEEDER[0]), spot.call(0.25, BLEEDER[1]), 0.035, steel)
	return caliper


# The hose's eye lies flat on the boss on top of the caliper. As BikeBrakes.caliper_port: [eye centre, bolt axis].
static func caliper_port(caliper: Node3D, side: float) -> Array:
	var up := (BOSS[1] - BOSS[0] as Vector2).normalized()
	return [caliper.transform * at(Vector3.ZERO, side * 0.25, BOSS[1] + up * (BikeBrakes.BANJO_HEIGHT * 0.5 / MM + WASHER)), Vector3(0, up.y, up.x)]


# The hanger bolts to the back of the frame's leg; the heel guard is bolted to the outside of it.
static func add_rearset(controls: Node3D, pivot: Vector3, side: int, steel: Material, dark: Material, rubber: Material) -> void:
	var right := side < 0
	FrontR1M._part(controls, "RearsetHanger%d" % side, FrontR1M.plate(PackedVector2Array(HANGER_RIGHT if right else HANGER_LEFT),
		[PackedVector2Array(HANGER_RIGHT_HOLE)] if right else [], side * HANGER_X.x, side * HANGER_X.y, SIDE_ON), dark).position = Vector3(0, pivot.y, pivot.z)
	FrontR1M._part(controls, "HeelGuard%d" % side, FrontR1M.plate(PackedVector2Array(GUARD_RIGHT if right else GUARD_LEFT),
		[PackedVector2Array(GUARD_RIGHT_HOLE if right else GUARD_LEFT_HOLE)], side * HANGER_X.y, side * (HANGER_X.y + 0.04), SIDE_ON), dark).position = Vector3(0, pivot.y, pivot.z)
	for i in 2:
		BikeChassis.add_member(controls, "RearsetBoss%s%d" % ["Upper" if i == 0 else "", side], at(pivot, side * 1.50, HANGER_BOLTS[i]), at(pivot, side * HANGER_X.x, HANGER_BOLTS[i]), 0.10, dark)
		BikeChassis.add_member(controls, "RearsetBolt%d_%d" % [i, side], at(pivot, side * 1.60, HANGER_BOLTS[i]), at(pivot, side * (HANGER_X.y + 0.05), HANGER_BOLTS[i]), 0.075, steel)
		BikeChassis.add_member(controls, "GuardBolt%d_%d" % [i, side], at(pivot, side * HANGER_X.x, GUARD_BOLTS[side][i]), at(pivot, side * (HANGER_X.y + 0.06), GUARD_BOLTS[side][i]), 0.08, steel)
	BikeChassis.add_member(controls, "RearsetHinge%d" % side, at(pivot, side * HANGER_X.x, PEG), at(pivot, side * PEG_X.x, PEG), 0.13, dark, 0.09)
	BikeChassis.add_member(controls, "Footpeg%d" % side, at(pivot, side * PEG_X.x, PEG), at(pivot, side * PEG_X.y, PEG), 0.11, rubber)
	BikeChassis.add_member(controls, "PegEnd%d" % side, at(pivot, side * PEG_X.y, PEG), at(pivot, side * (PEG_X.y + 0.06), PEG), 0.12, steel)


# The pedal turns on the footrest's hinge (hidden in the photos, so an estimate); its short arm carries the pushrod's clevis.
static func add_pedal(controls: Node3D, pivot: Vector3, side: int, steel: Material, rubber: Material) -> Node3D:
	var pedal := Node3D.new()
	pedal.name = "RearBrakePedal"
	pedal.position = at(pivot, side * PEDAL_X, PEG)
	controls.add_child(pedal)
	var toe := at(Vector3.ZERO, 0.0, TOE - PEG)
	BikeChassis.add_member(pedal, "Lever", Vector3.ZERO, toe, 0.055, steel)
	BikeChassis.add_member(pedal, "ToePad", toe, toe + Vector3(side * 0.3, 0, 0), 0.09, rubber)
	var inboard := side * (HANGER_X.y + 0.09 - PEDAL_X)
	BikeChassis.add_member(pedal, "Pivot", Vector3(inboard - side * 0.05, 0, 0), Vector3(side * 0.08, 0, 0), 0.15, steel)
	var clevis := at(Vector3.ZERO, inboard, MASTER[0] - PEG)
	BikeChassis.add_member(pedal, "PushArm", Vector3(inboard, 0, 0), clevis, 0.05, steel)
	BikeChassis.add_member(pedal, "Clevis", clevis + Vector3(side * 0.05, 0, 0), Vector3(side * (MASTER_X - PEDAL_X - 0.05), clevis.y, clevis.z), 0.045, steel)
	return pedal


# The master cylinder on the hanger, its cup on a strap from the frame, and the hose between them.
# Returns the outlet as BikeBrakes.caliper_port does.
static func add_master(brakes: Node3D, pivot: Vector3, side: float, steel: Material, dark: Material, glass: Material) -> Array:
	var x := side * MASTER_X
	var axis := (at(pivot, x, MASTER[2]) - at(pivot, x, MASTER[1])).normalized()
	BikeChassis.add_member(brakes, "RearMasterCylinder", at(pivot, x, MASTER[1]), at(pivot, x, MASTER[2]), 0.11, steel)
	BikeChassis.add_member(brakes, "RearMasterBoot", at(pivot, x, MASTER[1]) - axis * 0.12, at(pivot, x, MASTER[1]), 0.07, Materials.tyre(), 0.10)
	var middle: Vector2 = (MASTER[1] + MASTER[2]) * 0.5
	for i in 2: # the two ears its bolts go through
		var bolt: Vector2 = GUARD_BOLTS[int(side)][i]
		var foot := Geometry2D.get_closest_point_to_segment(bolt, MASTER[1], MASTER[2])
		BikeChassis.add_member(brakes, "RearMasterEar%d" % i, at(pivot, x, foot), at(pivot, side * (HANGER_X.x - 0.04), bolt), 0.07, steel)
		BikeChassis.add_member(brakes, "RearMasterBolt%d" % i, at(pivot, side * (HANGER_X.x - 0.10), bolt), at(pivot, side * HANGER_X.y, bolt), 0.06, steel)
	var rod := MeshInstance3D.new()
	rod.name = "RearPushrod"
	var shape := CylinderMesh.new()
	shape.top_radius = 0.035
	shape.bottom_radius = 0.035
	shape.height = at(pivot, x, MASTER[0]).distance_to(at(pivot, x, MASTER[1])) + 0.10
	rod.mesh = shape
	rod.material_override = steel
	rod.set_meta("piston", at(pivot, x, middle))
	brakes.add_child(rod)

	var cup := side * CUP_X
	BikeChassis.add_member(brakes, "RearReservoir", at(pivot, cup, CUP[0]), at(pivot, cup, CUP[1]), CUP_R * MM, glass)
	BikeChassis.add_member(brakes, "RearReservoirCap", at(pivot, cup, CUP[1]), at(pivot, cup, CUP[2]), CUP_R * MM + 0.01, dark)
	var strap := side * STRAP_X
	BikeChassis.add_member(brakes, "RearReservoirEar", at(pivot, cup, Vector2(CUP[0].x, STRAP[0].y)), at(pivot, strap, STRAP[0]), 0.045, glass)
	for i in 2:
		_strip(brakes, "RearReservoirBracket%d" % i, pivot, [STRAP[i], STRAP[i + 1]], 7.0, strap, strap + side * 0.025, steel)
	_strip(brakes, "RearReservoirTab", pivot, [STRAP[2], Vector2(-40.0, STRAP[2].y)], 9.0, strap - side * 0.05, strap, dark)
	BikeChassis.add_member(brakes, "RearReservoirBoss", at(pivot, side * 2.20, Vector2(-44.0, STRAP[2].y)), at(pivot, strap, Vector2(-44.0, STRAP[2].y)), 0.09, dark)
	for i in [0, 2]:
		BikeChassis.add_member(brakes, "RearReservoirBolt%d" % i, at(pivot, strap - side * 0.06, STRAP[i]), at(pivot, strap + side * 0.06, STRAP[i]), 0.055, steel)

	var elbow := at(pivot, x, FEED_PORT)
	var inlet := Geometry2D.get_closest_point_to_segment(FEED_PORT, MASTER[1], MASTER[2])
	BikeChassis.add_member(brakes, "RearFeedPort", at(pivot, x, inlet), elbow, 0.055, steel)
	var spigot := at(pivot, cup, FEED_HOSE[0])
	BikeChassis.add_member(brakes, "RearReservoirSpigot", at(pivot, cup, Vector2(CUP[0].x, FEED_HOSE[0].y)), spigot + Vector3(0, 0, -0.10), 0.05, glass)
	var hose := PackedVector3Array()
	for i in FEED_HOSE.size():
		hose.append(at(pivot, lerpf(cup, x, minf(1.0, 1.5 * i / FEED_HOSE.size())), FEED_HOSE[i]))
	hose.append(elbow)
	CableMesh.add(brakes, "RearReservoirHose", hose, FEED_R, Materials.tyre())
	var outlet := at(pivot, x, MASTER[2]) + axis * BikeBrakes.BANJO_HEIGHT * 0.5
	return [outlet, axis]


# The pedal's clevis pushes the rod up into the master cylinder.
static func move_pushrod(host: Node3D, pedal: Node3D) -> void:
	var rod := host.get_node_or_null("BrakeHardware/RearPushrod") as MeshInstance3D
	if rod == null:
		return
	var from: Vector3 = pedal.transform * at(Vector3.ZERO, signf(pedal.position.x) * (MASTER_X - PEDAL_X), MASTER[0] - PEG)
	var along := from.direction_to(rod.get_meta("piston"))
	rod.position = from + along * (rod.mesh as CylinderMesh).height * 0.5
	rod.quaternion = Quaternion(Vector3.UP, along)


# The front brake's two lines run forward one above the other, `up` or down from the middle of the pair.
static func spar_route(pivot: Vector3, up: float, back := false) -> Array:
	var route := SPAR_LINES.map(func(p: Vector3) -> Vector3: return pivot + p + Vector3(0, up, 0))
	if back:
		route.reverse()
	return route


static func _strip(parent: Node3D, part_name: String, pivot: Vector3, ends: Array, half: float, near: float, far: float, material: Material) -> void:
	var along: Vector2 = (ends[1] - ends[0]).normalized() * half
	var out := along.orthogonal()
	FrontR1M._part(parent, part_name, FrontR1M.plate(PackedVector2Array([ends[0] - along + out, ends[1] + along + out, ends[1] + along - out, ends[0] - along - out]), [], near, far, SIDE_ON), material).position = Vector3(0, pivot.y, pivot.z)
