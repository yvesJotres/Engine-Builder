class_name ExhaustClearance
extends RefCounted

# Does the exhaust pass through the bike? Every pipe is sampled along its centreline as a sphere of its own radius; the
# bike's frame members are capsules (every structural part is a cylinder), the engine and the tank are boxes (their
# bounding boxes) and the wheels are discs. A sample whose sphere overlaps one of those is a clip.
#
# It lives here rather than in a test so the diagnostic tool and the unit test measure the same thing: tools/diagnostics/
# exhaust_clearance.gd prints the numbers, tests/unit/model/pipe/exhaust_clearance_test.gd fails the build when they
# appear.
#
# Below the ports, test the full tube against the sump and the crankcase profile.
# The upper castings have oversized proxy boxes, so only flag a tube buried in one.

const SAMPLE_STEP := 0.04
const PORT_STUB := 0.30 # a primary starts on its own port, on the engine's surface; that stub is not a clip
const JOINT_REACH := 0.9
const MERGE_REACH := 2.5 # tubes joining one collector interpenetrate over this much of their run into it...
const MERGE_DEG := 25.0 # ...as long as they are still heading nearly the same way # pipes merging into one fitting overlap this close to it (90 mm)


# How the pipes meet each other, with no bike needed. joint_deg is the sharpest turn gas makes going from a feeder into the
# pipe it feeds, bend_deg the sharpest turn over 50 mm of any one pipe, and tangles the pairs that pass through each other.
static func flow_report(layout: ExhaustLayout, tolerance := 0.02) -> Dictionary:
	var out := {"joint_deg": 0.0, "joint_at": "-", "bend_deg": 0.0, "bend_at": "-", "tangles": []}
	for pipe in layout.pipes:
		for i in pipe.feeders if pipe.box.is_empty() else []: # a box silencer is a chamber: gas entering it opens out, it does not turn
			var feeder: ExhaustLayout.Pipe = layout.pipes[i]
			var turn := rad_to_deg(_run_in(feeder.pts, true).angle_to(_run_in(pipe.pts, false)))
			if turn > out.joint_deg:
				out.joint_deg = turn
				out.joint_at = "%s > %s" % [feeder.name, pipe.name]
		var samples := _resample(pipe.pts, 0.25)
		for i in range(1, samples.size() - 2):
			var turn := rad_to_deg((samples[i] - samples[i - 1]).angle_to(samples[i + 2] - samples[i + 1]))
			if turn > out.bend_deg:
				out.bend_deg = turn
				out.bend_at = pipe.name
	# every joint, and the pipes that belong to it
	var joints: Array[Dictionary] = []
	for p in layout.pipes.size():
		if not layout.pipes[p].feeders.is_empty():
			var members: Array = [p]
			members.append_array(layout.pipes[p].feeders)
			joints.append({"at": layout.pipes[p].pts[0], "members": members})
	var samples: Array[PackedVector3Array] = []
	for pipe in layout.pipes:
		samples.append(_resample(pipe.pts, 0.08))
	for a in layout.pipes.size():
		for b in range(a + 1, layout.pipes.size()):
			var shared: Array[Vector3] = []
			for joint in joints:
				if a in joint.members and b in joint.members:
					shared.append(joint.at)
			var reach: float = layout.pipes[a].radii[0] + layout.pipes[b].radii[0]
			# parts in one line (canister and its outlet) are nested by design
			if (a in layout.pipes[b].feeders or b in layout.pipes[a].feeders) and (layout.pipes[a].kind == "muffler" or layout.pipes[b].kind == "muffler"):
				continue
			if not (layout.pipes[a].box.is_empty() and layout.pipes[b].box.is_empty()):
				continue # not round: checked against the bike by its own section
			var worst := 0.0
			for i in samples[a].size():
				var p := samples[a][i]
				if shared.any(func(j): return p.distance_to(j) < maxf(JOINT_REACH, reach * 2.0)):
					continue
				var merging := shared.any(func(j): return p.distance_to(j) < MERGE_REACH)
				for k in samples[b].size():
					var gap := p.distance_to(samples[b][k])
					if reach - gap <= worst:
						continue
					if merging and rad_to_deg(_tangent(samples[a], i).angle_to(_tangent(samples[b], k))) < MERGE_DEG:
						continue
					worst = reach - gap
			if worst > tolerance:
				out.tangles.append("%s x %s %.0f mm" % [layout.pipes[a].name, layout.pipes[b].name, worst * 100.0])
	return out


