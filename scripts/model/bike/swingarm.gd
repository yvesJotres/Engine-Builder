class_name BikeSwingarm
extends RefCounted

# The rear swingarm, modelled as a cast arm rather than a stick from the frame rail to the axle.
#
# A real arm does four things this has to reflect:
#   1. it hangs from a pivot boss inside the frame, narrower than the tyre, so it starts INBOARD of the wheel;
#   2. it splays outward immediately, clearing the tyre before it reaches the tyre's front edge;
#   3. from the elbow it runs straight to the axle along the chain line, tapering as the bending load falls away;
#   4. the two arms are tied by a torsion box behind the shock, and end in an axle block with a chain adjuster.
#
# The section is swept along a three-point path (pivot -> elbow -> axle), so the arm bends where a real one does, and each
# ring is tapered: deep at the pivot, shallow at the axle. Scene units, 1 unit = 100 mm; proportions are ESTIMATE.
#
# The arms are added straight to `host` (the Chassis node) under the names Swingarm-1 / Swingarm1: tests and
# tools/diagnostics/render_swingarm.gd address them at those paths.

const PIVOT_W := 0.30 # section across the bike at the pivot
const PIVOT_H := 0.46 # and its depth: a cast arm is deepest where it meets the frame
const ELBOW_W := 0.26
const ELBOW_H := 0.34
const AXLE_W := 0.24
const AXLE_H := 0.26
const ELBOW_AT := 0.34 # where along the arm it stops splaying out and runs straight
const AXLE_SETBACK := 0.18 # the arm's centreline sits this far outboard of the tyre's half width
const BRACE_AT := 0.42
const BRACE_H := 0.24
const BRACE_W := 0.18
# Section scale on the station sizes above (x: width across the bike, y: depth). ESTIMATE: no source gives a section.
# Sourced: a single-sided arm has to be much stiffer and more heavily built than either arm of a pair (Wikipedia, Swingarm).
const PAIR_ARM_SCALE := Vector2(1.35, 1.3)
const SINGLE_ARM_SCALE := Vector2(2.0, 1.55)
# Banana arm: the centreline arcs away from the straight pivot-to-axle line instead of running as two straight legs.
# ESTIMATE: no page found states the direction or the size. BOW_Y is in scene units (1 = 100 mm); positive bows up in the
# middle. Flip the sign if a reference photo shows it bowing down.
const BOW_Y := 0.35 # 45 mm lifts the Panigale arm into the subframe rail by 1 mm (swingarm_clearance_test); 35 mm clears it
const BANANA_STEPS := 9


