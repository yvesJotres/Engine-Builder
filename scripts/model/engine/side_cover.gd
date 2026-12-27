extends RefCounted

# Engine side cover: a shell standing on the end face of the crankcase and closing over what sits outboard of it (the primary gear and
# clutch on one side, the flywheel and stator on the other). The outline is the convex hull of two circles in the Y/Z plane, grown by a
# margin, so one function draws a round cover (both circles the same) and the obround clutch cover (crank gear circle plus basket circle).
# It is extruded along X from the case face to the outer plate, with a mounting flange at the case face and a stepped outer plate.
# Shapes and sizes are illustrative: they follow the parts they cover, not a measured casting (docs/engine_block_references.md).
# Gasket, perimeter hardware and plug reference: Kawasaki Ninja 400, Engine Cover(s).
# https://www.kawasaki.com/en-us/OwnerCenter/DownloadDiagramPdf/310133?modelcode=EX400HPFBL&modelyear=2023

const SEGMENTS := 96
const GRAPHITE := Color(0.32, 0.34, 0.37)
const FACE_STEP := 0.012
const DOME_HEIGHT := 0.098


# Outline points (Y, Z) of the hull of circle 1 (centre c1, radius r1) and circle 2, grown by `margin`, counter-clockwise.
static func outline(c1: Vector2, r1: float, c2: Vector2, r2: float, margin: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in SEGMENTS:
		var d := Vector2.from_angle(TAU * float(i) / SEGMENTS)
		var p1 := c1 + d * (r1 + margin)
		var p2 := c2 + d * (r2 + margin)
		points.append(p1 if p1.dot(d) >= p2.dot(d) else p2)
	return points


# A cover shell along X from x_in (the case face) to x_out. `out` is +1 when the cover is on the +X side, -1 on -X.
# tower: past the primary gears only circle 1 stands out, the rest closes flat over them; the crank end takes a cover of its own.
# Returns a MeshInstance3D named "SideCover" with the given material (double sided).
static func build(c1: Vector2, r1: float, c2: Vector2, r2: float, x_in: float, x_out: float,
		margin: float, flange: float, material: Material, driven_tip := 0.0, gear_face := 0.0, ribbed := false, tower := false) -> MeshInstance3D:
	# The driven gear can be considerably larger than the clutch basket.
	# Preserve its swept diameter up to the gear face, then taper inward.
	# the wall runs 3 mm outside the gear tips, closer than round the basket, to clear the pedal and pipes beside it
	var base_radius := maxf(r1, driven_tip + 0.03 - margin)
	var base := outline(c1, base_radius, c2, r2, margin)
	var over := c1 if tower else c2 # the second circle of everything outboard of the gears
	var over_r := r1 if tower else r2
	var wall := outline(c1, r1, over, over_r, margin)
	var rim := outline(c1, base_radius, c2, r2, margin + flange)
	var step := outline(c1, r1, over, over_r, margin * 0.55)
	var centre := (c1 + over) * 0.5
	var axis := signf(x_out - x_in)
	var primary := ribbed
	var alloy := GRAPHITE if primary else Color.WHITE
	if axis < 0.0:
		base.reverse()
		wall.reverse()
		rim.reverse()
		step.reverse()
	var x_step := x_out + axis * FACE_STEP
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_color(Color.WHITE)
	var gasket := outline(c1, base_radius, c2, r2, margin + flange + 0.003)
	if axis < 0.0:
		gasket.reverse()
	var n := wall.size()
	for i in n:
		var j := (i + 1) % n
		# outer wall
		surface.set_color(alloy)
		var flange_x := x_in + axis * flange
		var neck := flange_x
		if base_radius > r1 or tower:
			neck = gear_face + axis * 0.03 if tower else lerpf(gear_face, x_out, 0.38)
			_quad(surface, Vector3(flange_x, base[i].x, base[i].y), Vector3(flange_x, base[j].x, base[j].y),
				Vector3(gear_face, base[j].x, base[j].y), Vector3(gear_face, base[i].x, base[i].y))
			_quad(surface, Vector3(gear_face, base[i].x, base[i].y), Vector3(gear_face, base[j].x, base[j].y),
				Vector3(neck, wall[j].x, wall[j].y), Vector3(neck, wall[i].x, wall[i].y))
		_quad(surface, Vector3(neck, wall[i].x, wall[i].y), Vector3(neck, wall[j].x, wall[j].y), Vector3(x_out, wall[j].x, wall[j].y), Vector3(x_out, wall[i].x, wall[i].y))
		# mounting flange: a ring on the case face, a little proud of the wall
		surface.set_color(Color(0.14, 0.15, 0.16))
		var seat := x_in + axis * 0.009
		_quad(surface, Vector3(x_in, gasket[i].x, gasket[i].y), Vector3(x_in, gasket[j].x, gasket[j].y),
			Vector3(seat, gasket[j].x, gasket[j].y), Vector3(seat, gasket[i].x, gasket[i].y))
		_quad(surface, Vector3(seat, gasket[i].x, gasket[i].y), Vector3(seat, gasket[j].x, gasket[j].y),
			Vector3(seat, rim[j].x, rim[j].y), Vector3(seat, rim[i].x, rim[i].y))
		surface.set_color(alloy)
		_quad(surface, Vector3(seat, rim[i].x, rim[i].y), Vector3(seat, rim[j].x, rim[j].y), Vector3(flange_x, rim[j].x, rim[j].y), Vector3(flange_x, rim[i].x, rim[i].y))
		_quad(surface, Vector3(flange_x, rim[i].x, rim[i].y), Vector3(flange_x, rim[j].x, rim[j].y), Vector3(flange_x, base[j].x, base[j].y), Vector3(flange_x, base[i].x, base[i].y))
		# outer plate, the rim of it flat, then a step raised over the middle
		_quad(surface, Vector3(x_out, wall[i].x, wall[i].y), Vector3(x_out, wall[j].x, wall[j].y), Vector3(x_step, step[j].x, step[j].y), Vector3(x_step, step[i].x, step[i].y))
		_tri(surface, Vector3(x_step, step[i].x, step[i].y), Vector3(x_step, step[j].x, step[j].y), Vector3(x_step, centre.x, centre.y))
	# The round inspection boss follows the basket or flywheel axis.
	var cap := minf(r1 * 0.74, r1 + margin - 0.15)
	if primary:
		_clutch_dome(surface, c1, x_step, axis, cap)
	else:
		_turn(surface, c1, x_step, axis, [
			Vector2(cap, 0), Vector2(cap * 0.93, 0.026), Vector2(cap * 0.86, 0.031),
			Vector2(cap * 0.82, 0.019), Vector2(cap * 0.76, 0.037),
			Vector2(cap * 0.48, 0.051), Vector2(0, 0.055)], 48)
	# A second lobe has room for a recessed hex plug above the crank.
	var plug := minf(0.175, r2 * 0.61)
	if not tower and c1.distance_to(c2) > cap + plug + 0.025:
		_turn(surface, c2, x_step, axis, [Vector2(plug, 0), Vector2(plug * 0.82, 0.03),
			Vector2(0, 0.03)], 32)
		surface.set_color(Color(0.20, 0.21, 0.23))
		_turn(surface, c2, x_step, axis, [Vector2(plug * 0.67, 0.03), Vector2(plug * 0.67, 0.038),
			Vector2(0, 0.038)], 24)
		surface.set_color(Color.WHITE)
		_turn(surface, c2, x_step, axis, [Vector2(plug * 0.56, 0.038), Vector2(plug * 0.52, 0.051),
			Vector2(plug * 0.25, 0.051), Vector2(plug * 0.25, 0.038)], 6)
	# Space the through-bolts by perimeter length, including straight runs
	# between unequal lobes. Keep the cast seats within the cover outline.
	var path := Curve2D.new()
	var seats := outline(c1, r1, over, over_r, margin - 0.074)
	for point in seats:
		path.add_point(point)
	path.add_point(seats[0])
	path.bake_interval = 0.02
	var length := path.get_baked_length()
	var count := clampi(roundi(length / 0.51), 6, 16)
	for i in count:
		var at := path.sample_baked(length * (i + 0.5) / count)
		surface.set_color(alloy)
		_turn(surface, at, x_step, axis, [Vector2(0.072, 0), Vector2(0.061, 0.018), Vector2(0, 0.018)], 12)
		surface.set_color(Color(0.34, 0.36, 0.39))
		_turn(surface, at, x_step, axis, [Vector2(0.055, 0.018), Vector2(0.055, 0.024), Vector2(0, 0.024)], 12)
		surface.set_color(Color.WHITE)
		_turn(surface, at, x_step, axis, [Vector2(0.047, 0.024), Vector2(0.047, 0.052),
			Vector2(0.04, 0.059), Vector2(0, 0.059)], 6)
	var mesh := preload("res://scripts/model/parts/mesh_finish.gd").commit(surface)
	var node := MeshInstance3D.new()
	node.name = "SideCover"
	node.set_meta("release_height", FACE_STEP + (DOME_HEIGHT if primary else 0.055))
	node.mesh = mesh
	node.material_override = material.duplicate()
	if node.material_override is StandardMaterial3D:
		node.material_override.vertex_color_use_as_albedo = true
	return node


# The ribs are part of the dome surface. They rise from the outer skirt
# and fade into the pressure plate boss. Profile inspired by the ZX-25R
# clutch housing photographed at https://www.autoby.jp/_ct/17339496
static func _clutch_dome(surface: SurfaceTool, centre: Vector2, x: float, axis: float, radius: float) -> void:
	var origin := Vector3(x, centre.x, centre.y)
	var profile := [Vector3(1, 0, 0), Vector3(0.97, 0.034, 0.008),
		Vector3(0.92, 0.053, 0.025), Vector3(0.73, 0.081, 0.023),
		Vector3(0.55, 0.094, 0.012), Vector3(0.49, DOME_HEIGHT, 0)]
	var previous := PackedVector3Array()
	for i in SEGMENTS + 1:
		var angle := axis * TAU * i / SEGMENTS
		var radial := Vector3(0, cos(angle), sin(angle))
		var ring := PackedVector3Array()
		# Trace the visible ribs from the front-on photograph. Pixel
		# offsets from the dome centre (625,418), +Y up, +Z right.
		var rib := 0.0
		for mark: Vector2 in [Vector2(-40, -158), Vector2(132, -94),
				Vector2(150, 77), Vector2(36, 173), Vector2(-121, 128)]:
			rib = maxf(rib, smoothstep(0.995, 1.0, mark.normalized().dot(Vector2(radial.y, radial.z))))
		for p: Vector3 in profile:
			ring.append(origin + radial * radius * p.x + Vector3.RIGHT * axis * (p.y + rib * p.z))
		if i > 0:
			for j in ring.size() - 1:
				_quad(surface, previous[j], ring[j], ring[j + 1], previous[j + 1])
			_tri(surface, previous[-1], ring[-1], origin + Vector3.RIGHT * axis * DOME_HEIGHT)
		previous = ring


# Lathe a radius/depth profile onto either side in the same mesh, so that
# the hardware also fades when the user switches to inspection mode.
static func _turn(surface: SurfaceTool, centre: Vector2, x: float, axis: float, profile: Array[Vector2], steps: int) -> void:
	for i in steps:
		var a := Vector2.from_angle(axis * TAU * i / steps)
		var b := Vector2.from_angle(axis * TAU * (i + 1) / steps)
		for j in profile.size() - 1:
			var p := profile[j]
			var q := profile[j + 1]
			var u := Vector3(x + axis * p.y, centre.x, centre.y)
			var v := Vector3(x + axis * q.y, centre.x, centre.y)
			var da := Vector3(0, a.x, a.y)
			var db := Vector3(0, b.x, b.y)
			_tri(surface, u + da * p.x, u + db * p.x, v + db * q.x)
			if q.x > 0.0:
				_tri(surface, u + da * p.x, v + db * q.x, v + da * q.x)


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tri(surface, a, b, c)
	_tri(surface, a, c, d)


static func _tri(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	# Godot uses clockwise front faces.
	for v in [a, c, b]:
		surface.set_normal(normal)
		surface.add_vertex(v)