static func _tangent(pts: PackedVector3Array, i: int) -> Vector3:
	return (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()


# The direction of travel over the last (or first) 30 mm of a pipe.
static func _run_in(pts: PackedVector3Array, at_end: bool) -> Vector3:
	var n := pts.size()
	var i := n - 1 if at_end else 0
	var step := -1 if at_end else 1
	var j := i + step
	while j + step >= 0 and j + step < n and pts[i].distance_to(pts[j]) < 0.3:
		j += step
	return (pts[i] - pts[j]).normalized() if at_end else (pts[j] - pts[i]).normalized()


static func _resample(pts: PackedVector3Array, step: float) -> PackedVector3Array:
	var out := PackedVector3Array([pts[0]])
	var carry := 0.0
	for i in pts.size() - 1:
		var length := pts[i].distance_to(pts[i + 1])
		var at := step - carry
		while at <= length:
			out.append(pts[i].lerp(pts[i + 1], at / length))
			at += step
		carry = fmod(carry + length, step)
	if out[-1].distance_to(pts[-1]) > 0.01: # a near-duplicate end sample reads as the pipe reversing
		out.append(pts[-1])
	return out


# Returns {"worst": {obstacle: penetration_units}, "samples": count}. Empty "worst" means the exhaust is clear.
static func check(drivetrain: Node3D, engine: EngineModel, tank_bounds: AABB, layout: ExhaustLayout,
		tolerance := 0.02) -> Dictionary:
	var capsules := _capsules(drivetrain)
	var discs := _discs(drivetrain)
	# The eccentric weight sweeps a full circle around the shaft. Its
	# enclosing cylinder is independent of the current crank angle.
	var weight := engine._balancer.get_node_or_null("BalancerWeight") as MeshInstance3D
	if weight != null:
		var shape := weight.mesh as CylinderMesh
		discs.append({"name": "counterbalancer", "centre": engine._balancer.global_position,
			"outer": weight.position.length() + shape.top_radius, "half_width": shape.height * 0.5})
	var engine_boxes := _engine_boxes(engine)
	var worst := {}
	var hits := 0
	for pipe in layout.pipes:
		var pts: PackedVector3Array = pipe.pts
		var radii: PackedFloat32Array = pipe.outer_radii()
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			if pipe.oval != 1.0 or not pipe.box.is_empty():
				# The low chamber has flat ends and oval sections. Test its
				# enclosing box per section, without spherical end caps.
				var outer := maxf(radii[i], radii[i + 1])
				var half := Vector3(outer * pipe.oval, maxf(outer / pipe.oval, maxf(radii[0], radii[-1])),
					absf(a.z - b.z) * 0.5)
				if not pipe.box.is_empty():
					half.x = maxf(pipe.box[i].x, pipe.box[i + 1].x)
					half.y = maxf(pipe.box[i].y, pipe.box[i + 1].y)
				var box := AABB((a + b) * 0.5 - half, 2.0 * half)
				for cap in capsules:
					var count := maxi(1, ceili(cap.a.distance_to(cap.b) / SAMPLE_STEP))
					for k in count + 1:
						var pen: float = cap.radius - _box_signed_distance(cap.a.lerp(cap.b, float(k) / count), box)
						if pen > tolerance:
							hits += 1
							_note(worst, "%s -> %s" % [pipe.name, cap.name], pen)
				for disc in discs:
					var delta: Vector3 = (disc.centre - box.get_center()).abs() - half
					var radial := Vector2(maxf(delta.y, 0.0), maxf(delta.z, 0.0)).length()
					var pen := minf(disc.half_width - delta.x, disc.outer - radial)
					if pen > tolerance:
						hits += 1
						_note(worst, "%s -> %s" % [pipe.name, disc.name], pen)
				for part in engine_boxes:
					var bounds: AABB = part.inverse.affine_inverse() * part.bounds
					if part.has("casting_bounds"):
						bounds = part.casting_bounds
					if bounds.intersects(box):
						var overlap := bounds.intersection(box).size
						var pen := minf(overlap.x, minf(overlap.y, overlap.z))
						if pen > tolerance:
							hits += 1
							_note(worst, "%s -> engine" % pipe.name, pen)
				continue
			var steps := maxi(1, ceili(a.distance_to(b) / SAMPLE_STEP))
			for s in steps + 1:
				var t := float(s) / steps
				var p := a.lerp(b, t)
				var radius := lerpf(radii[i], radii[i + 1], t)
				var at_port: bool = pipe.kind == "primary" and p.distance_to(pts[0]) < PORT_STUB
				for cap in capsules:
					var d := _point_segment(p, cap["a"], cap["b"])
					var pen: float = radius + float(cap["radius"]) - d
					if pen > tolerance:
						hits += 1
						_note(worst, "%s -> %s" % [pipe.name, cap["name"]], pen)
				if not at_port:
					var engine_pen := _engine_penetration(p, radius, engine_boxes)
					if engine_pen > tolerance:
						hits += 1
						_note(worst, "%s -> engine" % pipe.name, engine_pen)
					if tank_bounds.size != Vector3.ZERO:
						var pen := -_box_signed_distance(p, tank_bounds) - radius
						if pen > tolerance:
							hits += 1
							_note(worst, "%s -> tank" % pipe.name, pen)
				for disc in discs:
					var dx: float = absf(p.x - disc["centre"].x)
					var radial: float = Vector2(p.y - disc["centre"].y, p.z - disc["centre"].z).length()
					var out: float = maxf(0.0, radial - float(disc["outer"]))
					var side: float = maxf(0.0, dx - float(disc["half_width"]))
					var pen: float = radius - Vector2(out, side).length()
					if pen > tolerance:
						hits += 1
						_note(worst, "%s -> %s" % [pipe.name, disc["name"]], pen)
	return {"worst": worst, "samples": hits}


static func _engine_boxes(engine: EngineModel) -> Array:
	var out := []
	var parts: Array[Node3D] = []
	parts.append_array(engine._covers)
	parts.append_array(engine._two_stroke_exterior)
	for part in parts:
		var node: Node3D = part.get_node_or_null("Casting") if part is CSGCombiner3D else part
		if node is MeshInstance3D:
			var box := {"inverse": node.global_transform.affine_inverse(), "bounds": node.get_aabb(),
				"lower": node.name == "OilPan" or node.name == "CrankcaseCover" or node.has_meta("traced")}
			if node.name == "CrankcaseCover" or node.has_meta("traced"):
				box.casting_bounds = EngineModel.casting_bounds(node.mesh, node.global_transform)
				var outline := PackedVector2Array()
				for v in node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
					outline.append(Vector2(v.y, v.z))
				box.profile = Geometry2D.convex_hull(outline)
			out.append(box)
		elif node is CSGBox3D:
			out.append({"inverse": node.global_transform.affine_inverse(), "bounds": AABB(-node.size * 0.5, node.size)})
		elif node is CSGCylinder3D:
			var size := Vector3(node.radius * 2.0, node.height, node.radius * 2.0)
			out.append({"inverse": node.global_transform.affine_inverse(), "bounds": AABB(-size * 0.5, size)})
	return out


static func _engine_penetration(point: Vector3, radius: float, boxes: Array) -> float:
	var deepest := 0.0
	for box in boxes:
		var local: Vector3 = box.inverse * point
		var distance := _box_signed_distance(local, box.bounds)
		if distance >= radius:
			continue
		if box.has("profile"):
			var yz := Vector2(local.y, local.z)
			var hull: PackedVector2Array = box.profile
			var radial := INF
			for i in hull.size() - 1:
				var closest := Geometry2D.get_closest_point_to_segment(yz, hull[i], hull[i + 1])
				radial = minf(radial, yz.distance_to(closest))
			if Geometry2D.is_point_in_polygon(yz, hull):
				radial = -radial
			var bounds: AABB = box.bounds
			var axial := absf(local.x - bounds.get_center().x) - bounds.size.x * 0.5
			distance = Vector2(maxf(0.0, radial), maxf(0.0, axial)).length() + minf(0.0, maxf(radial, axial))
		deepest = maxf(deepest, (radius if box.get("lower", false) else -radius) - distance)
	return deepest


# Every cylinder on the bike, as a capsule: the frame rails, the fork, the swingarm, the axles, the hoses.
static func _capsules(drivetrain: Node3D) -> Array:
	var out := []
	for node in drivetrain.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if not (mi.mesh is CylinderMesh):
			continue
		var shape := mi.mesh as CylinderMesh
		var axis: Vector3 = (mi.global_transform.basis * Vector3.UP).normalized()
		var half: float = shape.height * 0.5
		out.append({"name": str(mi.name), "a": mi.global_position - axis * half,
			"b": mi.global_position + axis * half, "radius": shape.top_radius})
	return out


# The two wheels as discs: a tyre is a torus on the x axis, so what matters is its outer radius and how wide it is.
static func _discs(drivetrain: Node3D) -> Array:
	var out := []
	for wheel in [drivetrain.get("_front_wheel"), drivetrain.get("_wheel_pivot")]:
		if wheel == null or not (wheel is Node3D):
			continue
		var tyre := (wheel as Node3D).get_node_or_null("Tyre") as Node3D
		if tyre == null or not tyre.has_meta("tyre_radius"):
			continue
		# a revolved tyre carries its own size: the mesh type is no longer the marker, the meta is
		out.append({"name": "tyre:" + str((wheel as Node3D).name), "centre": tyre.global_position,
			"outer": float(tyre.get_meta("tyre_radius")), "half_width": float(tyre.get_meta("tyre_width")) * 0.5})
	return out


static func _note(worst: Dictionary, key: String, pen: float) -> void:
	if not worst.has(key) or pen > worst[key]:
		worst[key] = pen


static func _point_segment(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var denom := ab.dot(ab)
	if denom < 1e-12:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / denom, 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _box_signed_distance(p: Vector3, box: AABB) -> float:
	var centre := box.get_center()
	var half := box.size * 0.5
	var q := Vector3(absf(p.x - centre.x) - half.x, absf(p.y - centre.y) - half.y, absf(p.z - centre.z) - half.z)
	var outside := Vector3(maxf(q.x, 0.0), maxf(q.y, 0.0), maxf(q.z, 0.0)).length()
	var inside: float = minf(maxf(q.x, maxf(q.y, q.z)), 0.0)
	return outside + inside
