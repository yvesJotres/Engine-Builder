extends RefCounted

# Shared engine/transmission housing. Work in the upright gearbox YZ plane.
# Rotate only the crank profile and transform the finished faces back to
# engine space, since the transmission does not lean with the cylinders.
const EDGE := 0.01 # ESTIMATE: 1 mm off the timing case edge, inside its wall
const SIDES := 32
const RUNNING_GAP := 0.025 # illustrative 2.5 mm outside the moving envelope

var _surface := SurfaceTool.new()
var _to_local: Basis
var _wall: float
var _radius: float
var _ribs := PackedVector2Array()
var sump_floor := Vector3.ZERO # (height, rear, front) of the flat floor, upright frame, from the crank


func build(spec: EngineSpec, length: float, radius: float, wall: float, journal: float, stations: int, pitch: float) -> ArrayMesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Keep the end plates thick around the bearings, with a thinner skirt
	# around the inner gearbox, matching the transmission wall stock.
	_wall = wall
	_radius = radius
	var lean := deg_to_rad(spec.slant_deg)
	_to_local = Basis(Vector3.RIGHT, -lean)
	var main := GearboxModel.yz(GearboxModel.mainshaft_position(Vector3.ZERO, spec))
	var output := GearboxModel.yz(GearboxModel.countershaft_position(Vector3.ZERO, spec))
	var drive := Drivetrain.drive_plane(spec)
	var half := length * 0.5
	# Keep the end plates flush. Run tapered webs around the nose of
	# the housing in line with the crank's main bearing stations.
	_ribs = PackedVector2Array([Vector2(-half, 0)])
	var spacing := minf(pitch, length / (stations + 0.35))
	var foot := minf(0.054, spacing * 0.12)
	for i in (stations + 1 if spec.casting_profile == "ribbed_primary" else 0):
		var x := spacing * (i - stations * 0.5)
		_ribs.append_array(PackedVector2Array([Vector2(x - foot, 0), Vector2(x - foot * 0.44, 0.027),
			Vector2(x + foot * 0.44, 0.027), Vector2(x + foot, 0)]))
	_ribs.append(Vector2(half, 0))
	var moving_half: float = 0.12 if spec.final_drive_style == "belt" else Drivetrain.chain_dims(spec.final_drive_chain_size).outer_face + 0.012
	var recess := minf(half, absf(drive) - moving_half - RUNNING_GAP)
	var split := output.y + Drivetrain.drive_sweep(spec) + RUNNING_GAP
	# Put the step ahead of the mainshaft even on small front sprockets.
	split = maxf(split, main.y + GearboxModel.BEARING_RADIUS + wall + RUNNING_GAP)
	var points := PackedVector2Array()
	for i in 64:
		points.append(EngineModel._case_profile(Vector2.from_angle(TAU * i / 64), radius).rotated(lean))
	# Enclose the whole inner case, including the bottom selector and the
	# square corners of its bearing plates, with metal outside the clearance.
	var rear := GearboxModel.lower_rear_corner(Vector3.ZERO, spec)
	var top := maxf(GearboxModel.main_tip_radius(spec), GearboxModel.counter_tip_radius(spec))
	top += main.x + GearboxModel.CASE_GAP + GearboxModel.CASE_WALL
	var skirt := minf(wall, GearboxModel.CASE_WALL)
	var stock := skirt + 0.006
	if EngineModel.has_visible_balancer(spec):
		var offset := EngineModel.balance_offset(spec)
		var axis := Vector2(offset.y, offset.z).rotated(lean)
		var gear_tip := axis.length() * (0.5 * EngineModel.BALANCE_TEETH + 1.0) / (EngineModel.BALANCE_TEETH + 2.0 * EngineModel.IDLER_TEETH)
		var envelope := maxf(gear_tip, EngineSpec.BALANCER_RADIUS * Units.M_TO_SCENE + EngineModel.BALANCER_WEIGHT_RADIUS)
		for i in SIDES:
			var radial := Vector2.from_angle(TAU * i / SIDES)
			points.append(axis + radial * (envelope + stock + RUNNING_GAP) / cos(PI / SIDES))
			points.append(radial * (gear_tip + stock + RUNNING_GAP) / cos(PI / SIDES))
	var case_front := main.y + GearboxModel.main_tip_radius(spec) + GearboxModel.CASE_GAP + GearboxModel.CASE_WALL
	var corners := PackedVector2Array([Vector2(rear.x, rear.y), Vector2(rear.x, case_front), Vector2(top, rear.y), Vector2(top, case_front)])
	if GearboxModel.stacked(spec):
		var case := GearboxModel.stacked_case(spec)
		var metal := GearboxModel.CASE_WALL
		corners = PackedVector2Array([Vector2(rear.x, rear.y), Vector2(rear.x, case_front), Vector2(case[3] + metal, case_front),
			Vector2(case[0] + metal, case[2]), Vector2(case[0] + metal, rear.y)])
	for corner in corners:
		for i in 12:
			points.append(corner + Vector2.from_angle(TAU * i / 12) * stock * 1.05)
	var outer := Geometry2D.convex_hull(points)
	outer.resize(outer.size() - 1)
	var inner := PackedVector2Array()
	for i in outer.size():
		var a := outer[i - 1].direction_to(outer[i]).orthogonal()
		var b := outer[i].direction_to(outer[(i + 1) % outer.size()]).orthogonal()
		inner.append(outer[i] - (a + b) * skirt / (1.0 + a.dot(b)))
	var crank := Vector3(0, 0, journal)
	var bore := GearboxModel.SHAFT_RADIUS + 0.015
	var pivot := GearboxModel.Linkage.spindle_yz(main, output, Drivetrain.drive_sweep(spec))
	var spindle := Vector3(pivot.x, pivot.y, GearboxModel.Linkage.SPINDLE_RADIUS + 0.012)
	for side in [-1.0, 1.0]:
		var driven: bool = signf(drive) == side
		var shaft := output if driven else main
		var passage := Vector3(shaft.x, shaft.y, bore)
		var holes := [passage]
		if side > 0.0:
			holes.append(spindle)
		for inside in [false, true]:
			var loop: PackedVector2Array = inner if inside else outer
			var offset := wall if inside else 0.0
			var x: float = side * (half - offset)
			var normal: float = -side if inside else side
			if driven and recess < half:
				var back_x: float = side * (recess - offset)
				_plate(_clip(loop, split + offset, true), x, normal, [crank])
				_plate(_clip(loop, split + offset, false), back_x, normal, holes)
			else:
				_plate(loop, x, normal, [crank] + holes)
		_sleeve(crank, side * half, side)
		for hole in holes:
			_sleeve(hole, side * (recess if driven else half), side)
	for inside in [false, true]:
		var loop: PackedVector2Array = inner if inside else outer
		var offset := wall if inside else 0.0
		var low := -half + offset
		var high := half - offset
		if recess < half:
			var front := _clip(loop, split + offset, true)
			var back := _clip(loop, split + offset, false)
			var shoulder := signf(drive) * (recess - offset)
			_band(front, low, high, inside, split + offset)
			_band(back, low if drive > 0 else shoulder, shoulder if drive > 0 else high, inside, split + offset)
			var edge := PackedVector2Array()
			for p in front:
				if is_equal_approx(p.y, split + offset):
					edge.append(p)
			_strip(edge[0], edge[1], shoulder, signf(drive) * (half - offset), Vector3.BACK if inside else Vector3.FORWARD)
		else:
			_band(loop, low, high, inside, INF)
	if spec.layout == "inline" and spec.cylinders > 1:
		_split_line(outer, split, recess, signf(drive), half, stations)
		_sump_fins(outer, split, recess, signf(drive), half)
	_surface.index()
	return preload("res://scripts/model/parts/mesh_finish.gd").commit(_surface, 40.0, true)


