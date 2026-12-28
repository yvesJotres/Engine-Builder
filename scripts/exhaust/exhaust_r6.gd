class_name ExhaustR6
extends RefCounted
# The 2017 YZF-R6 (RJ27) stock exhaust: four headers in two pairs into a wide, flat catalyst box with two catalyst lanes, the
# EXUP outlet at the rear/right, and the long right-side silencer with its formed silver heat shield. All figures are
# [across, ahead, up] mm from the crank with the bike upright, right side negative. The can centreline is measured on the
# 2017 studio photo R6_2017_04; the box/can sizes are from the 2017-2022 BN6 header (BN6-14610-00-00) and complete exhaust
# photos. Sources and gaps: docs/exhaust_references.md.

const MM := Units.MM_TO_SCENE

# Silencer centreline from the front (behind the footrest) to the rear outlet, read off the right-side studio photo.
const CAN_FRONT := Vector2(-342.0, 13.0) # ahead, up
const CAN_REAR := Vector2(-849.0, 148.0) # ahead, up
const CAN_X := -218.0 # across; ESTIMATE, no top-view scale for the R6: outboard enough to clear the swingarm brace
const CAN_RADIUS := 55.0 # shell radius
const CAN_TAIL_RADIUS := 28.0

# The catalyst box: wide across the bike, low, and about 173 mm long. It sits under the engine and ends at the can's
# front/EXUP outlet. Its exterior is ESTIMATE from the BN6/2023 complete-exhaust photos; the box is hidden by the fairing.
const BOX_FRONT := -162.0 # ahead
const BOX_REAR := -335.0
const BOX_CENTER_UP := -106.0 # above the crank, so the box sits low under the sump
const BOX_HALF_WIDTH := 110.0
const BOX_HALF_HEIGHT := 45.0
const CAT_LANE := 55.0 # across, each catalyst lane
const CAT_R6_RADIUS := 36.0 # each of the two catalyst channels
const OUTLET_RADIUS := 55.0
const PAIR_STACK_Y := 30.0 # mm below the box inlet centre to the lower secondary: the two stack vertically
const UPPER_STACK_Y := 19.0 # mm above it to the upper one; ESTIMATE, any higher and it enters the gearbox case
# The BN6 stock header does not carry the common 85 mm forward loop. KFM/Upgarage comparisons show the common
# forward bulge too far forward; this shorter reach is being fitted against the BN6 references while keeping the
# engine clearance. (A zero-reach trial clipped the engine/counterbalancer and was reverted.)
const PRIMARY_FORWARD_REACH := 0.36
const PRIMARY_FORWARD_SECOND := 0.18
const PRIMARY_DROP := 0.85
# The common inline header tucks the pipe inboard at the port and does not splay the outer runners. The BN6
# header photos show the outer primaries bowing outward before they turn in to the two box lanes. This is an
# ESTIMATE of that outboard bow, fitted while the engine clearance is checked; 0 keeps the previous route.
const PRIMARY_OUTBOARD := 0.0


# Whether this bike has the stock R6 system fitted. A different can, outlet, header or route keeps the common layout.
static func fitted(spec: EngineSpec) -> bool:
	return spec.r6_exhaust and spec.layout == "inline" and spec.cylinders == 4 and spec.exhaust_route == "side" \
			and spec.exhaust_catalyst_model != "r1m" \
			and spec.muffler_style == "stock" and spec.muffler_length_mm <= 0.0 and spec.muffler_diameter_mm <= 0.0 \
			and spec.exhaust_outlets != "twin" and spec.catalytic_converter \
			and ExhaustLayout.resolve_header(spec) == "4-2-1"


static func at(crank: Vector3, across: float, ahead: float, up: float) -> Vector3:
	return crank + Vector3(across, up, ahead) * MM