static func build(host: Node3D, pivot: Vector3, rear: Vector3, rear_half: float, frame_half_width: float,
		steel: Material, dark: Material, clear_x := 0.0, single_sided := false) -> void:
	# `clear_x` is how far out the drive-side arm has to sit so that it passes *outside* the chain and the rear sprocket,
	# which is how a real swingarm is laid out: the chain runs in the gap between the arm and the wheel, not through the arm.
	# `single_sided`: one arm only, on the chain side (the sign of clear_x, so world +X = the rider's left by default).
	# The other side of the wheel is an open hub.
	var arm_side: float = signf(clear_x) if clear_x != 0.0 else -1.0
	var arm_scale := SINGLE_ARM_SCALE if single_sided else PAIR_ARM_SCALE
	for side in ([arm_side] if single_sided else [-1.0, 1.0]):
		var tag := str(int(side))
		var start := Vector3(side * (frame_half_width - 0.06), pivot.y, pivot.z) # inside the frame, not on its skin
		var axle_out: float = rear_half + AXLE_SETBACK + AXLE_W * 0.5 * (arm_scale.x - 1.0) # a thicker arm grows outward, never into the tyre
		if side * clear_x > 0.0:
			# `clear_x` is the centreline a standard section needs to miss the chain. A single-sided casting is wider, so its
			# centreline moves out by half the extra width: the arm stays outboard of the chain instead of swallowing the gap.
			axle_out = maxf(axle_out, absf(clear_x) + AXLE_W * 0.5 * (arm_scale.x - 1.0))
		var axle_x: float = side * axle_out
		var elbow := Vector3(axle_x, pivot.y - 0.06, lerpf(pivot.z, rear.z, ELBOW_AT))
		var end := Vector3(axle_x, rear.y, rear.z)

		var arm := MeshInstance3D.new()
		arm.name = "Swingarm%s" % tag
		var banana := _banana(start, elbow, end, arm_scale)
		arm.mesh = _swept_arm(banana[0], banana[1])
		arm.material_override = dark
		host.add_child(arm)

		# the pivot boss: the arm is a casting round a bearing, not a cut-off box
		var boss := MeshInstance3D.new()
		boss.name = "SwingarmBoss%s" % tag
		var boss_mesh := CylinderMesh.new()
		boss_mesh.top_radius = PIVOT_H * 0.42 * arm_scale.y
		boss_mesh.bottom_radius = PIVOT_H * 0.42 * arm_scale.y
		boss_mesh.height = PIVOT_W * 1.08 * arm_scale.x
		boss_mesh.radial_segments = 20
		boss.mesh = boss_mesh
		boss.position = start
		boss.rotation.z = PI * 0.5
		boss.material_override = dark
		host.add_child(boss)

		# rounded axle end: a real arm closes round the spindle housing
		var housing := MeshInstance3D.new()
		housing.name = "AxleHousing%s" % tag
		var housing_mesh := CylinderMesh.new()
		housing_mesh.top_radius = AXLE_H * 0.56 * arm_scale.y
		housing_mesh.bottom_radius = AXLE_H * 0.56 * arm_scale.y
		housing_mesh.height = AXLE_W * 1.04 * arm_scale.x
		housing_mesh.radial_segments = 20
		housing.mesh = housing_mesh
		housing.position = end
		housing.rotation.z = PI * 0.5
		housing.material_override = steel
		host.add_child(housing)

		var plate := MeshInstance3D.new()
		plate.name = "AxlePlate%s" % tag
		var plate_mesh := BoxMesh.new()
		plate_mesh.size = Vector3(AXLE_W * 0.96 * arm_scale.x, AXLE_H * 1.35 * arm_scale.y, 0.36)
		plate.mesh = plate_mesh
		plate.position = end + Vector3(0.0, -0.02, -0.10)
		plate.material_override = steel
		host.add_child(plate)

		var adjuster := MeshInstance3D.new()
		adjuster.name = "AxleAdjuster%s" % tag
		var adjuster_mesh := BoxMesh.new()
		adjuster_mesh.size = Vector3(AXLE_W * 0.5, AXLE_H * 0.3, 0.34)
		adjuster.mesh = adjuster_mesh
		adjuster.position = end + Vector3(0.0, AXLE_H * 0.52, -0.26)
		adjuster.material_override = steel
		host.add_child(adjuster)

	# the chain slider goes over the elbow of one arm: for a pair, the world -X arm (the rider's right), even though the
	# default chain plane is +X (the rider's left); a single-sided arm carries it on the chain-side arm instead
	var slider_at := pivot.lerp(rear, 0.30)
	var slider := MeshInstance3D.new()
	slider.name = "ChainSlider"
	var slider_mesh := BoxMesh.new()
	slider_mesh.size = Vector3(0.14, 0.09, 0.70)
	slider.mesh = slider_mesh
	var slider_side := arm_side if single_sided else -1.0 # a pair keeps the chain slider on the world -X arm (the rider's right), as before
	slider.position = Vector3(slider_side * (rear_half + AXLE_SETBACK + AXLE_W * 0.5 * (arm_scale.x - 1.0)), slider_at.y + PIVOT_H * 0.42 * arm_scale.y + BOW_Y * pow(sin(PI * 0.30), 2.0), slider_at.z)
	slider.material_override = steel
	host.add_child(slider)

	# pivot tube through the frame
	var pivot_tube := MeshInstance3D.new()
	pivot_tube.name = "SwingarmPivot"
	var tube_mesh := CylinderMesh.new()
	tube_mesh.top_radius = PIVOT_H * 0.34
	tube_mesh.bottom_radius = PIVOT_H * 0.34
	tube_mesh.height = (frame_half_width - 0.06) * 2.0
	tube_mesh.radial_segments = 18
	pivot_tube.mesh = tube_mesh
	pivot_tube.position = pivot
	pivot_tube.rotation.z = PI * 0.5
	pivot_tube.material_override = steel
	host.add_child(pivot_tube)

	if single_sided:
		return # one cast arm carries the wheel: there is no second arm to tie it to, so no torsion box across the bike
	# the torsion box behind the shock: a box section, not a rod, because that is what resists the twist
	var brace_at := pivot.lerp(rear, BRACE_AT)
	var brace := MeshInstance3D.new()
	brace.name = "SwingarmBrace"
	var brace_mesh := BoxMesh.new()
	brace_mesh.size = Vector3((rear_half + AXLE_SETBACK) * 2.0, BRACE_H, BRACE_W)
	brace.mesh = brace_mesh
	brace.position = Vector3(0.0, brace_at.y - ELBOW_H * 0.1, brace_at.z)
	brace.material_override = dark
	host.add_child(brace)