# The flange where the upper and lower case halves meet at the crank, its through bolts in line with
# the main bearings. Horizontal as on a ZX-25R engine photo; sizes are estimates.
func _split_line(outer: PackedVector2Array, split: float, recess: float, drive: float, half: float, stations: int) -> void:
	var crossings: Array[float] = []
	for i in outer.size():
		var a := outer[i - 1]
		var b := outer[i]
		if (a.x < 0.0) != (b.x < 0.0):
			crossings.append(lerpf(a.y, b.y, -a.x / (b.x - a.x)))
	for z in crossings:
		var out := signf(z)
		var low := -half
		var high := half
		if z < split and recess < half:
			low = -half if drive > 0 else -recess
			high = recess if drive > 0 else half
		_box(Vector3((low + high) * 0.5, 0, z + out * 0.008), Vector3(high - low, 0.03, 0.028))
		for i in stations + 1:
			var x := lerpf(low + 0.05, high - 0.05, float(i) / stations)
			_box(Vector3(x, -0.02, z + out * 0.012), Vector3(0.055, 0.09, 0.036))
			_box(Vector3(x, 0.035, z + out * 0.014), Vector3(0.03, 0.022, 0.026))


# Cooling fins under the sump floor.
func _sump_fins(outer: PackedVector2Array, split: float, recess: float, drive: float, half: float) -> void:
	var floor_y := INF
	for p in outer:
		floor_y = minf(floor_y, p.x)
	var front := -INF
	var back := INF
	for p in outer:
		if p.x < floor_y + 0.01:
			front = maxf(front, p.y)
			back = minf(back, p.y)
	sump_floor = Vector3(floor_y, back, front)
	if front - back < 0.1:
		return
	var reach := minf(half, recess) if back < split else half
	for i in 7:
		var x := lerpf(-reach, reach, (i + 0.5) / 7.0)
		_box(Vector3(x, floor_y - 0.014, (front + back) * 0.5), Vector3(0.018, 0.03, front - back))


