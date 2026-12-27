class_name ExhaustR1M
extends RefCounted
# The stock exhaust of the 2015 YZF-R1/R1M: four titanium headers, joined in pairs behind the lower bend, two pipes side by side into a
# flat box with the catalyst under the swingarm link, and a short silencer up the right side. All figures are [across, ahead, up] mm
# from the crank with the bike upright, right side negative. Heights and lengths: Cycle World photo 08, scaled on the 1405 mm wheelbase.
# Widths: three photos solved together and the 2020 R1M from above, about 15 mm either way. Sources and gaps: docs/exhaust_references.md.

const PRIMARY_MM := 39.0 # the R1M's own primary pipe diameter; the system keeps it on every bike so its header clearance does not follow the donor bike
const PIPE_R := 27.0 # each of the two pipes under the engine: 54 mm across, inside Yoshimura's 55-59 mm clamp for this joint
const OUT_R := 28.5 # ESTIMATE: box to silencer
const LANE := 85.0 # ESTIMATE: the two pipes run either side of the sump bowl, right one read from the photos
const MEET := 62.0 # where a pair of headers goes into its joint, and where the joint ends
const JOINED := 20.0
const FACE := -206.0 # the box's front flange
const BACK := -458.0
const ENTRY := 30.0 # ESTIMATE: open space ahead of the catalyst
const SECONDARY := [[20, -228], [-63, -225], [-141, -219], [-204, -207]] # ahead, up
const OUTLET := [[-110, -405, -165], [-140, -440, -150], [-172, -489, -121], [-194, -544, -84], [-202, -580, -67]]

const CAN_FRONT := Vector2(-603, -51) # ahead, up
const CAN_BACK := Vector2(-0.7563, 0.6543)
const CAN_X := -207.0
const CAN_SKIN := 268.0 # front edge of the sleeve to the end cap's joint
const CAN_NECK := 32.0
const CAN_END := 318.0
const TAIL_BORE := 25.0 # ESTIMATE from the outlet's height in the rear three-quarter photo
const CAN_AREA_R := 56.0 # round pipe of the same section as the 132 x 80 mm silencer

# Whether this bike / build has the R1M system fitted. The factory R1M carries it by preset; the Exhaust page lets any
# four-stroke bike take it, which draws the same headers, box and can (see panel_schema.gd "r1_exhaust"). The geometry
# below is laid out for the raised side route, so that is still required; picking the Ducati box turns it off there.
static func fitted(spec: EngineSpec) -> bool:
	return spec.r1_exhaust and spec.exhaust_route == "side" and spec.exhaust_outlets != "twin" and spec.vehicle_type != "car" and spec.stroke_type != "two_stroke"


static func at(crank: Vector3, across: float, ahead: float, up: float) -> Vector3:
	return crank + Vector3(across, up, ahead) * Units.MM_TO_SCENE


# A point on the silencer: s along its axis from the sleeve's front edge, v across it in the side view.
static func on_can(crank: Vector3, x: float, s: float, v: float) -> Vector3:
	var p := CAN_FRONT + CAN_BACK * s + Vector2(-CAN_BACK.x, CAN_BACK.y).orthogonal().abs() * v
	return at(crank, x, p.x, p.y)

static func can_inlet() -> Vector3:
	var q: Array = OUTLET[-1]
	return at(Vector3.ZERO, q[0], q[1], q[2])

static func can_end() -> Vector3:
	return on_can(Vector3.ZERO, CAN_X - 5.0, CAN_END, 0.0)

static func can_length() -> float:
	return can_inlet().distance_to(can_end())