# Feeds the two header pairs into the R6 box and builds the can. The common primaries (with their pair merges) are already
# in the layout when this runs; the secondaries, the two catalyst lanes, the EXUP outlet and the silencer are R6-specific.
static func add_box(layout: ExhaustLayout, spec: EngineSpec, crank: Vector3, group_ends: Array[Vector3],
		secondary_r: float) -> bool:
	if not fitted(spec) or group_ends.size() != 2:
		return false
	layout.r6 = true
	# The BN6 header has a short balance pipe between the two inner primaries just below the exhaust-port flanges.
	# The inner pipe paths are the common primaries; only this crossover is added.
	var inner: Array[ExhaustLayout.Pipe] = []
	for pipe in layout.pipes:
		if pipe.kind == "primary" and absf(pipe.pts[0].x) < 0.6:
			inner.append(pipe)
	if inner.size() == 2:
		var bal: Array[Vector3] = []
		for pipe in inner:
			var best: Vector3 = pipe.pts[0]
			for point in pipe.pts:
				if absf(point.y - 1.95) < absf(best.y - 1.95):
					best = point
			bal.append(best)
		layout.balance_pipe = PackedVector3Array(bal)
	var lanes: Array[int] = []
	for gi in group_ends.size():
		var a := group_ends[gi]
		# Group 0 is the outer (1/4) pair, lower; group 1 the inner (2/3) pair, upper. The headers enter the
		# box front on the centreline one above the other, then the box spreads them to the two catalyst lanes.
		var stack_mm := -PAIR_STACK_Y if gi == 0 else UPPER_STACK_Y
		var side := -1.0 if gi == 0 else 1.0
		var lane_x := side * CAT_LANE
		var inlet := at(crank, 0.0, BOX_FRONT, BOX_CENTER_UP + stack_mm)
		var feeders: Array[int] = []
		for i in layout.pipes.size():
			var pipe: ExhaustLayout.Pipe = layout.pipes[i]
			if pipe.kind == "primary" and pipe.pts[-1].distance_to(a) < 0.02:
				feeders.append(i)
		var mid := a.lerp(inlet, 0.5)
		var secondary := ExhaustLayout._pipe("secondary %d" % (gi + 1), "secondary",
			ExhaustLayout._spline([a, mid, inlet]), secondary_r)
		secondary.feeders = feeders
		layout.pipes.append(secondary)
		var lane_front := at(crank, lane_x, BOX_FRONT, BOX_CENTER_UP)
		var lane_back := at(crank, lane_x, BOX_REAR, BOX_CENTER_UP)
		var lane := ExhaustLayout._pipe("catalyst %d" % (gi + 1), "catalyst",
			PackedVector3Array([lane_front, lane_front.lerp(lane_back, 0.5), lane_back]), CAT_R6_RADIUS * MM)
		lane.radii.fill(CAT_R6_RADIUS * MM)
		lane.style = "in_can"
		lane.loss = ExhaustLayout.CAT_LOSS
		lane.channel_m = ExhaustLayout.CAT_CHANNEL_M
		lane.feeders = [layout.pipes.size() - 1]
		layout.pipes.append(lane)
		lanes.append(layout.pipes.size() - 1)
	# EXUP outlet: the two catalyst lanes merge into the cast outlet at the back/right of the box, then the can's front.
	# Starting at the box's right edge keeps the short outlet out of the shock/link and mass centralisation.
	# The KFM BN6-14610 rear view shows two outlet stubs at the box rear (see exhaust_references.md);
	# fitting both stub routes here clipped the shock/link, so the current layout keeps this merged outlet
	# until the box/can routing can be cross-referenced properly. Do not present this as the final BN6 box.
	var outlet_start := at(crank, -95.0, BOX_REAR + 10.0, BOX_CENTER_UP + 25.0)
	var can_front := at(crank, CAN_X, CAN_FRONT.x, CAN_FRONT.y)
	var can_end := at(crank, CAN_X, CAN_REAR.x, CAN_REAR.y)
	# The BN6 box has two outlet stubs (KFM BN6-14610 rear view). The current flow keeps a single collector
	# because two separate stub routes clipped the shock/linkage and the box chamber; the two stubs are drawn
	# on the box shell as the visible BN6 outlets (see _catalyst_box). Do not present this as the final box.
	var way: Array[Vector3] = [outlet_start, outlet_start + Vector3(-0.45, 0.30, 0.0),
		can_front + Vector3(0.55, -0.28, 0.0), can_front]
	var outlet := ExhaustLayout._pipe("collector", "collector", ExhaustLayout._route(way, 0.62), OUTLET_RADIUS * MM)
	outlet.feeders = lanes
	layout.pipes.append(outlet)
	var pieces := ExhaustLayout._can_and_tail("stock", can_front, can_front.direction_to(can_end),
		OUTLET_RADIUS * MM, CAN_RADIUS * MM, can_front.distance_to(can_end),
		spec.exhaust_tail_mm * 0.5 * MM if spec.exhaust_tail_mm > 0.0 else CAN_TAIL_RADIUS * MM)
	var can_rear := pieces[0].pts[-1]
	var can_nose := pieces[0].pts[0]
	# The R6 outlet stands recessed inside the oval end of the heat shield.
	pieces[1].pts = PackedVector3Array([can_rear.lerp(can_nose, 0.55), can_rear.lerp(can_nose, 0.02)])
	for piece in pieces:
		piece.feeders = [layout.pipes.size() - 1]
		layout.pipes.append(piece)
	return true
