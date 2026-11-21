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
# Anchor routing checks (t_05f22338). Minimum centreline bend radius as a factor of the local tube DIAMETER.
# ESTIMATE 1.5: mandrel-bent thin-wall exhaust tube is routinely bent at 1D CLR (burnsstainless.com bend guidance);
# 1.5D keeps the outer-wall thinning and the risk of a kink on the tight side of a hand-routed spline conservative.
# This is an ADVISORY manufacturing number in the report. The pass/fail bend gate is RELATIVE to the automatic design
# (see _check_anchors): the shipped template's junction hooks and short twin primaries bend below any absolute floor
# (measured 0.26-1.3D across V4 + twin), so an absolute gate would flag the accepted design itself.
const MIN_BEND_CLR_FACTOR := 1.5
# Junction-hook exclusion. Every pipe converges into its fittings (port, collector, catalyst, can) through a tight
# spline hook — a casting/joint feature, not user-routed tube, present identically in the automatic layout. Measured
# hook extents on the V4 + twin templates: port-exit <3 cm, primary merge ~5 cm, mid-pipe cat-exit 2.3 cm, can-inlet
# 5.1 cm. ESTIMATE 0.60 scene units (6 cm) covers the largest observed hook with margin; the bend gate guards the
# routed span BETWEEN hooks. Generalises ExhaustClearance.PORT_STUB (3 cm, primary start) to both ends of every leg.
const BEND_JUNCTION_HOOK := 0.60
# Triplets whose circumradius exceeds this are straight for manufacturing purposes: ESTIMATE 50 m gives <0.6 mm
# sagitta over a 0.5 m chord (<1 deg deviation). Filters float32 noise on nominally straight legs (muffler ~12 km).
const STRAIGHT_RADIUS_M := 50.0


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
# Placement-anchor verdict (t_05f22338). {} when no anchors were given (the automatic layout is not judged here).
# With anchors: {"ok": bool, "errors": [String], "legs": {pipe_name: {"bend": {...}, "ground": {...}, "rear_tyre": {...}}}}.
# A failed leg is reported with its numbers; the geometry is never silently rerouted or the parts teleported.
# Full-bike clearance (frame capsules, engine castings, tank, front tyre) is ExhaustClearance.check's job — it needs the
# scene nodes; this report covers what the pure geometry knows: bend radius, ground, rear tyre envelope.
var anchor_report := {}


