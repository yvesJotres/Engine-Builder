class_name ExhaustLayout
extends RefCounted

# The exhaust as a list of pipes routed through the scene. The drawing (Exhaust) and the sound (EngineSound) both read
# this, so the pipe you see is the pipe you hear: lengths and cross-sections come from the same path.
# Scene units: 1 unit = 10 cm. Pipes are listed upstream first, and the last one is the tailpipe, open to the air.
# Shapes and sizes are estimates for a small sport bike, not measured from a K45R exhaust.

const M := Units.M_TO_SCENE
const GROUND_CLEARANCE := 1.6 # 160 mm, the best-supported K45R figure (research notes)
const PRIMARY_R := 0.16 # 32 mm tube
const SECONDARY_R := 0.19
const COLLECTOR_R := 0.2 # 40 mm
const CAT_R := 0.32 # catalytic converter shell, 64 mm
const MUFFLER_R := 0.55 # canister, 110 mm
const MUFFLER_LEN := 3.8
# 56 mm outlet. The 34 mm the drawing used is a 600 cc part: a litre bike's tail is 50-60 mm, and backpressure scales with
# the square of the velocity, so the wrong diameter here was worth ~7x the backpressure (Backpressure reads this list).
const TAIL_R := 0.28
const TAIL_LEN := 0.45 # how far it stands proud of the can
const TAIL_RECESS := 0.25 # how far the outlet pipe reaches back inside the canister, so the mouth has depth
const MUFFLER_OUTLET := 0.42 # the end plate's opening, 84 mm, around the 56 mm outlet
const MUFFLER_RISE := 0.14 # canister climbs toward the back, per unit of length
const TYRE_HALF_WIDTH := 0.65 # fallback when the spec has no rear tyre width
const HUB_PROUD := 0.26 # axle nut, washer and adjuster block, outboard of the sidewall
# amplitude lost per metre travelled: friction and heat for bare pipe, much more through the catalyst and the packed muffler
const BARE_LOSS := 0.25
const CAT_LOSS := 4.0
const MUFFLER_LOSS := 1.5


class Pipe:
	var name := ""
	var kind := "" # primary | secondary | collector | catalyst | mid | muffler | tail
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array() # scene units, one per point
	var cyl := -1 # primary only: the cylinder feeding it
	var feeders: Array[int] = [] # pipes that join at this pipe's upstream end
	var loss := BARE_LOSS # 1/m, amplitude loss along the pipe

	func length_m() -> float:
		var total := 0.0
		for i in pts.size() - 1:
			total += pts[i].distance_to(pts[i + 1])
		return total / M

	# Mean cross-section, weighted by length (a cone averages r1² + r1·r2 + r2²).
	func area_m2() -> float:
		var sum := 0.0
		var len_sum := 0.0
		for i in pts.size() - 1:
			var seg := pts[i].distance_to(pts[i + 1])
			var r1 := radii[i] / M
			var r2 := radii[i + 1] / M
			sum += seg * (r1 * r1 + r1 * r2 + r2 * r2) / 3.0
			len_sum += seg
		return PI * sum / maxf(len_sum, 1e-9)


var pipes: Array[Pipe] = []


