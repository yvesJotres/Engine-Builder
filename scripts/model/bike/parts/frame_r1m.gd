class_name FrameR1M
extends RefCounted

# What bolts to the 2015 YZF-R1 / R1M frame: the engine at the front, at the top and at the bottom of the rear leg, the seat's
# subframe and the tank. Bolt places are read off side photos and given as (ahead, up) from the swingarm pivot, in mm.
# Sources, scale and gaps: docs/frame_references.md. Everything across the bike and every lug's shape is an estimate.

const MM := FrontR1M.MM
const FRONT := Vector2(420.8, 102.2) # right photo; the left one puts its own bolt 31 mm further back
const REAR := [Vector2(0.0, 117.0), Vector2(39.6, -102.0)] # both photos, within 1.5 mm
const SEAT := [Vector2(16.9, 258.7), Vector2(-47.7, 202.8)] # right photo: the rail's bolt and the lower stay's
const TANK := Vector2(153.8, 322.8) # right photo: the rubber bush on top of the spar

const BOSS := 19.0 # radius of the frame's front lug round its bolt
const LOWER_BOSS := 17.5
const CAP := 16.5 # the plug over the upper rear bolt
const HEAD := 10.0 # bolt head flange
const BUSH := 13.0
const BOLT := 0.06 # shank, an estimate
const SPACER := 0.105
const REAR_LUG := Vector2(0.80, 0.98) # half widths between which the crankcase's lugs stand: inside the chain


static func at(pivot: Vector3, x: float, point: Vector2) -> Vector3:
	return pivot + Vector3(x, point.y * MM, point.x * MM)


# `cylinders`: the outer castings, [transform, size]. `crankcase`: its triangles in bike space.
static func add_engine_mounts(chassis: Node3D, pivot: Vector3, tilt: float, cylinders: Array, crankcase: PackedVector3Array, steel: Material, paint: Material, dark: Material) -> void:
	var cast := Materials.alu()
	for side: int in [-1, 1]:
		var front := at(pivot, 0.0, FRONT)
		var arm := _through(chassis.get_node("FrameArm0_%d" % side), front, side)
		_boss(chassis, "FrameFrontBoss%d" % side, front, side * (arm.x - 0.03), side * (arm.y + 0.02), BOSS * MM, paint)
		var own: Array = []
		var outer := 0.0
		for casting: Array in cylinders:
			var wall_x: float = side * (casting[0] as Transform3D).origin.x + casting[1].x * 0.5
			if wall_x > outer:
				outer = wall_x
				own = casting
		if own.is_empty(): # an engine whose cylinders are not drawn as castings
			continue
		var lug := Vector2(outer - 0.09, outer - 0.03) # outside the outer header and its stud; 6 mm wide, an ESTIMATE
		_bolt(chassis, "FrameMountBolt%d" % side, front, side * lug.x, side * (arm.y + 0.02), steel)
		BikeChassis.add_member(chassis, "FrameMountSpacer%d" % side, _off(front, side * lug.y), _off(front, side * (arm.x - 0.03)), SPACER, steel)
		var place: Transform3D = own[0]
		var half: Vector3 = own[1] * 0.5
		# the lug runs down the cylinder's front wall from just under the head
		_lug(chassis, "EngineFrontLug%d" % side, front, BOSS * MM, [place * Vector3(0, half.y - 0.08, half.z - 0.06), place * Vector3(0, half.y - 0.62, half.z - 0.06)], side, lug, cast)
	var wall := _rear_wall(crankcase)
	if wall.is_empty():
		return
	var top: Vector3 = wall[0]
	var bottom: Vector3 = wall[1]
	var roots := [[top + Vector3(0, -0.45, 0.05), top + Vector3(0, 0.10, 0.50)], [bottom + Vector3(0, 0.35, 0.05), bottom + Vector3(0, 0.05, 0.28)]] # the lower one stops short of the gear change spindle
	for i in 2:
		var bolt := at(Vector3.ZERO, 0.0, REAR[i])
		if i == 1:
			bolt = Basis(Vector3.RIGHT, -tilt) * bolt
		bolt += pivot
		var word: String = ["Upper", "Lower"][i]
		for side: int in [-1, 1]:
			_lug(chassis, "Engine%sLug%d" % [word, side], bolt, 0.15, roots[i], side, REAR_LUG, cast)
			var leg := _through(chassis.get_node("FrameSpar%d" % side), bolt, side) if i == 0 else _through(chassis.get_node("PivotPlate%d" % side), bolt, side)
			_boss(chassis, "Frame%sBoss%d" % [word, side], bolt, side * (leg.x - 0.03), side * (leg.y + 0.015), LOWER_BOSS * MM, paint)
			BikeChassis.add_member(chassis, "Frame%sSpacer%d" % [word, side], _off(bolt, side * REAR_LUG.y), _off(bolt, side * (leg.x - 0.03)), SPACER, steel)
			_bolt(chassis, "Frame%sBolt%d" % [word, side], bolt, side * REAR_LUG.x, side * (leg.y + 0.015), steel)
			if i == 0:
				_boss(chassis, "FrameUpperCap%d" % side, bolt, side * (leg.y + 0.01), side * (leg.y + 0.07), CAP * MM, dark)


