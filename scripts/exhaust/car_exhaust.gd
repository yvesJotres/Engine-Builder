class_name CarExhaust
extends RefCounted

# A car's exhaust. The bike's route ends at a muffler beside the rear tyre; a car's runs under the floor to the rear. It is routed in
# the car's own frame (forward +z, up +y), one chain per bank (or one chain for an inline engine), then moved into the scene with
# the car's transform. Each chain: a primary from every port, down outside the engine cradle and rearward along the floor, a collector,
# a catalytic converter, a mid pipe and a muffler with its tailpipe behind the rear axle. A bank of more than four cylinders merges
# in groups of four first (secondary pipes), as the bike's 4-2-1 does.
# The drawn layout is the one the sound uses, so a car's route changes its sound. Sizes are the bike's, with the muffler scaled up
# (a car's silencer holds several times a bike's volume; the factors are estimates).

const MUFFLER_R_SCALE := 1.5
const MUFFLER_LEN_SCALE := 1.3
const GROUP := 4 # primaries per collector


static func build(spec: EngineSpec, ports: Array[Vector3], directions: Array[Vector3], car: CarModel) -> ExhaustLayout:
	var layout := ExhaustLayout.new()
	var xf: Transform3D = car.global_transform if car.is_inside_tree() else car.transform
	var inv := xf.affine_inverse()
	var ground_y := car.rear_axle.y - spec.wheel_radius_m * ExhaustLayout.M
	var low_y := ground_y + ExhaustLayout.GROUND_CLEARANCE + ExhaustLayout.CAT_R
	var lane := (car.drivetrain.shaft_x + 1.1) if car.drivetrain != null else 4.0 # outboard of the front shaft and its joints (radius 0.65)
	var radius := spec.header_primary_mm * 0.005 if spec.header_primary_mm > 0.0 else ExhaustLayout.PRIMARY_R
	var secondary_r := clampf(radius * (ExhaustLayout.SECONDARY_R / ExhaustLayout.PRIMARY_R), 0.09, 0.30)
	var collector_r := clampf(radius * (ExhaustLayout.COLLECTOR_R / ExhaustLayout.PRIMARY_R), 0.10, 0.32)
	var muffler_r := ExhaustLayout.MUFFLER_R * MUFFLER_R_SCALE
	var muffler_len := ExhaustLayout.MUFFLER_LEN * MUFFLER_LEN_SCALE
	var back := Vector3(0.0, 0.0, -1.0)

	# the ports in the car's frame, grouped by side
	var local: Array[Vector3] = []
	var local_dir: Array[Vector3] = []
	for i in ports.size():
		local.append(inv * ports[i])
		local_dir.append(inv.basis * directions[i] if i < directions.size() and directions[i].length_squared() > 0.5 else Vector3.ZERO)
	var sides := {}
	for i in ports.size():
		var s := -1 if local[i].x < -0.3 else 1
		if not sides.has(s):
			sides[s] = []
		sides[s].append(i)
	var chains: Array[Array] = []
	for s in sides.keys():
		chains.append([s, sides[s]])

	var pipes_out: Array[ExhaustLayout.Pipe] = []
	for chain in chains:
		var s: int = chain[0]
		var idx: Array = chain[1].duplicate()
		idx.sort_custom(func(a, b): return local[a].z < local[b].z) # rear-most first
		var rear_z: float = local[idx[0]].z
		var chunks: Array = []
		var k := 0
		while k < idx.size():
			chunks.append(idx.slice(k, k + GROUP))
			k += GROUP
		var merge_z := rear_z - 1.2
		var secondaries: Array[int] = []
		for ci in chunks.size():
			var chunk: Array = chunks[ci]
			var chunk_rear: float = local[chunk[0]].z
			var meet := Vector3(s * lane, low_y, chunk_rear - 1.0)
			var feeders: Array[int] = []
			for j in chunk.size():
				var pi: int = chunk[j]
				var p := local[pi]
				var lane_x := s * (lane + 0.5 * j)
				var out := local_dir[pi].normalized() if local_dir[pi] != Vector3.ZERO else Vector3(s, -0.3, 0.0).normalized()
				var ctrl := [
					p,
					p + out * 0.3,
					Vector3(lane_x, p.y - 0.6, p.z),
					Vector3(lane_x, low_y + 0.1, p.z - 0.4),
					Vector3(lane_x, low_y, meet.z + 0.8),
					meet,
				]
				var pipe := ExhaustLayout._pipe("primary %d" % (pi + 1), "primary", _to_scene(ExhaustLayout._spline(ctrl), xf), radius)
				pipe.cyl = pi
				feeders.append(pipes_out.size())
				pipes_out.append(pipe)
			if chunks.size() > 1:
				# this chunk's own collector pipe, running rearward to the bank's merge point
				var sec := ExhaustLayout._pipe("secondary %d" % (ci + 1), "secondary", _to_scene(PackedVector3Array([meet, Vector3(s * lane, low_y, merge_z)]), xf), secondary_r)
				sec.feeders = feeders
				secondaries.append(pipes_out.size())
				pipes_out.append(sec)
			else:
				secondaries = feeders
		var c0 := Vector3(s * lane, low_y, merge_z)
		var collector := ExhaustLayout._pipe("collector", "collector", _to_scene(PackedVector3Array([c0, c0 + back * 0.7]), xf), collector_r)
		collector.feeders = secondaries
		var collector_index := pipes_out.size()
		pipes_out.append(collector)
		var cat_start := c0 + back * 0.7
		var cat := ExhaustLayout._axial("catalyst", "catalyst", cat_start, back, [0.0, 0.25, 0.3, 1.25, 1.3, 1.55],
				[collector_r, ExhaustLayout.CAT_R, ExhaustLayout.CAT_R, ExhaustLayout.CAT_R, ExhaustLayout.CAT_R, collector_r])
		cat.loss = ExhaustLayout.CAT_LOSS
		cat.feeders = [collector_index]
		var cat_end := cat_start + back * 1.55
		cat.pts = _to_scene(cat.pts, xf)
		var cat_index := pipes_out.size()
		pipes_out.append(cat)
		# the muffler sits behind the rear axle, rising a little toward the back
		var dir := Vector3(0.0, ExhaustLayout.MUFFLER_RISE, -1.0).normalized()
		var m0 := Vector3(s * lane, low_y + 0.3, minf(car.rear_axle.z - 2.5, cat_end.z - 1.2))
		var mid := ExhaustLayout._pipe("mid pipe", "mid", _to_scene(ExhaustLayout._spline([
			cat_end,
			cat_end + back * 0.3,
			Vector3(s * lane, low_y + 0.08, lerpf(cat_end.z, m0.z, 0.55)),
			m0 - dir * 0.5,
			m0,
		]), xf), collector_r)
		mid.feeders = [cat_index]
		var mid_index := pipes_out.size()
		pipes_out.append(mid)
		var muffler := ExhaustLayout._axial("muffler", "muffler", m0, dir, [0.0, 0.4, 0.42, muffler_len - 0.42, muffler_len - 0.4, muffler_len],
				[collector_r, muffler_r, muffler_r, muffler_r, muffler_r, ExhaustLayout.MUFFLER_OUTLET])
		muffler.loss = ExhaustLayout.MUFFLER_LOSS
		muffler.feeders = [mid_index]
		muffler.pts = _to_scene(muffler.pts, xf)
		var muffler_index := pipes_out.size()
		pipes_out.append(muffler)
		var tail := ExhaustLayout._axial("tailpipe", "tail", m0 + dir * (muffler_len - ExhaustLayout.TAIL_RECESS), dir,
				[0.0, ExhaustLayout.TAIL_RECESS + ExhaustLayout.TAIL_LEN], [ExhaustLayout.TAIL_R, ExhaustLayout.TAIL_R])
		tail.feeders = [muffler_index]
		tail.pts = _to_scene(tail.pts, xf)
		pipes_out.append(tail)
	# every feeder index was taken from the running list, so it already points into the finished layout
	for pipe in pipes_out:
		layout.pipes.append(pipe)
	return layout


static func _to_scene(points: PackedVector3Array, xf: Transform3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(points.size())
	for i in points.size():
		out[i] = xf * points[i]
	return out