# ports: exhaust port per cylinder in world space, facing forward. crank and axle: world positions of the crank and the
# rear axle. Without ports the layout is built for a standard engine position, which is enough for the sound alone.
static func build(spec: EngineSpec, ports: Array[Vector3] = [], crank := Vector3(0.0, 0.92, 0.0),
		ground_y := Ground.Y, axle := Vector3.ZERO, port_directions: Array[Vector3] = [], rear_axle_span := 0.0, car: CarModel = null) -> ExhaustLayout:
	var tyre_r := Drivetrain.tire_outer_radius()
	if axle == Vector3.ZERO:
		axle = Vector3(0.0, ground_y + tyre_r, -5.95)
	var n := spec.cylinders
	if ports.is_empty():
		var pitch := spec.bore_mm * Units.MM_TO_SCENE * EngineModel.PITCH_FACTOR
		for i in n:
			ports.append(Vector3(-(n - 1) * pitch * 0.5 + i * pitch, crank.y + 1.5, 0.55))
	# a car runs its own route under the floor (the bike's ends at a muffler beside the rear tyre)
	if car != null and car.drivetrain != null:
		return CarExhaust.build(spec, ports, port_directions, car)
	# a two-stroke has an expansion chamber per cylinder in place of the four-stroke headers, catalyst and muffler
	if spec.stroke_type == "two_stroke":
		var chambers := ExhaustLayout.new()
		var chamber_m := spec.expansion_chamber_length_m if spec.expansion_chamber else 0.6 # without a chamber, a plain tube
		for i in ports.size():
			ExpansionChamber.add_to(chambers, ports[i], i, chamber_m)
		return chambers
	var layout := ExhaustLayout.new()
	# Aftermarket canister proportions are illustrative, not OEM measurements.
	var muffler_len := MUFFLER_LEN
	var muffler_radius := MUFFLER_R
	if spec.muffler_style == "sport":
		muffler_len = 3.0
		muffler_radius = 0.46
	elif spec.muffler_style == "short":
		muffler_len = 1.9
		muffler_radius = 0.42
	var low_y := ground_y + GROUND_CLEARANCE + CAT_R # the pipes run under the engine, their lowest point at the ground clearance
	var centre_x := 0.0
	for p in ports:
		centre_x += p.x / n
	var sec_pairs := spec.header == "4-2-1" and n >= 3
	var long_primaries := spec.header != "stock"
	# the collector point: close under the engine for the stock manifold, further back for a long-primary header
	var collector := Vector3(centre_x - 0.35, low_y, crank.z + (-1.1 if sec_pairs else (-0.9 if long_primaries else 0.1)))
	# the pipe must be out beside the tyre before it reaches the tyre's front edge, so with little room (a long header
	# puts the collector far back) the whole run moves out to the side early
	# the canister has to clear the hub, not just the tyre: the axle nut and washer stand ~23 mm proud of the sidewall
	# on a real bike, so the can is placed outboard of them rather than outboard of the tyre.
	var rear_half := TYRE_HALF_WIDTH
	if spec.rear_tire_width_mm > 0.0:
		rear_half = spec.rear_tire_width_mm * 0.005 # mm width -> scene half width: w/2, and 1 mm = 0.01 units
	var hub_out := maxf(rear_half + HUB_PROUD, rear_axle_span + 0.1)
	var muffler_x := -(hub_out + MUFFLER_R + 0.12)
	var tyre_front_z := axle.z + sqrt(maxf(tyre_r * tyre_r - (low_y - axle.y) * (low_y - axle.y), 0.0))
	var run_back := (0.7 if n > 1 else 0.0) + 1.55
	if collector.z - run_back - (tyre_front_z + 0.3) < 1.2:
		collector.x = muffler_x * 0.8

	var groups: Array = [range(n)]
	if sec_pairs:
		groups = [range(ceili(n / 2.0)), range(ceili(n / 2.0), n)]

	# The primary is the spec's own figure - every preset in assets/engines has one, and tests/unit/exhaust/
	# header_size_test.gd keeps them plausible for their bore. The 32 mm tube is only the fallback for a spec with no
	# figure of its own, where the sim's generic exhaust model also assumes it.
	var radius := PRIMARY_R
	if spec.header_primary_mm > 0.0:
		radius = spec.header_primary_mm * 0.005 # mm DIAMETER to scene-unit radius: r = d/2, and 1 mm = 0.01 units
	elif not long_primaries:
		radius *= 0.92
	# everything downstream scales off the primary, or a small bike ends up with a litre bike's collector
	var secondary_r := clampf(radius * (SECONDARY_R / PRIMARY_R), 0.09, 0.30)
	var collector_r := clampf(radius * (COLLECTOR_R / PRIMARY_R), 0.10, 0.32)
	var group_ends: Array[Vector3] = []
	for g in groups:
		var gx := 0.0
		for idx in g:
			gx += ports[idx].x / g.size()
		# a group merges just ahead of the collector point when it is a pair, or at the collector point itself
		var merge := collector if groups.size() == 1 else Vector3(lerpf(gx, collector.x, 0.5), low_y + 0.1, crank.z - 0.5)
		group_ends.append(merge)
		for idx in g:
			var p: Vector3 = ports[idx]
			# which way the port faces: an upright engine's ports look forward, a V bank's look out of its own side.
			# Getting this wrong drives a rear bank's header straight back into its own cylinder head.
			var face_z := signf(p.z - crank.z)
			if absf(p.z - crank.z) < 0.4:
				face_z = 1.0
			# a banked header drops past the swingarm pivot, so it keeps its own width on the way down instead of
			# converging on the centreline the moment it leaves the port
			var out_x := 0.0
			var banked := absf(p.z - crank.z) >= 0.4
			var lane_x := INF # set for a rear-bank pipe, see below
			if banked:
				out_x = signf(p.x) * 0.18
			var ctrl := [
				p,
				# the pipe leaves the port tucked inboard: a forward bulge here walks into the front brake hose
				p + Vector3(-signf(p.x) * 0.12, -0.10, face_z * 0.30),
			]
			if idx < port_directions.size() and port_directions[idx].length_squared() > 0.5:
				ctrl[1] = p + port_directions[idx].normalized() * 0.30
			if banked and face_z < 0.0:
				# one lane per rear pipe of the group, side by side, so they do not pass through each other
				lane_x = merge.x + (1.0 if p.x >= merge.x else -1.0) * (CAT_R + radius + 0.1 + 2.2 * radius * g.find(idx))
				# a rear bank has to thread between the swingarm pivot tube, which runs right across the frame just
				# behind the engine, and the rear tyre: out behind the head, down past the pivot, then forward under
				# the engine to the collector
				ctrl.append(Vector3(lerpf(p.x, merge.x, 0.1) + out_x, p.y - 0.55, p.z - 0.95))
				ctrl.append(Vector3(lane_x, 0.55, p.z - 1.0))
				# the rear pipe has to come forward to a collector that is ahead of its port, so it runs in a lane beside
				# the collector and catalyst, not through them, and cuts in only once it is ahead of the collector's start
				ctrl.append(Vector3(lane_x, low_y, p.z + 0.6)) # at the pipe's own low height: higher, the run clips the gearbox case
			else:
				ctrl.append(Vector3(lerpf(p.x, merge.x, 0.1) + out_x, p.y - 0.85, p.z + face_z * 0.85))
				ctrl.append(Vector3(lerpf(p.x, merge.x, 0.35) + out_x * 0.6, low_y + 0.15, p.z + 0.6))
			ctrl.append(Vector3(lerpf(p.x, merge.x, 0.8) if lane_x == INF else lane_x, low_y, merge.z + 0.5))
			ctrl.append(merge)
			var points := _spline(ctrl)
			if idx < port_directions.size() and port_directions[idx].length_squared() > 0.5:
				points[1] = p + port_directions[idx].normalized() * points[1].distance_to(p)
			var pipe := _pipe("primary %d" % (idx + 1), "primary", points, radius)
			pipe.cyl = idx
			layout.pipes.append(pipe)

	var feed: Array[int] = []
	for i in layout.pipes.size():
		feed.append(i)
	if groups.size() > 1:
		var secondaries: Array[int] = []
		for gi in groups.size():
			var a: Vector3 = group_ends[gi]
			var secondary_mid := a.lerp(collector, 0.5) + Vector3(0.0, -0.03, 0.0)
			var pipe := _pipe("secondary %d" % (gi + 1), "secondary", _spline([a, secondary_mid, collector]), secondary_r)
			for i in layout.pipes.size():
				if layout.pipes[i].kind == "primary" and layout.pipes[i].pts[-1].is_equal_approx(a):
					pipe.feeders.append(i)
			secondaries.append(layout.pipes.size())
			layout.pipes.append(pipe)
		feed = secondaries

	var back := Vector3(0.0, 0.0, -1.0)
	var start := collector
	if n > 1:
		var pipe := _pipe("collector", "collector", PackedVector3Array([start, start + back * 0.7]), collector_r)
		pipe.feeders = feed
		layout.pipes.append(pipe)
		feed = [layout.pipes.size() - 1]
		start += back * 0.7

	# catalytic converter: a short fat canister in the line. An aftermarket full system leaves it out (catalytic_converter = false):
	# the mid pipe then runs straight on from the collector over the same distance, with no canister and none of its loss.
	var cat_end := start + back * 1.55
	var mid_feeders: Array[int] = []
	var mid_start: Array[Vector3] = [cat_end, cat_end + back * 0.3]
	if spec.catalytic_converter:
		var cat := _axial("catalyst", "catalyst", start, back, [0.0, 0.25, 0.3, 1.25, 1.3, 1.55],
				[collector_r, CAT_R, CAT_R, CAT_R, CAT_R, collector_r])
		cat.loss = CAT_LOSS
		cat.feeders = feed
		layout.pipes.append(cat)
		mid_feeders = [layout.pipes.size() - 1]
	else:
		mid_start.push_front(start)
		mid_feeders.assign(feed)

	# the muffler sits beside the rear tyre, rising a little toward the back
	var dir := Vector3(0.0, MUFFLER_RISE, -1.0).normalized()
	var m0 := Vector3(muffler_x, low_y + 0.3, minf(axle.z + tyre_r + 0.1, cat_end.z - 1.2))
	var mid_pts: Array[Vector3] = mid_start.duplicate()
	mid_pts.append_array([
		Vector3(lerpf(cat_end.x, m0.x, 0.55), low_y + 0.08, lerpf(cat_end.z, m0.z, 0.55)),
		m0 - dir * 0.5,
		m0,
	])
	var mid := _pipe("mid pipe", "mid", _spline(mid_pts), collector_r)
	mid.feeders = mid_feeders
	layout.pipes.append(mid)

	var muffler := _axial("muffler", "muffler", m0, dir, [0.0, 0.4, 0.42, muffler_len - 0.42, muffler_len - 0.4, muffler_len],
			# the end plate opens wider than the outlet pipe, so there is a real gap to see into rather than a plug:
			# 84 mm opening around a 56 mm tailpipe
			[collector_r, muffler_radius, muffler_radius, muffler_radius, muffler_radius, MUFFLER_OUTLET])
	muffler.loss = MUFFLER_LOSS
	muffler.feeders = [layout.pipes.size() - 1]
	layout.pipes.append(muffler)

	# the outlet pipe starts inside the canister, not at its end plate: it has to be a through-hole with visible depth,
	# or the can reads as a solid drum with a disc stuck on the back of it
	var tail := _axial("tailpipe", "tail", m0 + dir * (muffler_len - TAIL_RECESS), dir,
		[0.0, TAIL_RECESS + TAIL_LEN], [TAIL_R, TAIL_R])
	tail.feeders = [layout.pipes.size() - 1]
	layout.pipes.append(tail)
	return layout