func _box(at: Vector3, size: Vector3) -> void:
	for axis in 3:
		for side in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = side
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = size[(axis + 1) % 3] * 0.5
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = size[(axis + 2) % 3] * 0.5
			var c := at + normal * size[axis] * 0.5
			_triangle(c - u - v, c + u - v, c + u + v, normal)
			_triangle(c - u - v, c + u + v, c - u + v, normal)


# Side tunnel on the same shaft axis as the main casting. The inboard
# plate has three bores. Only the crank continues through the outer face.
func timing_shell(path: PackedVector2Array, obstacles: Array, shafts: Array, x: float,
		half: float, link_radius: float, walls := PackedVector2Array(), floor_y := -INF) -> ArrayMesh:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_to_local = Basis.IDENTITY
	_wall = GearboxModel.CASE_WALL
	var points := walls.duplicate()
	for p in path:
		for j in 12:
			points.append(p + Vector2.from_angle(TAU * j / 12) * link_radius / cos(PI / 12))
	for part: MeshInstance3D in obstacles:
		var bounds := part.get_aabb()
		for i in 8:
			var corner := part.transform * bounds.get_endpoint(i)
			points.append(Vector2(corner.y, corner.z))
	var hull := Geometry2D.convex_hull(points)
	if is_finite(floor_y): # sliced off square at the foot
		hull = Geometry2D.intersect_polygons(hull, PackedVector2Array([Vector2(floor_y, -99), Vector2(floor_y + 99, -99), Vector2(floor_y + 99, 99), Vector2(floor_y, 99)]))[0]
		hull.append(hull[0])
	hull.resize(hull.size() - 1)
	var inside := Geometry2D.offset_polygon(hull, GearboxModel.CASE_GAP, Geometry2D.JOIN_ROUND)[0]
	var outer := PackedVector2Array()
	var rim := PackedVector2Array()
	var flat := PackedVector2Array() # the face inside its broken edge
	for i in inside.size():
		var a := inside[i - 1].direction_to(inside[i]).orthogonal()
		var b := inside[i].direction_to(inside[(i + 1) % inside.size()]).orthogonal()
		var stock := (a + b) * _wall / (1.0 + a.dot(b))
		outer.append(inside[i] + stock)
		rim.append(inside[i] + stock * 2.0)
		flat.append(inside[i] + stock * (1.0 - EDGE / _wall))
	for side in [-1.0, 1.0]:
		var holes := shafts if side < 0 else [] if is_finite(floor_y) else [shafts[0]]
		var face: float = x + side * half
		_plate(flat, face, side, holes)
		_plate(inside, face - side * _wall, -side, holes)
		for hole in holes:
			_sleeve(hole, face, side)
	for i in outer.size():
		var a := outer[i - 1]
		var b := outer[i]
		var n := a.direction_to(b).orthogonal()
		var normal := Vector3(0, n.x, n.y)
		_strip(inside[i - 1], inside[i], x - half + _wall, x + half - _wall, -normal)
		var lip := x + half - _wall
		_strip(a, b, x - half + EDGE, lip - _wall, normal)
		_strip(rim[i - 1], rim[i], lip - _wall, lip, normal)
		for edge in [lip - _wall, lip]:
			var end := Vector3.RIGHT if edge == lip else Vector3.LEFT
			_triangle(_at(edge, a), _at(edge, b), _at(edge, rim[i]), end)
			_triangle(_at(edge, a), _at(edge, rim[i]), _at(edge, rim[i - 1]), end)
		_strip(a, b, lip, x + half - EDGE, normal)
		for side: float in [-1.0, 1.0]:
			var face := x + side * half
			var cut := normal + Vector3.RIGHT * side
			_triangle(_at(face - side * EDGE, a), _at(face - side * EDGE, b), _at(face, flat[i]), cut)
			_triangle(_at(face - side * EDGE, a), _at(face, flat[i]), _at(face, flat[i - 1]), cut)
	_surface.index()
	return preload("res://scripts/model/parts/mesh_finish.gd").commit(_surface, 40.0, true)


