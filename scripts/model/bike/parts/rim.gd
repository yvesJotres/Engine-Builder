class_name BikeRim
extends RefCounted

# A cast motorcycle wheel: a barrel with a real drop centre and bead lips, five tapered spokes and a hub with a bearing
# bore. The model it replaces was two TorusMesh rings, so the wheel had no spokes at all and the brake disc looked like it
# floated.
#
# Scene units; `rim_r` is the bead seat radius, `rim_w` the barrel width across the beads, and both come from the tyre
# fitment table (BikeTyre.rim_width), so a 150/60-17 rear sits on a 114.3 mm barrel and a 110/70-17 front on 76.2 mm.
#
# The barrel's section is what makes a rim read as a rim: a lip standing proud of the bead seat, the bead seat itself, then
# the drop centre well below it - which is what lets a tyre be fitted over the flange.

const SPOKES := 5
const SPOKE_CORNER := 0.18 # ESTIMATE: the cast radius on a spoke's edges, as a share of its thinner side
const BARREL_STEPS := 64

# The 2015 R1M's wheels: five pairs of spokes. Measured on a side photo (docs/tyre_references.md): distance from the axle in
# scene units, angle from the middle of the pair and angular width, both in degrees. Inside 1.65 at the front and 1.30 at the
# rear the brake disc and sprocket hide the spokes: there they run on straight until they meet the next pair's, at the hub.
const PAIRED := {
	true: [Vector3(0.60, 36.0, 15.8), Vector3(0.75, 36.0, 15.8), Vector3(1.20, 21.5, 8.6), Vector3(1.65, 15.7, 6.0), Vector3(1.72, 14.85, 6.45),
		Vector3(1.80, 14.1, 7.7), Vector3(1.88, 13.4, 9.15), Vector3(1.94, 13.25, 11.0), Vector3(1.985, 13.2, 15.0)],
	false: [Vector3(0.60, 36.0, 14.5), Vector3(0.95, 36.0, 9.5), Vector3(1.30, 22.5, 7.2), Vector3(1.45, 18.9, 5.9), Vector3(1.60, 16.1, 5.8),
		Vector3(1.75, 13.85, 6.3), Vector3(1.85, 12.5, 7.4), Vector3(1.92, 12.0, 9.4), Vector3(1.985, 11.9, 14.0)],
}
const PAIRED_COLOUR := Color(0.09, 0.10, 0.42) # the photo's blue
const FLANGE := 0.13 # the photo's rim edge, 229 mm from the axle, above a 17 in bead seat
const FLANGE_T := 0.055 # estimate
const WELL := 0.162 # the wheel opens at 197.5 mm in the photo, one wall under the well

# Barrel section: (radial offset from the bead seat, half width as a share of the barrel width), one side only.
const BARREL_SECTION := [
	Vector2(0.014, 0.500), # flange lip, proud of the bead seat
	Vector2(0.006, 0.470), # lip rolls back in
	Vector2(0.000, 0.400), # bead seat
	Vector2(-0.026, 0.300), # drop centre wall
	Vector2(-0.042, 0.120), # drop centre floor
	Vector2(-0.042, 0.000),
]