# Sum of all pipe lengths, metres. A change in it tells the caller the sound must be rebuilt.
# The layout as the native solver takes it (ExhaustNative.build). The native solver stores positions and radii as doubles.
func to_native_dict() -> Dictionary:
	var out_pipes := []
	for p in pipes:
		var radii := PackedFloat64Array()
		for r in p.radii:
			radii.append(r)
		out_pipes.append({"pts": p.pts, "radii": radii, "cyl": p.cyl, "feeders": PackedInt32Array(p.feeders), "loss": p.loss})
	return {"scene_per_m": M, "pipes": out_pipes}


func total_length_m() -> float:
	var total := 0.0
	for p in pipes:
		total += p.length_m()
	return total


static func _pipe(pipe_name: String, kind: String, pts: PackedVector3Array, radius: float) -> Pipe:
	var pipe := Pipe.new()
	pipe.name = pipe_name
	pipe.kind = kind
	pipe.pts = pts
	pipe.radii.resize(pts.size())
	pipe.radii.fill(radius)
	return pipe


# A straight pipe along dir whose radius changes at the given distances from start.
static func _axial(pipe_name: String, kind: String, start: Vector3, dir: Vector3, at: Array, radii: Array) -> Pipe:
	var pipe := Pipe.new()
	pipe.name = pipe_name
	pipe.kind = kind
	for i in at.size():
		pipe.pts.append(start + dir * at[i])
		pipe.radii.append(radii[i])
	return pipe


# Smooth curve through the control points (Catmull-Rom), so the pipe bends instead of kinking.
static func _spline(ctrl: Array, per_seg := 8) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := ctrl.size()
	for i in n - 1:
		var p0: Vector3 = ctrl[maxi(i - 1, 0)]
		var p1: Vector3 = ctrl[i]
		var p2: Vector3 = ctrl[i + 1]
		var p3: Vector3 = ctrl[mini(i + 2, n - 1)]
		for k in per_seg:
			var t := float(k) / per_seg
			out.append(0.5 * (2.0 * p1 + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t))
	out.append(ctrl[n - 1])
	return out
