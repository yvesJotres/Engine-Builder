class_name BikeTyre
extends RefCounted

# A motorcycle tyre's cross-section, as a surface of revolution.
#
# This is not a car tyre and not a torus. Sources behind the shape:
#  - A motorcycle tyre's profile is *progressive*: a large radius at the crown to hold a lean angle, a much tighter radius
#    through the shoulder, then a near-vertical sidewall. "The radius will get smaller the more you get towards the
#    sidewall" (motorcycle rim/tyre design discussion), and makers sell this as a multi-radius contour - Metzeler's "Single
#    Radius Contour" is the touring exception, sport profiles are multi-radius.
#  - Tread width is not section width: "in contrast to other types of tires, the tread width of motorcycle tires is normally
#    wider than the section width", so the tread wraps past the crown toward the shoulder and the widest point of the section
#    sits below the tread edge (Japanese motorcycle tyre handbook: section width / overall diameter / crown radius / rim
#    diameter diagram).
#  - Rim width comes from the fitment charts: 150/60-17 takes a 4.00-4.75 in rim, 110/70-17 a 3.00-3.50 in rim, 180/55-17 a
#    5.50-6.00 in rim. A 150 on a 4.5 in rim bulges ~18 mm a side: the section width is the carcass, not the rim.
#
# Everything here is in scene units (1 unit = 100 mm). The node carries meta("tyre_radius") and meta("tyre_width"), which is
# how the clearance checks find a tyre now that it is not a TorusMesh.

# Traced from a head-on product photo of a 180/55 Pirelli Diablo Rosso IV (docs/tyre_references.md): the crown is close to
# a circle of half the section width, carried well round towards the widest point. One rear tyre; fronts use the same.
const CROWN_SHARE := 0.86 # how far out from the centre line the crown arc runs, as a share of the half width
const CROWN_RADIUS_SHARE := 0.5 # crown radius of curvature, as a multiple of the section width
const CROWN_SAMPLES := 14

# Tread, modelled on the Pirelli Diablo Rosso reference shots: a smooth slick with long, thin, tapered grooves that leave
# the centre in a V and sweep back toward the shoulder with a pronounced kink partway out. There is no tread grid, no block
# pattern and no centre rib - the rubber is one continuous surface and the grooves are narrow slits between panels.
#
# The grooves are gaps between *panels* of rubber, each panel a parallelogram that leans as it runs outboard. Two segments
# per panel put the kink in. Panels are all the same width, so no panel can degenerate into a sliver - which is exactly what
# went wrong when the pads were tilted individually.
const TREAD_DEPTH := 0.035 # estimated 3.5 mm groove depth
const TREAD_PANELS := 13 # grooves per side, round the circumference
const TREAD_GROOVE := 0.025 # angular opening before allowing for the sweep
const TREAD_END := 0.76 # how far out the grooves reach, as a share of the half width
const TREAD_KNEE := 0.44 # where the kink is, as a share of the half width
# The sweep has to stay inside the panel pitch (2*PI/13 = 0.48 rad), or each groove crosses its neighbour and the pattern
# interleaves into noise - which is exactly what the first attempt looked like.
const TREAD_LEAN_KNEE := 0.15 # radians of sweep from the centre line to the kink
const TREAD_LEAN_END := 0.21 # radians of sweep from the kink to the shoulder
const TREAD_STEPS := 8
const STEPS_AROUND := TREAD_PANELS * (TREAD_STEPS + 1)

# Rim widths from the fitment charts, in scene units, keyed by section width (mm).
const RIM_WIDTHS := {
	110: 0.762, # 110/70-17 on a 3.00 in rim (3.00-3.50 approved)
	120: 0.889, # 120/70-17 on a 3.50 in rim
	130: 0.889,
	140: 1.016, # 140/70-17 on a 4.00 in rim
	150: 1.143, # 150/60-17 on a 4.50 in rim (4.00-4.75 approved)
	160: 1.143,
	180: 1.397, # 180/55-17 on a 5.50 in rim (5.50-6.00 approved)
	190: 1.524, # 190/50-17 on a 6.00 in rim
	200: 1.524,
}


# The rim a tyre of this section width actually sits on, scene units.
static func rim_width(section_mm: int) -> float:
	if RIM_WIDTHS.has(section_mm):
		return float(RIM_WIDTHS[section_mm])
	return maxf(section_mm * 0.0075, 0.6) # ESTIMATE: 0.75 of the section, for sizes the chart above does not list