static func _clip(loop: PackedVector2Array, z: float, forward: bool) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in loop.size():
		var a := loop[i - 1]
		var b := loop[i]
		if (a.y < z and b.y > z) or (a.y > z and b.y < z):
			result.append(Vector2(lerpf(a.x, b.x, (z - a.y) / (b.y - a.y)), z))
		if (b.y >= z if forward else b.y <= z):
			result.append(b)
	return result


func _band(loop: PackedVector2Array, low: float, high: float, inside: bool, split: float) -> void:
	for i in loop.size():
		var a := loop[i - 1]
		var b := loop[i]
		if is_finite(split) and is_equal_approx(a.y, split) and is_equal_approx(b.y, split):
			continue
		var n := a.direction_to(b).orthogonal()
		var normal := Vector3(0, n.x, n.y)
		if (_to_local * normal).y > 0.9999 and absf(a.x) <= _radius * 1.5:
			continue # open cylinder deck
		if _ribs.size() > 2 and not inside and maxf(a.y, b.y) > _radius * 0.52 and not is_equal_approx(a.y, split) and not is_equal_approx(b.y, split):
			_ribbed_band(a, b, normal)
		else:
			_strip(a, b, low, high, -normal if inside else normal)


func _ribbed_band(a: Vector2, b: Vector2, normal: Vector3) -> void:
	var da := Vector3.BACK * smoothstep(_radius * 0.52, _radius, a.y)
	var db := Vector3.BACK * smoothstep(_radius * 0.52, _radius, b.y)
	var u := _at(_ribs[0].x, a)
	var v := _at(_ribs[0].x, b)
	for i in range(1, _ribs.size()):
		var p := _ribs[i]
		var w := _at(p.x, b) + db * p.y
		var t := _at(p.x, a) + da * p.y
		var n := (v - u).cross(w - u).normalized()
		_triangle(u, v, w, n if n.dot(normal) > 0 else -n)
		n = (w - u).cross(t - u).normalized()
		_triangle(u, w, t, n if n.dot(normal) > 0 else -n)
		u = t
		v = w


static func _ring(hole: Vector3) -> PackedVector2Array:
	var ring := PackedVector2Array()
	for i in SIDES:
		ring.append(Vector2(hole.x, hole.y) + Vector2.from_angle(TAU * i / SIDES) * hole.z / cos(PI / SIDES))
	return ring


func _sleeve(hole: Vector3, x: float, side: float) -> void:
	var ring := _ring(hole)
	for i in SIDES:
		var n := ring[i - 1].direction_to(ring[i]).orthogonal()
		_strip(ring[i - 1], ring[i], x, x - side * _wall, Vector3(0, -n.x, -n.y))


# Convex plates with disjoint circular holes. Each ring bounds an empty
# circumcircle, so discard only triangles belonging to a single bore.
func _plate(loop: PackedVector2Array, x: float, normal: float, holes: Array) -> void:
	var points := loop.duplicate()
	var groups := PackedInt32Array()
	groups.resize(loop.size())
	for i in holes.size():
		points.append_array(_ring(holes[i]))
		for j in SIDES:
			groups.append(i + 1)
	var indices := Geometry2D.triangulate_delaunay(points)
	for i in range(0, indices.size(), 3):
		var group := groups[indices[i]]
		if group != 0 and group == groups[indices[i + 1]] and group == groups[indices[i + 2]]:
			continue
		_triangle(_at(x, points[indices[i]]), _at(x, points[indices[i + 1]]),
			_at(x, points[indices[i + 2]]), Vector3.RIGHT * normal)


static func _at(x: float, p: Vector2) -> Vector3:
	return Vector3(x, p.x, p.y)


func _strip(a: Vector2, b: Vector2, x: float, y: float, n: Vector3) -> void:
	_triangle(_at(x, a), _at(x, b), _at(y, b), n)
	_triangle(_at(x, a), _at(y, b), _at(y, a), n)


func _triangle(a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	_surface.set_normal(_to_local * normal)
	var flip := (b - a).cross(c - a).dot(normal) > 0
	for p in [a, c if flip else b, b if flip else c]:
		_surface.add_vertex(_to_local * p)
