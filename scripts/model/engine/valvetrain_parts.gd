extends RefCounted

# Meshes for the valve gear. Shapes and proportions follow the photographs listed in docs/valvetrain_references.md;
# absolute sizes come from the caller. Nothing here decides timing, lift or contact.

const Revolved = preload("res://scripts/model/parts/revolved_mesh.gd")


# One forged poppet valve about Y: flat face at y = 0, margin, 45 degree seat, tulip, stem, collet groove, tip.
static func valve(d: float, stem_r: float, length: float) -> ArrayMesh:
	var r := d * 0.5
	var section := PackedVector2Array([Vector2(0, 0), Vector2(r - 0.004, 0), Vector2(r, 0.004), Vector2(r, 0.012), Vector2(r - 0.016, 0.028)])
	var back := r - 0.024
	var rise := d * 0.5
	for i in 9:
		var t := i / 8.0
		section.append(Vector2(stem_r + (back - stem_r) * pow(1.0 - t, 2.6), 0.031 + rise * t))
	section.append_array([Vector2(stem_r, length - 0.030), Vector2(stem_r * 0.82, length - 0.027), Vector2(stem_r * 0.82, length - 0.019),
		Vector2(stem_r, length - 0.016), Vector2(stem_r, length - 0.004), Vector2(stem_r - 0.004, length), Vector2(0, length)])
	return Revolved.build(section, 0.0, TAU, 28)


# The insert the valve closes on: its 45 degree inner face lies on the valve's own seat.
static func seat_insert(d: float) -> ArrayMesh:
	var r := d * 0.5
	return Revolved.build(PackedVector2Array([Vector2(r + 0.001, 0.0125), Vector2(r + 0.020, 0.0125), Vector2(r + 0.020, 0.055),
		Vector2(r - 0.015, 0.055), Vector2(r - 0.015, 0.0285), Vector2(r + 0.001, 0.0125)]), 0.0, TAU, 28)


# Inverted cup below the bucket's crown, open at the bottom.
static func bucket_skirt(outer: float, wall: float, length: float) -> ArrayMesh:
	return Revolved.ring(outer, outer - wall, length, 0.0, TAU, 28)


# A coil about X spanning x = -0.05..0.05, to be scaled along X by (length / 0.1). The wire is round at `length`.
# The first and last turns are closed, as on a ground spring.
# shortcut: scaling flattens the wire a little at full lift; rebuild it with a blend shape if that ever shows.
static func coil(mean_r: float, wire_r: float, turns: int, length: float, hand := 1.0) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var per_turn := 18
	var sides := 8
	var travel := length - 2.0 * wire_r
	var closed := 2.0 * wire_r
	var points: Array[Vector3] = []
	for i in turns * per_turn + 1:
		var turn := float(i) / per_turn
		var along := turn * closed
		if turn > turns - 1.0:
			along = travel - (turns - turn) * closed
		elif turn > 1.0:
			along = closed + (turn - 1.0) / (turns - 2.0) * (travel - 2.0 * closed)
		var ray := Vector2.from_angle(hand * TAU * turn)
		for j in sides:
			var around := TAU * j / sides
			var radius := mean_r + wire_r * cos(around)
			points.append(Vector3((along + wire_r * (1.0 + sin(around)) - length * 0.5) * 0.1 / length, radius * ray.x, radius * ray.y))
	for i in turns * per_turn:
		for j in sides:
			var k := (j + 1) % sides
			var quad := [points[i * sides + j], points[(i + 1) * sides + j], points[(i + 1) * sides + k], points[i * sides + k]]
			var ray := Vector2.from_angle(hand * TAU * (i + 0.5) / per_turn)
			var around := TAU * (j + 0.5) / sides
			var out := Vector3(sin(around), ray.x * cos(around), ray.y * cos(around))
			_triangle(surface, quad[0], quad[1], quad[2], out)
			_triangle(surface, quad[0], quad[2], quad[3], out)
	surface.generate_normals()
	var mesh := surface.commit()
	mesh.set_meta("wire", wire_r)
	mesh.set_meta("turns", turns)
	return mesh


# How many turns fit: a real spring keeps a gap between its coils at full lift.
static func coil_turns(length: float, lift: float, wire_r: float) -> int:
	return clampi(int((length - lift) * 0.92 / (2.0 * wire_r)), 4, 9)