static func build(rim_r: float, rim_w: float, hub_r: float, mat: Material, dark: Material, split_spokes := false,
		paired := false, front := false) -> Node3D:
	var group := Node3D.new()
	group.name = "Rim"
	var barrel := MeshInstance3D.new()
	barrel.name = "RimBarrel"
	barrel.mesh = barrel_mesh(rim_r, rim_w, 0.022, paired)
	barrel.material_override = mat
	group.add_child(barrel)
	# five tapered spokes, from the hub out to the barrel's drop centre
	for i in SPOKES:
		if paired:
			for branch: int in [-1, 1]:
				_paired_spoke(group, i, branch, rim_w, PAIRED[front], mat)
			continue
		for branch in ([-1, 1] if split_spokes else [0]):
			var spoke := MeshInstance3D.new()
			spoke.name = "RimSpoke%d_%d" % [i, branch] if split_spokes else "RimSpoke%d" % i
			spoke.mesh = _spoke_mesh(hub_r, rim_r - 0.025, rim_w * 0.19, rim_w * 0.13,
				rim_w * (0.23 if split_spokes else 0.46), rim_w * (0.14 if split_spokes else 0.27),
				float(branch) * rim_w * 0.19)
			spoke.material_override = mat
			spoke.rotation.x = TAU * float(i) / float(SPOKES)
			group.add_child(spoke)
	# the hub, with a bearing bore through it
	var hub := MeshInstance3D.new()
	hub.name = "RimHub"
	var hub_mesh := CylinderMesh.new()
	hub_mesh.top_radius = hub_r
	hub_mesh.bottom_radius = hub_r * 0.94
	hub_mesh.height = rim_w * 0.60
	hub_mesh.radial_segments = 24
	hub.mesh = hub_mesh
	hub.rotation.z = PI * 0.5
	hub.material_override = dark
	group.add_child(hub)
	var bore := MeshInstance3D.new()
	bore.name = "RimBore"
	var bore_mesh := CylinderMesh.new()
	bore_mesh.top_radius = hub_r * 0.44
	bore_mesh.bottom_radius = hub_r * 0.44
	bore_mesh.height = rim_w * 0.70
	bore_mesh.radial_segments = 16
	bore.mesh = bore_mesh
	bore.rotation.z = PI * 0.5
	bore.material_override = Materials.unlit()
	group.add_child(bore)
	# the valve stem, through the bottom of the barrel between two spokes and pointing at the hub
	var valve := MeshInstance3D.new()
	valve.name = "ValveStem"
	var valve_mesh := CylinderMesh.new()
	valve_mesh.top_radius = 0.011
	valve_mesh.bottom_radius = 0.011
	valve_mesh.height = 0.10
	valve_mesh.radial_segments = 8
	valve.mesh = valve_mesh
	valve.rotation.x = 0.63 # the stem points out of the barrel, between two spokes
	var seat := rim_r - (WELL if paired else -BARREL_SECTION[-1].x) - 0.022 # the barrel's inside face
	valve.position = Vector3(0.0, cos(0.63), sin(0.63)) * (seat - valve_mesh.height * 0.5 + 0.01)
	valve.material_override = Materials.steel()
	group.add_child(valve)
	return group


# The barrel: a section with a wall thickness, revolved about the wheel's X axle. The section is a *closed* loop - the
# outside contour out to the bead lip, then the inside contour back - so the result is a hollow shell with real wall
# thickness. Emitting both windings of a single-sided surface instead (as this did first) makes the trough read as a solid
# white plate from any three-quarter angle, which is exactly what it looked like.
static func barrel_mesh(rim_r: float, rim_w: float, wall := 0.022, flanged := false) -> ArrayMesh:
	# (width, radius) round the section, one side, then mirrored to the other bead
	var half := PackedVector2Array()
	for p in BARREL_SECTION:
		half.append(Vector2(p.y * rim_w, rim_r + p.x))
	var contour := PackedVector2Array()
	for p in half:
		contour.append(p)
	for i in range(half.size() - 2, -1, -1):
		contour.append(Vector2(-half[i].x, half[i].y))
	# close the loop with the inner wall, so the shell is watertight and reads as metal rather than paper
	var loop := PackedVector2Array()
	for p in contour:
		loop.append(p)
	for i in range(contour.size() - 1, -1, -1):
		loop.append(Vector2(contour[i].x, contour[i].y - wall))
	if flanged:
		# the tyre's side from one bead to the other, then back along the axle's side
		var edge := rim_w * 0.5
		var outside := [Vector2(edge + FLANGE_T, FLANGE), Vector2(edge, FLANGE), Vector2(edge, 0.0), Vector2(edge * 0.82, 0.0),
			Vector2(edge * 0.55, -WELL), Vector2(0.0, -WELL)]
		var inside := [Vector2(0.0, -WELL - wall), Vector2(edge * 0.58, -WELL - wall), Vector2(edge * 0.88, -wall), Vector2(edge + FLANGE_T, -wall)]
		loop = PackedVector2Array()
		for p: Vector2 in outside:
			loop.append(Vector2(p.x, rim_r + p.y))
		for i in range(outside.size() - 2, -1, -1):
			loop.append(Vector2(-outside[i].x, rim_r + outside[i].y))
		for i in range(inside.size() - 1, 0, -1):
			loop.append(Vector2(-inside[i].x, rim_r + inside[i].y))
		for p: Vector2 in inside:
			loop.append(Vector2(p.x, rim_r + p.y))
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var steps := BARREL_STEPS
	var rows := loop.size()
	for i in rows:
		var radial: float = loop[i].y
		var across: float = loop[i].x
		for s in steps:
			var ang := TAU * float(s) / float(steps)
			verts.append(Vector3(across, cos(ang) * radial, sin(ang) * radial))
	for i in rows:
		var prev: Vector2 = loop[(i - 1 + rows) % rows]
		var next: Vector2 = loop[(i + 1) % rows]
		var tangent := Vector2(next.x - prev.x, next.y - prev.y)
		# the section runs anticlockwise, so the outward normal is the tangent turned a quarter turn
		var n := Vector2(tangent.y, -tangent.x).normalized() if tangent.length() > 1e-6 else Vector2(0.0, 1.0)
		for s in steps:
			var ang := TAU * float(s) / float(steps)
			normals.append(Vector3(n.x, cos(ang) * n.y, sin(ang) * n.y))
	for i in rows:
		var i2 := (i + 1) % rows
		for s in steps:
			var s2 := (s + 1) % steps
			var a := i * steps + s
			var b := i * steps + s2
			var c := i2 * steps + s
			var d := i2 * steps + s2
			indices.append_array([a, b, c, b, d, c]) # Godot draws the side whose corners run clockwise
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, preload("res://scripts/model/parts/mesh_finish.gd").smooth(arrays))
	return mesh