static func add(layout: ExhaustLayout, spec: EngineSpec, ports: Array[Vector3], directions: Array[Vector3], crank: Vector3) -> void:
	const MM := Units.MM_TO_SCENE
	var radius := PRIMARY_MM * 0.005 # mm diameter -> scene radius, so a smaller donor engine cannot shrink the headers and widen the gap
	layout.r1 = true
	# The two header pairs are the outer and inner cylinders on each side of the R1M. Any other engine splits the same
	# way: sort by across-crank position and give the left and right halves one joint each, so a single, twin, triple or
	# six still feeds the box through the same two lanes. A single-cylinder build uses only the right lane.
	var order: Array[int] = []
	for i in ports.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return ports[a].x < ports[b].x)
	var cut := int(order.size() / 2.0)
	var pair_ends: Array[int] = []
	for half in 2:
		var pair: Array = order.slice(0, cut) if half == 0 else order.slice(cut)
		if pair.is_empty():
			continue
		var side := -1.0 if half == 0 else 1.0
		var feeders: Array[int] = []
		for i: int in pair:
			var p := ports[i]
			var out := directions[i].normalized() if i < directions.size() else Vector3(0.0, -0.5, 0.87)
			var outer := absf(p.x) > 0.9
			var socket := at(crank, side * LANE, MEET, -230.0) + Vector3(side * (1.0 if outer else -1.0) * (radius + ExhaustLayout.WELD_WALL), 0.0, 0.0)
			var way := [p, p + out * 0.12, p + out * 0.4, Vector3(lerpf(p.x, socket.x, 0.25), crank.y + 0.35, crank.z + 1.62),
				Vector3(lerpf(p.x, socket.x, 0.7), socket.y + 0.9, crank.z + 1.58), Vector3(socket.x, socket.y, crank.z + 1.5), socket + Vector3(0.0, 0.0, 0.2), socket]
			var pipe := ExhaustLayout._pipe("primary %d" % (i + 1), "primary", ExhaustLayout._route(way, 0.62), radius)
			pipe.cyl = i
			feeders.append(layout.pipes.size())
			layout.pipes.append(pipe)
		var joint := ExhaustLayout._pipe("joint", "secondary", PackedVector3Array([at(crank, side * LANE, MEET, -230.0), at(crank, side * LANE, JOINED, SECONDARY[0][1])]), PIPE_R * MM)
		joint.radii[0] = sqrt(float(pair.size())) * radius
		joint.socket_radius = radius + ExhaustLayout.WELD_WALL
		joint.feeders = feeders
		layout.pipes.append(joint)
		var points := PackedVector3Array()
		for q: Array in SECONDARY:
			points.append(at(crank, side * LANE, q[0], q[1]))
		var run := ExhaustLayout._pipe("secondary", "secondary", points, PIPE_R * MM)
		run.radii[-1] = 36.0 * MM # opens into the box
		run.feeders = [layout.pipes.size() - 1]
		pair_ends.append(layout.pipes.size())
		layout.pipes.append(run)
	if ExhaustLayout.LIBRARY.model("exhaust_catalyst_model", spec.exhaust_catalyst_model) == "standard":
		_add_standard_converter(layout, spec, pair_ends, crank)
	else:
		add_box_and_can(layout, spec, pair_ends, crank)