# "stock" resolves per cylinder count, it is not a flat 4-1 for every engine (t_6a7eb181).
# Singles and twins merge every primary straight into the collector (1-1 / 2-1). Four or more
# cylinders on a stock road engine get paired primaries -> two secondaries -> one collector
# (4-2-1 and its multi-cylinder generalisation): the Panigale V4 ships a per-bank manifold
# (Ducati MY21 brochure, Twin Pulse / 4-2-1 exhaust), and the CBR250RR MC14, ZX-25R and YZF-R1M
# stock headers are 4-2-1 too (docs/engine_physics/20_header_topology.md). Explicit tags ("4-1",
# "4-2-1", "turbo", "twin_turbo", "expansion") pass through untouched — a race 4-1 stays a 4-1.
# A 4-cylinder "stock" can therefore never silently fall back to a single-collector merge.
static func resolve_header(spec: EngineSpec) -> String:
	if spec.header != "stock":
		return spec.header
	if spec.cylinders >= 4:
		return "4-2-1"
	return "stock"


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
	# Placement anchors (t_05f22338): optional, per part. Absent/{} keeps every line below on today's automatic path.
	# Only the four-stroke bike route reads them: cars (CarExhaust) and two-strokes (expansion chambers) returned above.
	var anchors: Dictionary = spec.exhaust_anchors
	var anchor_errors: Array[String] = []
	var col_anchor: Dictionary = {}
	var can_anchor: Dictionary = {}
	if anchors.has("collector"):
		if anchors["collector"] is Dictionary:
			col_anchor = anchors["collector"]
		else:
			anchor_errors.append("collector anchor must be an object — automatic placement kept")
	if anchors.has("muffler"):
		if anchors["muffler"] is Dictionary:
			can_anchor = anchors["muffler"]
		else:
			anchor_errors.append("muffler anchor must be an object — automatic placement kept")
	# "anchored" means VALIDLY PLACED, not "an anchor dict was supplied": a malformed anchor records its error and
	# keeps every automatic heuristic below (including the float64 merge arithmetic), so the geometry stays
	# byte-identical to the anchor-free build. Reading the flags off dict-nonempty would let a broken anchor
	# suppress the lateral shift and switch the merge to float32 collector arithmetic — a 1-ULP drift.
	var col_pos: Variant = _anchor_position(col_anchor, anchor_errors, "collector") if not col_anchor.is_empty() else null
	var can_pos: Variant = _anchor_position(can_anchor, anchor_errors, "muffler") if not can_anchor.is_empty() else null
	var anchored_col := col_pos != null
	var anchored_can := can_pos != null
	# Aftermarket canister proportions are illustrative, not OEM measurements.
	var muffler_len := MUFFLER_LEN
	var muffler_radius := MUFFLER_R
	# The anchor's part identity picks the can geometry; without an anchor it is the spec's muffler_style.
	var can_style := spec.muffler_style
	if anchored_can and can_anchor.has("part"):
		can_style = str(can_anchor["part"])
		if can_style != "stock" and can_style != "sport" and can_style != "short":
			anchor_errors.append("muffler part '%s' unknown — stock dimensions used" % can_style)
	if can_style == "sport":
		muffler_len = 3.0
		muffler_radius = 0.46
	elif can_style == "short":
		muffler_len = 1.9
		muffler_radius = 0.42
	# Per-bike can overrides (ESTIMATE axes, t_09aa4923): 0 keeps the style default above, so other bikes are untouched.
	if spec.muffler_length_mm > 0.0:
		muffler_len = spec.muffler_length_mm * Units.MM_TO_SCENE
	if spec.muffler_diameter_mm > 0.0:
		muffler_radius = spec.muffler_diameter_mm * 0.5 * Units.MM_TO_SCENE
	var low_y := ground_y + GROUND_CLEARANCE + CAT_R # the pipes run under the engine, their lowest point at the ground clearance
	var centre_x := 0.0
	for p in ports:
		centre_x += p.x / n
	var hdr := resolve_header(spec)
	var sec_pairs := hdr == "4-2-1" and n >= 3
	var long_primaries := hdr != "stock"
	# the collector point: close under the engine for the stock manifold, further back for a long-primary header
	var collector := Vector3(centre_x - 0.35, low_y, crank.z + (-1.1 if sec_pairs else (-0.9 if long_primaries else 0.1)))
	if anchored_col:
		# the user placed it: engine-local metres -> scene, origin at the crank centre. No heuristic may move it afterwards.
		collector = crank + (col_pos as Vector3) * M
		if col_anchor.has("part") and str(col_anchor["part"]) != "stock":
			anchor_errors.append("collector part '%s' unknown — stock collector geometry used" % str(col_anchor["part"]))
	# the pipe must be out beside the tyre before it reaches the tyre's front edge, so with little room (a long header
	# puts the collector far back) the whole run moves out to the side early
	# the canister has to clear the hub, not just the tyre: the axle nut and washer stand ~23 mm proud of the sidewall
	# on a real bike, so the can is placed outboard of them rather than outboard of the tyre.
	var rear_half := TYRE_HALF_WIDTH
	if spec.rear_tire_width_mm > 0.0:
		rear_half = spec.rear_tire_width_mm * 0.005 # mm width -> scene half width: w/2, and 1 mm = 0.01 units
	var hub_out := maxf(rear_half + HUB_PROUD, rear_axle_span + 0.1)
	var muffler_x := -(hub_out + muffler_radius + 0.12)
	var tyre_front_z := axle.z + sqrt(maxf(tyre_r * tyre_r - (low_y - axle.y) * (low_y - axle.y), 0.0))
	# catalyst axial length: generic 155 mm, or the per-bike ESTIMATE override (SC82 = 155 + 10 mm documented delta)
	var cat_len := 1.55
	if spec.catalyst_length_mm > 0.0:
		cat_len = spec.catalyst_length_mm * Units.MM_TO_SCENE
	var run_back := (0.7 if n > 1 else 0.0) + cat_len
	if not anchored_col and collector.z - run_back - (tyre_front_z + 0.3) < 1.2:
		collector.x = muffler_x * 0.8

	var groups: Array = [range(n)]
	if sec_pairs:
		groups = [range(ceili(n / 2.0)), range(ceili(n / 2.0), n)]
	# V4 (Desmosedici Stradale): cylinder indices INTERLEAVE the banks — odd cylinders
	# (1, 3) are the rear bank, even (2, 4) the front (engine_model.gd cylinder layout,
	# firing_orders.gd V4 table). Adjacent pairing would merge each crankpin pair — one
	# cylinder per bank — so the two primaries of a secondary cross the valley. The stock
	# V4 pairs WITHIN each bank: [1, 3] and [2, 4], two secondaries, one collector.
	if spec.layout == "V" and n == 4 and hdr == "4-2-1":
		groups = [[0, 2], [1, 3]]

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
		if groups.size() > 1 and anchored_col:
			# anchored collector: the merge keeps the template's offset RELATIVE to the placed collector (0.1 above, 0.6 ahead)
			merge = Vector3(lerpf(gx, collector.x, 0.5), collector.y + 0.1, collector.z + 0.6)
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
	if anchored_col:
		# the placed collector's outlet axis carries the collector stub and the catalyst with it (they are inline on it)
		back = _anchor_axis(col_anchor, "outlet_axis", back, anchor_errors, "collector")
	var start := collector
	if n > 1:
		var pipe := _pipe("collector", "collector", PackedVector3Array([start, start + back * 0.7]), collector_r)
		pipe.feeders = feed
		layout.pipes.append(pipe)
		feed = [layout.pipes.size() - 1]
		start += back * 0.7

	# catalytic converter: a short fat canister in the line. An aftermarket full system leaves it out (catalytic_converter = false):
	# the mid pipe then runs straight on from the collector over the same distance, with no canister and none of its loss.
	var cat_end := start + back * cat_len
	var mid_feeders: Array[int] = []
	var mid_start: Array[Vector3] = [cat_end, cat_end + back * 0.3]
	if spec.catalytic_converter:
		# the canister profile scales with the axial length override (shape fractions of the generic 155 mm part)
		var cs := cat_len / 1.55
		var cat := _axial("catalyst", "catalyst", start, back, [0.0, 0.25 * cs, 0.3 * cs, 1.25 * cs, 1.3 * cs, cat_len],
				[collector_r, CAT_R, CAT_R, CAT_R, CAT_R, collector_r])
		cat.loss = CAT_LOSS
		cat.feeders = feed
		layout.pipes.append(cat)
		mid_feeders = [layout.pipes.size() - 1]
	else:
		mid_start.push_front(start)
		mid_feeders.assign(feed)

	# the muffler sits beside the rear tyre, rising a little toward the back — unless the user placed it
	var dir := Vector3(0.0, MUFFLER_RISE, -1.0).normalized()
	var m0 := Vector3(muffler_x, low_y + 0.3, minf(axle.z + tyre_r + 0.1, cat_end.z - 1.2))
	if anchored_can:
		m0 = crank + (can_pos as Vector3) * M
		dir = _anchor_axis(can_anchor, "axis", dir, anchor_errors, "muffler")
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
	if not col_anchor.is_empty() or not can_anchor.is_empty():
		# report whenever an anchor was SUPPLIED — a malformed one keeps automatic geometry but still owes its errors.
		# The bend gate is relative to the automatic design, so build the anchor-free reference once (its own anchor
		# dicts are empty, so this recurses exactly one level). duplicate() is shallow but the build only reads.
		var auto_spec := spec.duplicate()
		auto_spec.exhaust_anchors = {}
		var auto_layout := build(auto_spec, ports, crank, ground_y, axle, port_directions, rear_axle_span, car)
		layout.anchor_report = _check_anchors(layout, auto_layout, ground_y, axle, tyre_r, rear_half, anchor_errors)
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