# A tab from the spar's edge to a bolt that stands clear of it, with the bolt and what it carries.
static func add_tab(chassis: Node3D, part: String, spar: String, pivot: Vector3, point: Vector2, side: int, steel: Material, paint: Material, bush: Material = null) -> Vector3:
	var bolt := at(pivot, 0.0, point)
	var root := _nearest(chassis.get_node("%s%d" % [spar, side]), bolt, side)
	var towards := (bolt - root).slide(Vector3.RIGHT).normalized()
	var across := towards.cross(Vector3.RIGHT) * 0.22
	var deep := Vector3(0, root.y, root.z) - towards * 0.12
	_lug(chassis, part + "Tab%d" % side, bolt, 0.14, [deep + across, deep - across], side, Vector2(absf(root.x) - 0.06, absf(root.x) + 0.06), paint)
	if bush != null:
		_boss(chassis, part + "Bush%d" % side, bolt, side * (absf(root.x) - 0.12), side * (absf(root.x) + 0.12), BUSH * MM, bush)
	_bolt(chassis, part + "Bolt%d" % side, bolt, side * (absf(root.x) - 0.14), side * (absf(root.x) + 0.13), steel)
	return Vector3(root.x, bolt.y, bolt.z)


static func _off(point: Vector3, x: float) -> Vector3:
	return Vector3(x, point.y, point.z)


static func _boss(chassis: Node3D, part: String, centre: Vector3, from: float, to: float, radius: float, material: Material) -> void:
	BikeChassis.add_member(chassis, part, _off(centre, from), _off(centre, to), radius, material)
	BikeChassis.Frames._flat_ends(chassis.get_node(part))


# The shank from `from` to the seat at `to`, and the head outside it.
static func _bolt(chassis: Node3D, part: String, centre: Vector3, from: float, to: float, steel: Material) -> void:
	BikeChassis.add_member(chassis, part, _off(centre, from), _off(centre, to), BOLT, steel)
	_boss(chassis, part + "Head", centre, to - signf(to) * 0.01, to + signf(to) * 0.06, HEAD * MM, steel)


# A cast lug: the outline round a bolt's eye and the points where it grows out of the casting.
static func _lug(chassis: Node3D, part: String, bolt: Vector3, radius: float, roots: Array, side: int, width: Vector2, material: Material) -> void:
	var points := FrontR1M._circle(Vector2(bolt.y, bolt.z), radius, 20)
	for root: Vector3 in roots:
		points.append(Vector2(root.y, root.z))
	var outline := Geometry2D.convex_hull(points)
	outline.remove_at(outline.size() - 1) # it repeats the first point
	FrontR1M._part(chassis, part, FrontR1M.plate(outline, [FrontR1M._circle(Vector2(bolt.y, bolt.z), BOLT, 12)], side * width.x, side * width.y), material)


# Where a line across the bike at `point` enters and leaves a part, as half widths.
static func _through(part: MeshInstance3D, point: Vector3, side: int) -> Vector2:
	var span := Vector2(INF, -INF)
	var faces := part.transform * part.mesh.get_faces()
	for i in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(_off(point, 0.0), Vector3(side, 0, 0), faces[i], faces[i + 1], faces[i + 2])
		if hit != null:
			var x := absf((hit as Vector3).x)
			span = Vector2(minf(span.x, x), maxf(span.y, x))
	if span.x > span.y: # past its edge: level with the nearest point of it
		var x := absf(_nearest(part, point, side).x)
		return Vector2(x - 0.12, x + 0.12)
	return span


# The part's point nearest to a line across the bike, in the middle of its thickness there.
static func _nearest(part: MeshInstance3D, point: Vector3, side: int) -> Vector3:
	var faces := part.transform * part.mesh.get_faces()
	var best := INF
	for p in faces:
		best = minf(best, Vector2(p.y - point.y, p.z - point.z).length())
	var low := Vector3(INF, 0, 0)
	var high := Vector3(-INF, 0, 0)
	for p in faces:
		if Vector2(p.y - point.y, p.z - point.z).length() < best + 0.10:
			if absf(p.x) < low.x:
				low = Vector3(absf(p.x), p.y, p.z)
			if absf(p.x) > high.x:
				high = Vector3(absf(p.x), p.y, p.z)
	var middle := (low + high) * 0.5
	return Vector3(middle.x * side, middle.y, middle.z)


# The top and bottom corners of the crankcase's rear wall, where the lugs stand.
static func _rear_wall(crankcase: PackedVector3Array) -> Array:
	var x := (REAR_LUG.x + REAR_LUG.y) * 0.5
	var cut := PackedVector3Array()
	for i in crankcase.size():
		var a := crankcase[i]
		var b := crankcase[i - 2 if i % 3 == 2 else i + 1]
		if (a.x - x) * (b.x - x) < 0.0:
			cut.append(a.lerp(b, (x - a.x) / (b.x - a.x)))
	if cut.is_empty():
		return []
	var back := INF
	for p in cut:
		back = minf(back, p.z)
	var top := Vector3(0, -INF, back)
	var bottom := Vector3(0, INF, back)
	for p in cut:
		if p.z < back + 0.06:
			top.y = maxf(top.y, p.y)
			bottom.y = minf(bottom.y, p.y)
	return [top, bottom]