# The section contour: (height above the bead, half width), in scene units, from one bead over the crown to the other.
# Named anchors rather than one formula, because that is how a profile is specified: bead, sidewall bulge, widest point,
# shoulder, crown arc.
# With `flange` the tyre stands against a rim flange that high before it bulges out over it.
static func section(width: float, sidewall: float, rim_w: float, cut_share := 0.0, flange := 0.0) -> PackedVector2Array:
	var half := width * 0.5
	var bead := rim_w * 0.5
	var crown_r := width * CROWN_RADIUS_SHARE
	var crown_edge := half * CROWN_SHARE
	# height of the crown arc at a given half width: a circle of radius crown_r peaking at `sidewall`
	var crown_at := func(y: float) -> float: return sidewall - (crown_r - sqrt(maxf(crown_r * crown_r - y * y, 0.0)))
	var points := PackedVector2Array()
	points.append(Vector2(0.0, bead)) # bead seat
	if flange > 0.0:
		points.append(Vector2(flange, bead))
	points.append(Vector2(maxf(sidewall * 0.10, flange + 0.02 if flange > 0.0 else 0.0), bead + (half - bead) * 0.55)) # sidewall leaves the rim
	points.append(Vector2(sidewall * 0.22, half * 0.965))
	points.append(Vector2(sidewall * 0.33, half)) # widest point, below mid height
	# shoulder: up to the crown edge, leaving the widest point upright and meeting the arc along its own slope
	var shoulder_from := Vector2(sidewall * 0.33, half)
	var shoulder_to := Vector2(float(crown_at.call(crown_edge)), crown_edge)
	var slope := crown_edge / sqrt(crown_r * crown_r - crown_edge * crown_edge)
	var control := Vector2(maxf(shoulder_to.x - (half - crown_edge) * slope, shoulder_from.x), half)
	for i in range(1, 9):
		points.append(_quad(shoulder_from, control, shoulder_to, float(i) / 8.0))
	# crown: a wide arc, sampled from the crown edge in to the centre line. With `cut_share` the arc stops short of the
	# centre, which leaves a hole for the tread to fill: the tread's top is then the tyre's own envelope, and its grooves
	# are recesses in that envelope rather than ribs standing on top of a sunken carcass.
	if cut_share > 0.0:
		var cut: float = half * clampf(cut_share, 0.0, 0.95)
		for i in range(1, CROWN_SAMPLES + 1):
			var y: float = crown_edge * (1.0 - float(i) / float(CROWN_SAMPLES))
			if y < cut:
				break
			points.append(Vector2(float(crown_at.call(y)), y))
		points.append(Vector2(float(crown_at.call(cut)), cut))
		return points
	for i in range(1, CROWN_SAMPLES + 1):
		var y: float = crown_edge * (1.0 - float(i) / float(CROWN_SAMPLES))
		points.append(Vector2(float(crown_at.call(y)), y))
	return points