# --- Placement anchors (t_05f22338): parse + per-leg routing verdict. See docs/engine_physics/23_exhaust_anchors.md. ---

# position_m is [x, y, z] in metres, engine-local (origin = crank centre, axes parallel to the scene axes).
# Returns the position in SCENE units, or null with an error recorded when it is missing/malformed — a malformed
# anchor keeps that part's automatic placement and says so in the report; it never guesses a position.
static func _anchor_position(anchor: Dictionary, errors: Array[String], part: String) -> Variant:
	if not anchor.has("position_m"):
		errors.append("%s anchor has no position_m — automatic placement kept" % part)
		return null
	var a: Variant = anchor["position_m"]
	if not (a is Array) or (a as Array).size() != 3:
		errors.append("%s anchor position_m must be [x, y, z] — automatic placement kept" % part)
		return null
	for v in a:
		if not (v is float or v is int):
			errors.append("%s anchor position_m must be numeric — automatic placement kept" % part)
			return null
	return Vector3(a[0], a[1], a[2])


# The flow axis (collector outlet_axis / muffler axis). Optional: a position-only anchor keeps the default direction.
# A malformed or zero axis keeps the default and records the error — the part is still where the user put it.
static func _anchor_axis(anchor: Dictionary, key: String, fallback: Vector3, errors: Array[String], part: String) -> Vector3:
	if not anchor.has(key):
		return fallback
	var a: Variant = anchor[key]
	if not (a is Array) or (a as Array).size() != 3:
		errors.append("%s anchor %s must be [x, y, z] — default direction kept" % [part, key])
		return fallback
	for v in a:
		if not (v is float or v is int):
			errors.append("%s anchor %s must be numeric — default direction kept" % [part, key])
			return fallback
	var axis := Vector3(a[0], a[1], a[2])
	if axis.length_squared() < 1e-12:
		errors.append("%s anchor %s is a zero vector — default direction kept" % [part, key])
		return fallback
	return axis.normalized()