# A flat forging: `profile` holds (z, y) points, extruded by `width` about x = 0.
static func forging(profile: PackedVector2Array, width: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	var half := width * 0.5
	var indices := Geometry2D.triangulate_polygon(profile)
	for i in range(0, indices.size(), 3):
		for x in [-half, half]:
			var p: Array[Vector3] = []
			for j in 3:
				var q := profile[indices[i + j]]
				p.append(Vector3(x, q.y, q.x))
			_triangle(surface, p[0], p[1], p[2], Vector3(x, 0, 0))
	var outward := -1.0 if Geometry2D.is_polygon_clockwise(profile) else 1.0
	for i in profile.size():
		var a := profile[i]
		var b := profile[(i + 1) % profile.size()]
		var n := (b - a).orthogonal() * outward
		var out := Vector3(0, n.y, n.x)
		_triangle(surface, Vector3(-half, a.y, a.x), Vector3(-half, b.y, b.x), Vector3(half, b.y, b.x), out)
		_triangle(surface, Vector3(-half, a.y, a.x), Vector3(half, b.y, b.x), Vector3(half, a.y, a.x), out)
	surface.generate_normals()
	return surface.commit()


# The outline of a lever: a round eye at the origin merged with the beam polygon.
static func eye_and_beam(eye_r: float, beam: PackedVector2Array) -> PackedVector2Array:
	var eye := PackedVector2Array()
	for i in 28:
		eye.append(Vector2.from_angle(TAU * i / 28.0) * eye_r)
	if Geometry2D.is_polygon_clockwise(beam) != Geometry2D.is_polygon_clockwise(eye):
		beam.reverse() # opposite windings would cut a hole instead of merging
	var merged := Geometry2D.merge_polygons(eye, beam).filter(func(p: PackedVector2Array) -> bool: return not Geometry2D.is_polygon_clockwise(p))
	assert(merged.size() == 1, "a lever's beam must cross its eye")
	return merged[0]


# Finger follower. q runs from the pivot toward the valve (z = -side * q); y = 0 is the pad plane the lobe slides on.
# The underside bears on the stem tip, arches over the spring retainer and runs into the shaft eye.
static func finger(length: float, side: float, reach: float, eye_r: float, retainer_r: float, pad: float, width: float, droop: float) -> ArrayMesh:
	var edge := maxf(length - retainer_r - 0.012, eye_r * 1.2)
	var beam := PackedVector2Array()
	for p in [Vector2(0, -0.003), Vector2(reach, -0.003), Vector2(reach, -pad * 0.7), Vector2(length + 0.022, -pad), Vector2(length - 0.034, -pad),
			Vector2(length - 0.060, -pad - droop * 0.6), Vector2(edge, -pad - droop), Vector2(edge - 0.02, -pad - 0.034), Vector2(edge * 0.55, -pad - 0.044), Vector2(0, -eye_r * 0.9)]:
		beam.append(Vector2(-side * p.x, p.y))
	return forging(eye_and_beam(eye_r, beam), width)


# Pushrod rocker. +z is the pushrod arm (length a), -z the valve arm (length b); the ends sit `drop_a` and `drop_b` below the shaft.
static func rocker(a: float, b: float, drop_a: float, drop_b: float, eye_r: float, width: float) -> ArrayMesh:
	var beam := PackedVector2Array([Vector2(a + 0.035, -drop_a + 0.045), Vector2(a + 0.035, -drop_a), Vector2(a - 0.035, -drop_a),
		Vector2(eye_r * 0.6, -eye_r * 0.8), Vector2(-eye_r * 0.6, -eye_r * 0.8), Vector2(-b + 0.07, -drop_b * 0.6)])
	for angle in range(-45, -166, -10):
		beam.append(Vector2(-b, 0.0) + Vector2.from_angle(deg_to_rad(angle)) * drop_b) # the pad that rolls on the stem tip
	beam.append_array([Vector2(-b - drop_b * 0.8, 0.012), Vector2(-b + 0.01, 0.028), Vector2(0, eye_r * 0.85)])
	return forging(eye_and_beam(eye_r, beam), width)


# A tapered rectangular beam from a to b; sizes are (across x, across the other way).
static func beam(a: Vector3, b: Vector3, size_a: Vector2, size_b: Vector2) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	var along := (b - a).normalized()
	var across := (Vector3.RIGHT - along * along.x).normalized()
	var other := along.cross(across)
	var ends: Array = []
	for item in [[a, size_a], [b, size_b]]:
		var ring: Array[Vector3] = []
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			ring.append(item[0] + across * (c.x * item[1].x * 0.5) + other * (c.y * item[1].y * 0.5))
		ends.append(ring)
	var middle := (a + b) * 0.5
	for i in 4:
		var j := (i + 1) % 4
		var out: Vector3 = (ends[0][i] + ends[0][j] + ends[1][i] + ends[1][j]) * 0.25 - middle
		_triangle(surface, ends[0][i], ends[0][j], ends[1][j], out)
		_triangle(surface, ends[0][i], ends[1][j], ends[1][i], out)
	for k in 2:
		var out := along * (-1.0 if k == 0 else 1.0)
		_triangle(surface, ends[k][0], ends[k][1], ends[k][2], out)
		_triangle(surface, ends[k][0], ends[k][2], ends[k][3], out)
	surface.generate_normals()
	return surface.commit()


# Emits the triangle wound so its front faces `out`.
static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	if (c - a).cross(b - a).dot(out) < 0.0:
		Revolved.triangle(surface, a, c, b)
	else:
		Revolved.triangle(surface, a, b, c)