static func _quad(a: Vector2, control: Vector2, b: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return a * (u * u) + control * (2.0 * u * t) + b * (t * t)


# The tyre, ready to hang on a wheel pivot. `rim_r` is the bead seat radius.
static func build(outer_r: float, width: float, rim_r: float, mat: Material, arc_degrees := 360.0,
		rim_w := -1.0, model := "sport_v", front := false, flange := 0.0) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = "Tyre"
	# the carcass stops short of the quoted diameter by the tread depth, so the blocks' crowns land on it and the tyre is
	# as big as its sidewall says rather than 8 mm bigger
	var rs10 := model == "rs10"
	instance.mesh = _revolve(outer_r, width, rim_r, arc_degrees, rim_w, TreadRS10.END if rs10 else TREAD_END, flange,
		TreadRS10.steps_around(front) if rs10 else STEPS_AROUND)
	# A soft highlight across the crown separates tread edges from the groove floor.
	var base_colour := Color(0.14, 0.14, 0.15)
	if mat is StandardMaterial3D:
		base_colour = (mat as StandardMaterial3D).albedo_color
	var carcass_mat := StandardMaterial3D.new()
	carcass_mat.albedo_color = base_colour.lerp(Color(0.17, 0.17, 0.18), 0.42)
	carcass_mat.roughness = 0.88
	preload("res://scripts/model/wear.gd").apply(carcass_mat, "rubber")
	carcass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED # a tyre is a thin shell, seen from inside the arch as well
	instance.material_override = carcass_mat
	# the groove floor is the same rubber, a shade darker, so it can only differ by albedo and shadow
	var groove_mat := carcass_mat.duplicate() as StandardMaterial3D
	groove_mat.albedo_color = base_colour.darkened(0.65)
	groove_mat.metallic_specular = 0.0
	instance.set_meta("tyre_radius", outer_r)
	instance.set_meta("tyre_width", width)
	# the tread belongs to the tyre: an isolated render without it shows a smooth balloon, and a painted pattern on a
	# smooth crown reads as a sticker rather than as rubber
	var parts: Array = TreadRS10.meshes(outer_r, width, front) if rs10 else [tread_panels(outer_r, width, rim_r), tread_floor(outer_r, width, rim_r)]
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "TreadFloor"
	floor_mesh.mesh = parts[1]
	floor_mesh.material_override = groove_mat
	instance.add_child(floor_mesh)
	var tread := MeshInstance3D.new()
	tread.name = "Tread"
	tread.mesh = parts[0]
	tread.material_override = carcass_mat
	instance.add_child(tread)
	return instance


# The section revolved about Y: the caller turns it a quarter turn so the wheel spins about X.
static func _revolve(outer_r: float, width: float, rim_r: float, arc_degrees := 360.0, rim_w := -1.0,
		cut_share := 0.0, flange := 0.0, around := STEPS_AROUND) -> ArrayMesh:
	var half := width * 0.5
	var bead_w := (rim_width(int(round(width * 100.0))) if rim_w < 0.0 else rim_w)
	var contour := section(width, outer_r - rim_r, bead_w, cut_share, flange)
	# Two moulded circumferential lines. Interpolate along the sidewall
	# and keep their crests inside the nominal section width.
	for index in ([5, 2] if flange > 0.0 else [4, 1]):
		var start := contour[index]
		var end := contour[index + 1]
		for t in [0.60, 0.50, 0.40]:
			var p := start.lerp(end, t)
			if t == 0.50:
				p.y = minf(half, p.y + 0.009)
			contour.insert(index + 1, p)
	# mirror about the centre line: bead, over the crown, back down to the other bead. Without the mirror this is half a
	# tyre with a flat open side.
	var rows: Array = []
	for p in contour:
		rows.append(Vector2(p.x, p.y / half)) # (height, width fraction)
	var mirrored := []
	var split := rows.size() - 1
	for i in range(split if cut_share > 0.0 else split - 1, -1, -1):
		mirrored.append(Vector2(contour[i].x, -contour[i].y / half))
	rows.append_array(mirrored)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var steps := maxi(6, int(round(around * clampf(arc_degrees, 30.0, 360.0) / 360.0)))
	# Match every shoulder vertex to the last tread row, including the
	# narrower groove interval. Equal angular steps left pinholes at the join.
	var angles := PackedFloat32Array()
	var pitch := TAU / TREAD_PANELS
	for s in steps:
		var angle := TAU * s / around
		if cut_share == TREAD_END and arc_degrees >= 360.0:
			var panel := floori(float(s) / (TREAD_STEPS + 1))
			var subdivision := s % (TREAD_STEPS + 1)
			angle = pitch * (panel + 0.5) + TREAD_LEAN_KNEE + TREAD_LEAN_END
			angle += (pitch - TREAD_GROOVE) * subdivision / TREAD_STEPS
		angles.append(angle)
	for i in rows.size():
		var radial: float = rim_r + rows[i].x
		var across: float = rows[i].y * half
		for s in steps:
			var ang := angles[s]
			verts.append(Vector3(cos(ang) * radial, across, sin(ang) * radial))
	for i in rows.size():
		var prev: Vector2 = rows[maxi(i - 1, 0)]
		var next: Vector2 = rows[mini(i + 1, rows.size() - 1)]
		if cut_share > 0.0 and i == split:
			next = rows[i]
		if cut_share > 0.0 and i == split + 1:
			prev = rows[i]
		var tangent := Vector2((prev.y - next.y) * half, next.x - prev.x)
		var section_normal := tangent.normalized() if tangent.length() > 1e-6 else Vector2(0.0, 1.0)
		for s in steps:
			var ang := angles[s]
			normals.append(Vector3(cos(ang) * section_normal.x, section_normal.y, sin(ang) * section_normal.x))
	var closed := arc_degrees >= 359.9
	for i in rows.size() - 1:
		if cut_share > 0.0 and i == split:
			continue # Only the tread and its recessed floor span the crown.
		for s in steps:
			var s2 := (s + 1) % steps if closed else mini(s + 1, steps - 1)
			var a := i * steps + s
			var b := i * steps + s2
			var c := (i + 1) * steps + s
			var d := (i + 1) * steps + s2
			indices.append_array([a, c, b, b, c, d])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, preload("res://scripts/model/parts/mesh_finish.gd").wind(arrays))
	return mesh

# Follow the same swept edges as the tread walls. A separately tessellated
# cylinder breaks through the shallow ends of the grooves at the shoulders.
static func tread_floor(outer_r: float, width: float, _rim_r: float) -> ArrayMesh:
	return tread_panels(outer_r, width, _rim_r, TREAD_PANELS, true)


