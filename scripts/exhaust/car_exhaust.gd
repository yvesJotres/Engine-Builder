class_name CarExhaust
extends RefCounted

# A car's exhaust. The bike's route ends at a muffler beside the rear tyre; a car's runs under the floor to the rear. It is routed in
# the car's own frame (forward +z, up +y), one chain per bank (or one chain for an inline engine), then moved into the scene with
# the car's transform. Each chain: a primary from every port, out and down into a lane of its own, rearward along the floor, a
# collector, a catalytic converter, a mid pipe and a muffler with its tailpipe at the rear of the car. A bank of more than four
# cylinders merges as two equal halves first (secondary pipes): an inline six is its front three and its rear three.
# Layout from photos of real systems: docs/exhaust_references.md.
# The drawn layout is the one the sound uses, so a car's route changes its sound. Sizes are the bike's, with the muffler scaled up
# (a car's silencer holds several times a bike's volume; the factors are estimates).

const MUFFLER_R_SCALE := 1.5
const MUFFLER_LEN_SCALE := 1.3
const GROUP := 4 # primaries per collector
const LANE_GAP := 0.08 # 8 mm between neighbouring runners
const MERGE := 2.8 # run length per unit of sideways move into a merge: about 20 degrees
const CENTRE_OUTLET_WIDTH_FRACTION := 0.07 # 992 GT3 RS launch photo, outlet spacing / rear body width


# The front wheel on a chain's side, empty when the car has none. A forward engine's front-most exhaust port can lie inside the
# front tyre's length; that primary must stay inboard of the whole wheel assembly until it is behind the tyre.
static func _front_wheel(car: CarModel, side: int) -> Dictionary:
	for info in car._wheel_info:
		if info.front and info.side == side:
			return info
	return {}