static func _paired_spoke(group: Node3D, i: int, branch: int, rim_w: float, stations: Array, mat: Material) -> void:
	var rings := []
	for at: Vector3 in stations:
		# shortcut: the thickness along the axle is an estimate, the same as the other wheels'; replace when measured
		var x := rim_w * lerpf(0.095, 0.065, inverse_lerp(stations[0].x, stations[-1].x, at.x))
		var ring := []
		var wide: float = deg_to_rad(at.z * 0.5) * at.x
		var cut := minf(x, wide) * 2.0 * SPOKE_CORNER
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var pair := [Vector2(corner.x * (x - cut), corner.y), Vector2(corner.x * x, corner.y * (1.0 - cut / wide))]
			if corner.x * corner.y > 0.0:
				pair.reverse()
			for p: Vector2 in pair:
				var angle := deg_to_rad(at.y * branch + at.z * 0.5 * p.y)
				ring.append(Vector3(p.x, cos(angle) * at.x, sin(angle) * at.x))
		rings.append(ring)
	var spoke := BikeSwingarm.add_loft(group, "RimSpoke%d_%d" % [i, branch], [rings], mat)
	spoke.rotation.x = TAU * i / SPOKES


# One spoke: a tapered prism running out from the hub to the barrel, root wide and tip narrow, so it reads as cast rather
# than as a stick. Built along +Y and rotated into place by the caller.
# `thick_root`/`thick_tip` are across the wheel (along the axle), `width_root`/`width_tip` are tangential - a cast spoke is
# a blade that is deep in the wheel's plane and thin across it, and having those two the wrong way round makes a fin.
static func _spoke_mesh(hub_r: float, tip_r: float, thick_root: float, thick_tip: float, width_root: float,
		width_tip: float, tip_offset := 0.0) -> ArrayMesh:
	var root := Vector3(0.0, hub_r * 0.85, 0.0)
	var tip := Vector3(0.0, tip_r, tip_offset)
	var corners := []
	for p in [[root, thick_root, width_root], [tip, thick_tip, width_tip]]:
		var at: Vector3 = p[0]
		var thick: float = p[1]
		var w: float = p[2]
		var cut := minf(thick, w) * SPOKE_CORNER
		var ring := []
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var along := at + Vector3(corner.x * (thick * 0.5 - cut), 0.0, corner.y * w * 0.5)
			var up := at + Vector3(corner.x * thick * 0.5, 0.0, corner.y * (w * 0.5 - cut))
			ring.append_array([along, up] if corner.x * corner.y < 0.0 else [up, along])
		corners.append(ring)
	var verts := PackedVector3Array()
	for k in 8: # Godot draws the side whose corners run clockwise
		var k2 := (k + 1) % 8
		for p: Vector3 in [corners[0][k], corners[0][k2], corners[1][k2], corners[0][k], corners[1][k2], corners[1][k]]:
			verts.append(p)
	for k in range(1, 7): # the two ends, inside the hub and the barrel
		for p: Vector3 in [corners[0][0], corners[0][k + 1], corners[0][k], corners[1][0], corners[1][k], corners[1][k + 1]]:
			verts.append(p)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, preload("res://scripts/model/parts/mesh_finish.gd").smooth(arrays, 60.0))
	return mesh