# The tread. The tyre carcass is one smooth revolve; the rubber sits on top of it as a continuous skin, and the grooves are
# the gaps between panels of that skin, cut down to the carcass. Each groove has two walls, and the
# skin fades to nothing at the shoulder, which is why the tread stops and the shoulder is slick.
#
# What went wrong before: pads that tilted individually became slivers; pads that were single flat quads across 26 degrees
# sagged below the crown and let the carcass poke through; a flat colour band could not be sunk at all. This version is
# tessellated in both directions and carries no colour tricks - the depth is geometry.
static func tread_panels(outer_r: float, width: float, _rim_r: float, panels := TREAD_PANELS, floor_only := false) -> ArrayMesh:
	var half := width * 0.5
	var crown_r := width * CROWN_RADIUS_SHARE
	var pitch := TAU / float(panels)
	var rubber := pitch - TREAD_GROOVE
	var y_end: float = half * TREAD_END
	var knee_share: float = TREAD_KNEE / TREAD_END
	var crown_at := func(y: float) -> float: return outer_r - (crown_r - sqrt(maxf(crown_r * crown_r - y * y, 0.0)))
	# the skin's thickness falls to zero at the shoulder, so the tread meets the slick with a ramp and not a cliff
	var thickness := func(v: float) -> float: return TREAD_DEPTH * (1.0 - smoothstep(0.70, 1.0, v))
	var angle_at := func(base: float, v: float) -> float:
		if v <= knee_share:
			return base + TREAD_LEAN_KNEE * v / knee_share
		return base + TREAD_LEAN_KNEE + TREAD_LEAN_END * (v - knee_share) / (1.0 - knee_share)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var along := 1 if floor_only else TREAD_STEPS
	var across := 6
	for side in [-1.0, 1.0]:
		for i in panels:
			var base: float = pitch * float(i) + pitch * 0.5
			# grid[across+1][along+1] of the skin's outer surface, and the same points pushed down to the carcass
			var top := []
			var low := []
			for j in across + 1:
				var v := float(j) / float(across)
				var y: float = lerpf(0.0, y_end, v) * side
				var angle: float = float(angle_at.call(base, v))
				var radius: float = float(crown_at.call(absf(y)))
				var depth: float = float(thickness.call(v))
				var row_top := []
				var row_low := []
				for k in along + 1:
					var a: float = angle + (lerpf(rubber, pitch, float(k)) if floor_only else rubber * float(k) / float(along))
					row_top.append(Vector3(cos(a) * radius, y, sin(a) * radius))
					row_low.append(Vector3(cos(a) * (radius - depth), y, sin(a) * (radius - depth)))
				top.append(row_top)
				low.append(row_low)
			if floor_only:
				top = low
			# the skin itself
			for j in across:
				for k in along:
					var quad := [top[j][k], top[j][k + 1], top[j + 1][k + 1], top[j + 1][k]]
					var mid: Vector3 = (quad[0] + quad[1] + quad[2] + quad[3]) * 0.25
					_add_quad(verts, normals, indices, quad, Vector3(mid.x, 0.0, mid.z).normalized())
			if floor_only:
				continue
			# the two groove walls, and nothing else: the shoulder edge ramps into the carcass by itself
			for j in across:
				for k in [0, along]:
					var a: Vector3 = top[j][k]
					var b: Vector3 = top[j + 1][k]
					var a_low: Vector3 = low[j][k]
					var b_low: Vector3 = low[j + 1][k]
					var mid: Vector3 = (a + b) * 0.5
					var tangent := Vector3(-mid.z, 0.0, mid.x)
					var facing: Vector3 = tangent * (-1.0 if k == 0 else 1.0)
					_add_quad(verts, normals, indices, [a_low, a, b, b_low], facing)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, preload("res://scripts/model/parts/mesh_finish.gd").smooth(preload("res://scripts/model/parts/mesh_finish.gd").wind(arrays)))
	return mesh


# Appends a quad, flipping its winding if it would face into the surface rather than out of it.
static func _add_quad(verts: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array,
		quad: Array, outward: Vector3) -> void:
	var a: Vector3 = quad[0]
	var b: Vector3 = quad[1]
	var c: Vector3 = quad[2]
	var d: Vector3 = quad[3]
	var n := (b - a).cross(c - a)
	if n.length() < 1e-9:
		return
	n = n.normalized()
	if n.dot(outward) < 0.0:
		var swap := b
		b = d
		d = swap
		n = -n
	var base := verts.size()
	for point in [a, b, c, d]:
		verts.append(point)
		normals.append(n)
	if b != c:
		indices.append_array([base, base + 2, base + 1])
	if c != d:
		indices.append_array([base, base + 3, base + 2])