# Per-leg verdict on the routed geometry. Pure numbers the layout itself knows: bend radius, skin clearance above the
# ground, and the rear tyre envelope. Frame/engine/tank clearance needs the scene nodes and stays with
# ExhaustClearance.check (the diagnostic harness merges its per-pipe results into the sweep report).
#
# BEND GATE — relative, not absolute. The routing solver is a fixed spline template with no bend constraint: its
# junction hooks (primary port-exit, primary merge, mid-pipe cat-exit and can-inlet) bend at ~0.2-1.1 x tube diameter
# even in the shipped automatic layout (measured: V4 primary 4.3 cm on a 4 cm tube, mid pipe 1.3 cm on 5 cm; twin
# primary 1.7 cm on 2.9 cm). An absolute manufacturing floor would therefore flag the accepted design itself and no
# placement could ever pass. The honest gate is a regression constraint: an anchored leg fails bend only if the
# placement makes its tightest radius SMALLER than the automatic leg's (0.1% slack for float32 noise). The absolute
# 1.5D CLR numbers (MIN_BEND_CLR_FACTOR, ESTIMATE) are still reported as advisory manufacturing context, and they
# become the gate only for a leg that was straight in the automatic design (no template bend to regress against).
static func _check_anchors(layout: ExhaustLayout, auto_layout: ExhaustLayout, ground_y: float, axle: Vector3,
		tyre_r: float, rear_half: float, errors: Array[String]) -> Dictionary:
	var legs := {}
	var ok := errors.is_empty()
	for pipe in layout.pipes:
		var bend := _bend_check(pipe)
		var auto_pipe := _pipe_by_name(auto_layout, pipe.name)
		if auto_pipe != null:
			var auto_r: float = _bend_check(auto_pipe)["min_radius_m"]
			bend["auto_min_radius_m"] = auto_r
			var b_r: float = bend["min_radius_m"]
			if auto_r < 0.0:
				bend["ok"] = b_r < 0.0 or b_r >= bend["required_m"] # straight template: absolute 1.5D floor
			else:
				bend["ok"] = b_r < 0.0 or b_r >= auto_r * 0.999 # not tighter than the accepted design
		var ground := _ground_check(pipe, ground_y)
		var tyre := _rear_tyre_check(pipe, axle, tyre_r, rear_half)
		legs[pipe.name] = {"bend": bend, "ground": ground, "rear_tyre": tyre}
		if not (bend["ok"] and ground["ok"] and tyre["ok"]):
			ok = false
	return {"ok": ok, "errors": errors, "legs": legs}