# The banana arm: BANANA_STEPS stations along pivot -> elbow -> axle, each lifted by BOW_Y * sin(pi t) so the centreline arcs,
# with the section interpolated between the three station sizes. Returns [path, sections] for _swept_arm.
static func _banana(start: Vector3, elbow: Vector3, end: Vector3, arm_scale: Vector2) -> Array:
	# The pivot end sits inside the frame, so its width is capped: a full-width casting there would run through the subframe rail.
	var stations := [Vector2(PIVOT_W * minf(arm_scale.x, 1.25), PIVOT_H * arm_scale.y), Vector2(ELBOW_W, ELBOW_H) * arm_scale, Vector2(AXLE_W, AXLE_H) * arm_scale]
	var path := []
	var sections := []
	for i in BANANA_STEPS:
		var t := float(i) / float(BANANA_STEPS - 1)
		var p: Vector3
		var s: Vector2
		if t <= ELBOW_AT:
			var u := t / ELBOW_AT
			p = start.lerp(elbow, u)
			s = stations[0].lerp(stations[1], u)
		else:
			var u2 := (t - ELBOW_AT) / (1.0 - ELBOW_AT)
			p = elbow.lerp(end, u2)
			s = stations[1].lerp(stations[2], u2)
		p.y += BOW_Y * pow(sin(PI * t), 2.0) # squared: flat at the pivot, peak mid-arm, so the bow never lifts the arm into the frame
		path.append(p)
		sections.append(s)
	return [path, sections]


# Sweeps a tapered rectangular section along a polyline. Each ring is perpendicular to the path, so the arm bends like a
# real one instead of shearing along z, and the section is interpolated between the stations given.
static func _swept_arm(path: Array, sections: Array) -> ArrayMesh:
	var points := PackedVector3Array()
	for p in path:
		points.append(p)
	var rings := []
	for i in points.size():
		var tangent: Vector3
		if i == 0:
			tangent = (points[1] - points[0]).normalized()
		elif i == points.size() - 1:
			tangent = (points[i] - points[i - 1]).normalized()
		else:
			tangent = ((points[i + 1] - points[i]).normalized() + (points[i] - points[i - 1]).normalized()).normalized()
		var up := Vector3.UP - tangent * tangent.dot(Vector3.UP)
		up = up.normalized() if up.length() > 1e-4 else Vector3.FORWARD
		var side := tangent.cross(up).normalized()
		var w: float = sections[i].x
		var h: float = sections[i].y
		rings.append([
			points[i] - side * w * 0.5 - up * h * 0.5,
			points[i] + side * w * 0.5 - up * h * 0.5,
			points[i] + side * w * 0.5 + up * h * 0.5,
			points[i] - side * w * 0.5 + up * h * 0.5,
		])
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		for k in 4:
			var k2 := (k + 1) % 4
			_add_quad(verts, normals, indices, a[k], a[k2], b[k2], b[k])
	_add_quad(verts, normals, indices, rings[0][3], rings[0][2], rings[0][1], rings[0][0])
	var last: Array = rings[rings.size() - 1]
	_add_quad(verts, normals, indices, last[0], last[1], last[2], last[3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _add_quad(verts: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array,
		p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> void:
	var n := (p1 - p0).cross(p2 - p0).normalized()
	var base := verts.size()
	for p in [p0, p1, p2, p0, p2, p3]:
		verts.append(p)
		normals.append(n)
		indices.append(verts.size() - 1)
	base += 0