static func add_box_and_can(layout: ExhaustLayout, spec: EngineSpec, pair_ends: Array[int], crank: Vector3) -> void:
	const MM := Units.MM_TO_SCENE
	layout.r1_box = true
	layout.r1_box_origin = crank
	# the box: open space, catalyst, open space. Its inside is an ESTIMATE; no photo of an opened one was found.
	var cat_len := (spec.catalyst_length_mm if spec.catalyst_length_mm > 0.0 else 155.0) if spec.catalytic_converter else 0.0
	cat_len = minf(cat_len, FACE - ENTRY - BACK - 1.0)
	var stations := [FACE, FACE - ENTRY, FACE - ENTRY - cat_len, BACK]
	for part in [["collector", 0], ["catalyst", 1], ["muffler", 2]]:
		if part[0] == "catalyst" and cat_len <= 0.0:
			continue
		var from: float = stations[part[1]]
		var to: float = stations[part[1] + 1]
		var pipe := ExhaustLayout._pipe("silencer front" if part[0] == "muffler" else part[0], part[0],
				PackedVector3Array([at(crank, 0, from, -190), at(crank, 0, to, -190)]), 105.0 * MM)
		if part[0] == "catalyst":
			pipe.radii.fill(ExhaustLayout.CAT_R)
			pipe.style = "in_can"
			pipe.loss = ExhaustLayout.CAT_LOSS
			pipe.channel_m = ExhaustLayout.CAT_CHANNEL_M
		elif part[0] == "muffler":
			pipe.style = "stock"
			pipe.loss = ExhaustLayout.MUFFLER_LOSS
		for i in 2:
			pipe.box.append(Vector2(1.45, 0.70))
		if part[0] == "collector":
			pipe.style = "r1_box"
			pipe.feeders = pair_ends
		else:
			pipe.feeders = [layout.pipes.size() - 1]
		layout.pipes.append(pipe)
	var way_out: Array[Vector3] = []
	for q: Array in OUTLET:
		way_out.append(at(crank, q[0], q[1], q[2]))
	var mid := ExhaustLayout._pipe("mid pipe", "mid", ExhaustLayout._spline(way_out), OUT_R * MM)
	mid.style = "r1_link"
	mid.feeders = [layout.pipes.size() - 1]
	layout.pipes.append(mid)
	_add_can(layout, spec, way_out[-1])

static func _add_standard_converter(layout: ExhaustLayout, spec: EngineSpec, feeders: Array[int], crank: Vector3) -> void:
	var entry := at(crank, 0, FACE, -190)
	var length := spec.catalyst_length_mm * Units.MM_TO_SCENE if spec.catalyst_length_mm > 0.0 else 1.55
	var outlet := entry + Vector3.FORWARD * (length if spec.catalytic_converter else 0.35)
	var part := ExhaustLayout._pipe("catalyst" if spec.catalytic_converter else "collector",
		"catalyst" if spec.catalytic_converter else "collector", PackedVector3Array([entry, outlet]), ExhaustLayout.CAT_R)
	part.feeders = feeders
	if spec.catalytic_converter:
		part.loss = ExhaustLayout.CAT_LOSS
		part.channel_m = ExhaustLayout.CAT_CHANNEL_M
	layout.pipes.append(part)
	var inlet := crank + can_inlet()
	var link := ExhaustLayout._pipe("link pipe", "mid", ExhaustLayout._spline([outlet, outlet + Vector3.FORWARD * 0.25,
		inlet - can_inlet().direction_to(can_end()) * 0.4, inlet]), OUT_R * Units.MM_TO_SCENE)
	link.feeders = [layout.pipes.size() - 1]
	layout.pipes.append(link)
	_add_can(layout, spec, inlet)

static func _add_can(layout: ExhaustLayout, spec: EngineSpec, start: Vector3) -> void:
	const MM := Units.MM_TO_SCENE
	var direction := can_inlet().direction_to(can_end())
	var style := "r1m" if layout.r1 and spec.muffler_style == "stock" else spec.muffler_style
	if ExhaustLayout.LIBRARY.component("muffler_style", style).is_empty():
		style = "r1m"
	var size := ExhaustLayout.can_dimensions(spec, style)
	style = ExhaustLayout.LIBRARY.model("muffler_style", style)
	var outlet := ExhaustLayout.tail_radius(spec)
	if style == "r1m" and spec.exhaust_tail_mm <= 0.0:
		outlet = TAIL_BORE * MM
	var made := ExhaustLayout._can_and_tail(style, start, direction, OUT_R * MM, size.y, size.x, outlet)
	for piece in made:
		piece.feeders = [layout.pipes.size() - 1]
		layout.pipes.append(piece)
	if spec.db_killer and style != "none":
		ExhaustLayout._fit_db_killer(layout, spec)