static func _pipe_by_name(l: ExhaustLayout, pipe_name: String) -> Pipe:
	for p in l.pipes:
		if p.name == pipe_name:
			return p
	return null


# Tightest centreline bend on the ROUTED SPAN of the leg, from the circumradius of consecutive sample triplets
# (R = abc / 4A, the circle through three points). Straight runs have no bend: min_radius_m = -1 is the sentinel.
# Junction hooks within BEND_JUNCTION_HOOK of either end are excluded (casting/joint features, not routed tube), and
# triplets above STRAIGHT_RADIUS_M are treated as straight. "ok" here is the absolute 1.5D advisory; _check_anchors
# overrides it with the relative-to-automatic gate that actually decides pass/fail.
static func _bend_check(pipe: Pipe) -> Dictionary:
	var pts := pipe.pts
	var min_r_m := -1.0
	var required_at_min_m := 0.0
	var violated := false
	if pts.size() < 3:
		return {"ok": true, "min_radius_m": -1.0, "required_m": 0.0}
	var total := 0.0
	var arc: Array[float] = [0.0]
	for i in range(1, pts.size()):
		total += pts[i].distance_to(pts[i - 1])
		arc.append(total)
	for i in range(1, pts.size() - 1):
		if arc[i] < BEND_JUNCTION_HOOK or (total - arc[i]) < BEND_JUNCTION_HOOK:
			continue # junction hook at either end: a fitting, not the routed leg
		var ab := pts[i] - pts[i - 1]
		var bc := pts[i + 1] - pts[i]
		var area2 := ab.cross(bc).length()
		if area2 < 1e-12:
			continue # collinear triplet: straight pipe, infinite radius
		var r_m := ab.length() * bc.length() * (pts[i - 1] - pts[i + 1]).length() / (2.0 * area2) / M
		if r_m > STRAIGHT_RADIUS_M:
			continue # effectively straight: float32 noise on a nominally straight leg
		var need_m := MIN_BEND_CLR_FACTOR * 2.0 * pipe.radii[i] / M
		if r_m < need_m:
			violated = true
		if min_r_m < 0.0 or r_m < min_r_m:
			min_r_m = r_m
			required_at_min_m = need_m
	return {"ok": not violated, "min_radius_m": min_r_m, "required_m": required_at_min_m}


# Lowest skin point of the leg against the ground plane. Vertices and segment midpoints are sampled; the spline
# between dense samples is near-linear, so the chord midpoint bounds the dip.
static func _ground_check(pipe: Pipe, ground_y: float) -> Dictionary:
	var pts := pipe.pts
	var min_skin := INF
	for i in pts.size():
		min_skin = minf(min_skin, pts[i].y - pipe.radii[i])
		if i < pts.size() - 1:
			var mid := pts[i].lerp(pts[i + 1], 0.5)
			var mid_r := lerpf(pipe.radii[i], pipe.radii[i + 1], 0.5)
			min_skin = minf(min_skin, mid.y - mid_r)
	var clear_m := (min_skin - ground_y) / M
	return {"ok": clear_m >= 0.0, "clearance_m": clear_m}


# Rear tyre as a disc on the x axis (the same envelope ExhaustClearance uses): radial distance in the y-z plane
# outside the tyre radius, lateral distance outside the half width, combined against the pipe's own radius.
# 2 mm tolerance, ExhaustClearance's default. The front tyre and the hub hardware are the node-based check's job.
static func _rear_tyre_check(pipe: Pipe, axle: Vector3, tyre_r: float, rear_half: float) -> Dictionary:
	var worst := 0.0
	for i in pipe.pts.size():
		var p := pipe.pts[i]
		var radial := Vector2(p.y - axle.y, p.z - axle.z).length()
		var out := maxf(0.0, radial - tyre_r)
		var side := maxf(0.0, absf(p.x - axle.x) - rear_half)
		worst = maxf(worst, pipe.radii[i] - Vector2(out, side).length())
	return {"ok": worst <= 0.02, "penetration_m": worst / M}