# A W's two narrow rows share one head, and all four exhaust ports leave one face in a single row (Veyron manifold,
# docs/exhaust_references.md). The engine model puts each pair's ports one above the other, the inner row's inside the
# head, so both move to the outer row's face, a quarter of the station pitch either side along the crank.
static func _to_head_face(ports: Array[Vector3], directions: Array[Vector3]) -> void:
	var pitch := INF
	for i in range(4, ports.size(), 4):
		pitch = minf(pitch, ports[i].distance_to(ports[i - 4]))
	if pitch == INF: # a single station: no spacing to take from the engine
		return
	for i in range(0, ports.size() - 1, 2):
		var inner := i + 1 if (ports[i + 1] - ports[i]).dot(directions[i]) < 0.0 else i
		var outer := i + 1 if inner == i else i
		var along := directions[outer].cross(directions[inner]).normalized()
		along *= signf(along[along.abs().max_axis_index()]) # the same way for both banks
		var face := ports[outer]
		ports[outer] = face - along * pitch * 0.25
		ports[inner] = face + along * pitch * 0.25
		directions[inner] = directions[outer]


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
	var part := ExhaustLayout.LIBRARY.component("muffler_style", spec.muffler_style)
	var style := ExhaustLayout.LIBRARY.model("muffler_style", spec.muffler_style)
	if part.is_empty() or style == "r1m":
		style = "stock"
		part = ExhaustLayout.LIBRARY.component("muffler_style", style)
	var muffler_r := float(part.get("radius_mm", 55.0)) * Units.MM_TO_SCENE * (1.0 if style == "none" else MUFFLER_R_SCALE)
	var muffler_len := float(part.get("length_mm", 380.0)) * Units.MM_TO_SCENE * MUFFLER_LEN_SCALE
	var back := Vector3(0.0, 0.0, -1.0)
	if spec.collector_mm > 0.0:
		collector_r = spec.collector_mm * 0.005
	if spec.muffler_diameter_mm > 0.0:
		muffler_r = spec.muffler_diameter_mm * 0.005
	if spec.muffler_length_mm > 0.0:
		muffler_len = spec.muffler_length_mm * Units.MM_TO_SCENE
	var cat_len := spec.catalyst_length_mm * Units.MM_TO_SCENE if spec.catalyst_length_mm > 0.0 else 1.55

	# the ports in the car's frame, grouped by side
	var local: Array[Vector3] = []
	var local_dir: Array[Vector3] = []
	for i in ports.size():
		local.append(inv * ports[i])
		local_dir.append(inv.basis * directions[i] if i < directions.size() and directions[i].length_squared() > 0.5 else Vector3.ZERO)
	if spec.layout == "W":
		_to_head_face(local, local_dir)
	var sides := {}
	for i in ports.size():
		var s := -1 if local[i].x < -0.3 else 1
		if not sides.has(s):
			sides[s] = []
		sides[s].append(i)
	var chains: Array[Array] = []
	for s in sides.keys():
		chains.append([s, sides[s]])

	var pipes_out := layout.pipes
	var rear_body_z := (car.front_axle.z + car.rear_axle.z - spec.vehicle_length_mm * Units.MM_TO_SCENE) * 0.5
	var central_rear_pair := spec.engine_position == "rear" and spec.layout == "boxer" and chains.size() == 2
	for chain in chains:
		var s: int = chain[0]
		# A primary whose port is inside the front tyre's length is kept inboard of the wheel assembly until behind it.
		var front_wheel := _front_wheel(car, s)
		var front_safe_x := 0.0
		var front_clear_z := -INF
		var front_detour_x := 0.0
		var front_detour_ok := false
		if not front_wheel.is_empty():
			var front_inboard_x: float = front_wheel.centre.x - s * maxf(front_wheel.width * 0.5, CarDrivetrain.DISC_IN + CarDrivetrain.UPRIGHT_IN)
			front_safe_x = front_inboard_x - s * (radius + 0.25)
			front_clear_z = front_wheel.centre.z - front_wheel.radius - 0.5
			var detour_mag: float = minf(lane, absf(front_safe_x))
			if detour_mag > car.drivetrain.shaft_x + radius + 0.2:
				front_detour_x = s * detour_mag
				front_detour_ok = true
		var idx: Array = chain[1].duplicate()
		# rear-most first and innermost: a runner from further forward passes outboard of every drop behind it
		idx.sort_custom(func(a, b): return local[a].z < local[b].z if not is_equal_approx(local[a].z, local[b].z) else local[a].y < local[b].y)
		var rear_z: float = local[idx[0]].z
		var chunks: Array = []
		var size := ceili(float(idx.size()) / ceili(float(idx.size()) / GROUP))
		var k := 0
		while k < idx.size():
			chunks.append(idx.slice(k, k + size))
			k += size
		var pitch := 2.0 * radius + LANE_GAP * (1.5 if spec.layout == "W" else 1.0) # W16: 2.0 pushed primaries 6, 7 into the secondary
		var bend := maxf(3.0 * radius, 0.6)
		var bank_lane := lane
		var runner_y := low_y
		if central_rear_pair:
			# The rear-engine runners start beside the rear wheels. Budget the whole
			# bank's width before assigning lanes, and pass above the mount rail.
			var tyre_inside := (spec.rear_track_mm - spec.rear_tire_width_mm) * 0.5 * Units.MM_TO_SCENE
			bank_lane = minf(bank_lane, tyre_inside - radius - LANE_GAP - pitch * (idx.size() - 1))
			var rail := car.drivetrain.get_node_or_null("CradleRail" + CarDrivetrain._driver_tag(s)) as MeshInstance3D
			if rail != null:
				var bounds := rail.transform * rail.get_aabb()
				runner_y = maxf(runner_y, bounds.end.y + radius + LANE_GAP)
		# the run back past the rear axle stays inboard of the tyre's inner face, however many lanes the bank has
		var inboard := (spec.rear_track_mm - spec.rear_tire_width_mm) * 0.5 * Units.MM_TO_SCENE - maxf(muffler_r, ExhaustLayout.CAT_R) - 2.0 * LANE_GAP
		var mid_x: float = s * minf(bank_lane + 0.5 * pitch * (idx.size() - 1), inboard)
		var meet_z := rear_z - 1.2 - MERGE * 0.5 * pitch * (size - 1)
		var merge_z := meet_z - (MERGE * 0.5 * pitch * (idx.size() - size) if chunks.size() > 1 else 0.0)
		merge_z -= spec.collector_back_mm * Units.MM_TO_SCENE
		var secondaries: Array[int] = []
		var slot := 0
		for ci in chunks.size():
			var chunk: Array = chunks[ci]
			var meet_x: float = s * (bank_lane + pitch * (slot + 0.5 * (chunk.size() - 1))) if chunks.size() > 1 else mid_x
			var meet := Vector3(meet_x, runner_y, meet_z if chunks.size() > 1 else merge_z)
			# a half whose lanes end outboard of a rear tyre merges further forward, to be back inboard before the tyre starts
			var limit := (spec.rear_track_mm - spec.rear_tire_width_mm) * 0.5 * Units.MM_TO_SCENE - secondary_r - 2.0 * LANE_GAP
			var tyre_front := car.rear_axle.z + spec.wheel_radius_m * ExhaustLayout.M + 0.1
			# only when the merge is behind the tyre's front: with the merge ahead of it, going back there first would be a U-turn
			var outboard := chunks.size() > 1 and absf(meet_x) > limit and merge_z < tyre_front + 1.0
			if outboard:
				meet.z = maxf(meet.z, tyre_front + 1.4 * (absf(meet_x) - limit)) # about 35 degrees inward
			# where the lanes turn in: the same station for the whole half, and behind its rear-most port so none runs forward first
			var turn_z := meet.z + 0.3 + MERGE * 0.5 * pitch * (chunk.size() - 1)
			for pi in chunk:
				turn_z = minf(turn_z, local[pi].z - 0.4)
			turn_z = maxf(turn_z, meet.z + 0.6)
			var feeders: Array[int] = []
			for j in chunk.size():
				var pi: int = chunk[j]
				var p := local[pi]
				var lane_x := s * (bank_lane + pitch * (slot + j))
				var out := local_dir[pi].normalized() if local_dir[pi] != Vector3.ZERO else Vector3(s, -0.3, 0.0).normalized()
				var stub := 0.45
				if central_rear_pair and out.y < -0.1:
					stub = clampf((p.y - runner_y) / -out.y, 0.12, stub)
				var way: Array = [
					p,
					p + out * 0.08,
					p + out * stub,
					Vector3(lane_x, runner_y, p.z), # down in its own port's plane, so it misses the next drop
					Vector3(lane_x, runner_y, turn_z),
					meet,
				]
				var detour := front_detour_ok and absf(lane_x) > absf(front_safe_x) and p.z > front_clear_z and turn_z < front_clear_z - 0.05
				if detour:
					# Preserve lateral order in the bypass. Reusing one lane crowds
					# the two forward runners together where they turn behind the tyre.
					var lanes_ahead := idx.size() - slot - j - 1
					var bypass_x := s * maxf(absf(front_detour_x), absf(front_safe_x) - pitch * lanes_ahead)
					var bypass_end := maxf(turn_z + 0.05, front_clear_z - (pitch + bend) * lanes_ahead)
					var bypass_y := low_y + 2.0 * pitch
					way = [
						p,
						p + out * 0.08,
						p + out * 0.45,
						Vector3(bypass_x, bypass_y, p.z),
						Vector3(bypass_x, bypass_y, bypass_end),
						Vector3(lane_x, bypass_y, bypass_end),
						Vector3(lane_x, low_y, maxf(turn_z + 0.05, bypass_end - bend)),
						Vector3(lane_x, low_y, turn_z),
						meet,
					]
				var pipe := ExhaustLayout._pipe("primary %d" % (pi + 1), "primary", _to_scene(ExhaustLayout._route(way, bend), xf), radius)
				pipe.cyl = pi
				feeders.append(pipes_out.size())
				pipes_out.append(pipe)
			slot += chunk.size()
			if chunks.size() > 1:
				# this half's collector pipe, running rearward into the bank's merge point
				var sec_way: Array = [meet, meet + back * 0.5, Vector3(mid_x, runner_y, merge_z)]
				if outboard:
					# both halves are back inboard before the tyre; the outer half passes over the inner one
					sec_way = [meet, meet + back * 0.2, Vector3(s * limit, runner_y + 3.0 * ci * (secondary_r + LANE_GAP), tyre_front), Vector3(mid_x, runner_y, merge_z)]
				var sec := ExhaustLayout._pipe("secondary %d" % (ci + 1), "secondary", _to_scene(ExhaustLayout._route(sec_way, bend), xf), secondary_r)
				sec.feeders = feeders
				secondaries.append(pipes_out.size())
				pipes_out.append(sec)
			else:
				secondaries = feeders
		var c0 := Vector3(mid_x, runner_y, merge_z)
		var cat_start := c0 + back * 0.7
		var collector := ExhaustLayout._pipe("collector", "collector", _to_scene(PackedVector3Array([c0, cat_start]), xf), collector_r)
		collector.feeders = secondaries
		var collector_index := pipes_out.size()
		pipes_out.append(collector)
		var cat_end := cat_start + back * cat_len
		var mid_feeder := collector_index
		var mid_way: Array = [cat_end]
		if spec.catalytic_converter:
			var cat := ExhaustLayout._axial("catalyst", "catalyst", cat_start, back, [0.0, 0.25 * cat_len / 1.55, 0.3 * cat_len / 1.55, 1.25 * cat_len / 1.55, 1.3 * cat_len / 1.55, cat_len],
					[collector_r, ExhaustLayout.CAT_R, ExhaustLayout.CAT_R, ExhaustLayout.CAT_R, ExhaustLayout.CAT_R, collector_r])
			cat.loss = ExhaustLayout.CAT_LOSS
			cat.channel_m = ExhaustLayout.CAT_CHANNEL_M
			cat.feeders = [collector_index]
			cat.pts = _to_scene(cat.pts, xf)
			mid_feeder = pipes_out.size()
			pipes_out.append(cat)
		else:
			mid_way = [cat_start, cat_end] # deleted: the mid pipe runs straight on over the same distance
		var outlet_radius := ExhaustLayout.tail_radius(spec)
		var tip_x := maxf(outlet_radius + LANE_GAP, spec.vehicle_width_mm * Units.MM_TO_SCENE * CENTRE_OUTLET_WIDTH_FRACTION * 0.5)
		var tip_bend := 2.0 * outlet_radius
		var can_y := maxf(low_y, ground_y + ExhaustLayout.GROUND_CLEARANCE + muffler_r)
		var dir := back
		var axial_length := maxf(muffler_len, 0.9) # The end profiles require two 0.42-unit transitions.
		var tail_reach := ExhaustLayout.TAIL_LEN if style not in ExhaustLayout.CANLESS else 0.08
		var m0 := Vector3(mid_x, can_y, rear_body_z + axial_length + tail_reach)
		var exit_room := tip_x + tip_bend
		var central := central_rear_pair and absf(mid_x) > exit_room + 0.9
		if central:
			# Package the two bank silencers crosswise and turn the outlets rearward
			# between them. Use the tube and shell envelopes to space the ends.
			dir = Vector3(-s, 0.0, 0.0)
			var bend_room := maxf(muffler_r, outlet_radius * 2.0)
			m0.z = rear_body_z + bend_room + ExhaustLayout.TAIL_LEN
		else:
			# Fit the can between the catalyst and the rear of the body.
			axial_length = clampf(cat_end.z - 1.2 - rear_body_z - tail_reach, 0.9, axial_length)
			m0.z = rear_body_z + axial_length + tail_reach
		m0.z = minf(m0.z, cat_end.z - 1.2)
		var run := minf(1.5, (cat_end.z - m0.z) * 0.4)
		if central:
			run = minf(run, (absf(mid_x) - exit_room - 0.9) * 0.5)
			m0 += dir * run
			axial_length = minf(axial_length, absf(m0.x) - exit_room)
		var mid_approach := m0 - dir * run
		var mid := ExhaustLayout._pipe("mid pipe", "mid", _to_scene(ExhaustLayout._route(
				mid_way + [cat_end + back * run, mid_approach, m0], 2.0), xf), collector_r)
		mid.feeders = [mid_feeder]
		var mid_index := pipes_out.size()
		pipes_out.append(mid)
		var can := ExhaustLayout._can_and_tail(style, m0, dir, collector_r, muffler_r, axial_length, outlet_radius)
		if central:
			var tail := can[1]
			var mouth := can[0].pts[-1]
			var exit := Vector3(s * tip_x, mouth.y, rear_body_z)
			var drop := mouth.z - exit.z
			var curve := PackedVector3Array([tail.pts[0], mouth])
			for i in range(1, 13):
				curve.append(mouth.bezier_interpolate(mouth + dir * minf(absf(mouth.x - exit.x), tip_bend), exit - back * drop * 0.45, exit, i / 12.0))
			tail.pts = curve
			tail.radii.resize(curve.size())
			tail.radii.fill(minf(outlet_radius, muffler_r * 0.9))
		var feeder := mid_index
		for piece in can:
			piece.feeders = [feeder]
			piece.pts = _to_scene(piece.pts, xf)
			feeder = pipes_out.size()
			pipes_out.append(piece)
	if spec.db_killer and style != "none":
		ExhaustLayout._fit_db_killer(layout, spec)
	return layout


static func _to_scene(points: PackedVector3Array, xf: Transform3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(points.size())
	for i in points.size():
		out[i] = xf * points[i]
	return out
