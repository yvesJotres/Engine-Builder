class_name ExhaustLayout
extends RefCounted

const NINJA_SLIP_ON := "akrapovic_ninja_300"
const NINJA_SLIP_ON_WIDTH_MM := 105.6
const NINJA_SLIP_ON_HEIGHT_MM := 132.6
const NINJA_SLIP_ON_SLEEVE_MM := 300.0
const NINJA_SLIP_ON_OUTLET_MM := 28.0
# Approximate cap lengths from the axial proportions of the product photo.
const NINJA_SLIP_ON_FRONT_MM := 32.0
const NINJA_SLIP_ON_REAR_MM := 60.0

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
const DB_KILLER_BORE_R := 0.013 * M # ESTIMATE, docs/exhaust_references.md
const TAIL_R := 0.28
const TAIL_LEN := 0.45 # how far it stands proud of the can
const TAIL_RECESS := 0.25 # how far the outlet pipe reaches back inside the canister, so the mouth has depth
const MUFFLER_OUTLET := 0.42 # the end plate's opening, 84 mm, around the 56 mm outlet
const LIBRARY := preload("res://scripts/exhaust/exhaust_library.gd")
# The Sportster's silencers, scaled in the owner's photo against the wheelbase: ESTIMATES, not measured parts.
# Panigale V4 box, scaled off owners' photos against the drawn 335 mm box, ESTIMATE: the valve pipe (45 mm) and the small open tube (18 mm) through the wall act
# as one opening of their joint area, valve open: no schedule for it was found. A catalyst can (74 x 100 mm) takes its room out of each chamber.
const BOX_LINK_M := Vector2(0.055, 0.0242)
const BOX_CAT_VOLUME_M3 := PI * 0.037 * 0.037 * 0.100
const STACKED_CAN_R := 0.45
const STACKED_CAN_LEN := 5.7
const STACKED_PAST_AXLE := 1.6 # how far the rear one ends behind the axle
const CASE_RIBS := 0.16 # the ribs and bosses under the modelled crankcase, below its shell
const WELD_WALL := 0.02 # tube wall, 2 mm, between two bores welded side by side
const CANLESS := ["megaphone", "none"] # no packed can: nothing to strap, hang or baffle
const MUFFLER_RISE := 0.14 # canister climbs toward the back, per unit of length
const TYRE_HALF_WIDTH := 0.65 # fallback when the spec has no rear tyre width
const HUB_PROUD := 0.26 # axle nut, washer and adjuster block, outboard of the sidewall
const FIT_GAP := 0.04 # 4 mm assembly allowance in the drawn routing
# amplitude lost per metre travelled: friction and heat for bare pipe, much more through the catalyst and the packed muffler
const BARE_LOSS := 0.25
const CAT_LOSS := 4.0
const MUFFLER_LOSS := 1.5
# ESTIMATE: 400 cells per square inch, the most common gasoline substrate (dieselnet.com/tech/cat_substrate.php): 1.27 mm pitch less the foil.
# No maker publishes the figure for these bikes.
const CAT_CHANNEL_M := 0.0012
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


const BEND_MIN_RAD := 0.0087 # half a degree: less is a straight pipe
const BEND_PLANE_RAD := PI / 3.0 # ESTIMATE: a turn this far from the last one's plane starts another bend


class Pipe:
	var name := ""
	var kind := "" # primary | secondary | collector | catalyst | mid | muffler | tail
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array() # scene units, one per point
	var oval := 1.0 # middle rings widen by this factor and flatten by its reciprocal
	var socket_radius := 0.0 # nonzero for a welded twin-inlet collector
	var gap := Vector2.ZERO # drawn only: the stretch (from, to along the pipe) where a turbo stands instead of pipe
	var cyl := -1 # primary only: the cylinder feeding it
	var feeders: Array[int] = [] # pipes that join at this pipe's upstream end
	var loss := BARE_LOSS # 1/m, amplitude loss along the pipe; the older response models use it, the gas solver has wall friction instead
	var channel_m := 0.0 # hydraulic diameter of a catalyst's channels, 0 for an open tube
	var pack_m := 0.0 # radius of the case, m, round a perforated core packed with glass fibre; 0 for a plain tube
	var shell_radii := PackedFloat32Array() # what is drawn, where it differs from the gas path (radii): a can's case round its core
	var style := "" # muffler only: a CANS key; "in_can" on a catalyst built into the front of its silencer
	var box := PackedVector2Array() # half width and half height per point: a pressed box silencer, drawn as such
	var core := PackedVector2Array() # a silencer's chambers and tubes in gas order, x length and y radius in m; empty: the gas follows pts and radii

	func outer_radii() -> PackedFloat32Array:
		return radii if shell_radii.is_empty() else shell_radii

	func length_m() -> float:
		var total := 0.0
		for i in pts.size() - 1:
			total += pts[i].distance_to(pts[i + 1])
		return total / M

	# Pressure lost in the bends, in dynamic heads, at the point where each part of it turns: Idelchik, Handbook of Hydraulic Resistance,
	# diagram 6-1 (round pipe), as coded in Modelica.Fluid.Dissipation.PressureLoss.Bend. For Re above 3e5; the solver raises it below that.
	# shortcut: each bend stands alone and the angle where two pipes join is not counted, until a junction loss model exists
	func bend_k() -> PackedFloat64Array:
		var out := PackedFloat64Array()
		out.resize(pts.size())
		if channel_m > 0.0:
			return out # the channels of a catalyst are straight
		var bend: Array[int] = []
		var axis := Vector3.ZERO # sum of the turns so far, as a rotation vector
		for i in range(1, pts.size() - 1):
			var before := pts[i] - pts[i - 1]
			var turn := before.angle_to(pts[i + 1] - pts[i])
			if turn < BEND_MIN_RAD:
				continue
			var about := before.cross(pts[i + 1] - pts[i]).normalized() * turn
			# another bend: a straight of a diameter or more between them, or a turn another way
			if not bend.is_empty() and (_run(bend[-1], i) > 2.0 * radii[i] or axis.angle_to(about) > BEND_PLANE_RAD):
				_add_bend(out, bend)
				bend.clear()
				axis = Vector3.ZERO
			bend.append(i)
			axis += about
		_add_bend(out, bend)
		return out

	func _run(from: int, to: int) -> float:
		var length := 0.0
		for i in range(from, to):
			length += pts[i].distance_to(pts[i + 1])
		return length

	func _add_bend(out: PackedFloat64Array, bend: Array[int]) -> void:
		if bend.is_empty():
			return
		var angle := 0.0
		var diameter := 0.0
		for i in bend:
			angle += (pts[i] - pts[i - 1]).angle_to(pts[i + 1] - pts[i])
			diameter += 2.0 * radii[i] / bend.size()
		var k := ExhaustLayout.bend_loss(rad_to_deg(angle), _run(bend[0], bend[-1]) / angle / maxf(diameter, 1.0e-6))
		for i in bend:
			out[i] = k * (pts[i] - pts[i - 1]).angle_to(pts[i + 1] - pts[i]) / angle

	# Mean cross-section, weighted by length (a cone averages r1² + r1·r2 + r2²).
	func area_m2(of := radii) -> float:
		var sum := 0.0
		var len_sum := 0.0
		for i in pts.size() - 1:
			var seg := pts[i].distance_to(pts[i + 1])
			var r1 := of[i] / M
			var r2 := of[i + 1] / M
			sum += seg * (r1 * r1 + r1 * r2 + r2 * r2) / 3.0
			len_sum += seg
		return PI * sum / maxf(len_sum, 1e-9)


var pipes: Array[Pipe] = []
var balance_pipe := PackedVector3Array()
var long_merge := false # a real-length 4-1 collector, drawn with four stubs
var insert_area_m2 := 0.0
var insert_length_m := 0.0
var sleeve_m := 0.0
# The box silencer's fittings (Panigale V4), empty on every other bike: the rear headers its slotted cover follows, and the valve motor.
var cover_pipes: Array[int] = []
var valve_servo := Vector3.INF
var r1 := false # the YZF-R1/R1M's own system, drawn by ExhaustR1MModel
var r1_box := false
var r1_factory_mounts := false
var r1_box_origin := Vector3.ZERO
var r6 := false # the YZF-R6's own side silencer and heat shield
var black := false # the whole system is finished in black (Sportster 883)
# Placement-anchor verdict (t_05f22338). {} when no anchors were given (the automatic layout is not judged here).
# With anchors: {"ok": bool, "errors": [String], "legs": {pipe_name: {"bend": {...}, "ground": {...}, "rear_tyre": {...}}}}.
# A failed leg is reported with its numbers; the geometry is never silently rerouted or the parts teleported.
# Full-bike clearance (frame capsules, engine castings, tank, front tyre) is ExhaustClearance.check's job — it needs the
# scene nodes; this report covers what the pure geometry knows: bend radius, ground, rear tyre envelope.
var anchor_report := {}


# A side each for an inline bike: the front half of the cylinders into one silencer, the other half into a second.
# A six does this from the factory (Honda CBX: 6 into 2), so "by_count" means two for a six and one otherwise.
static func twin_outlets(spec: EngineSpec) -> bool:
	return spec.vehicle_type != "car" and spec.stroke_type != "two_stroke" and spec.cylinders >= 2 \
			and (spec.exhaust_outlets == "twin" or (spec.exhaust_outlets == "by_count" and spec.layout == "inline" and spec.cylinders == 6))

static func can_dimensions(spec: EngineSpec, style: String) -> Vector2:
	var part := LIBRARY.component("muffler_style", style)
	if LIBRARY.model("muffler_style", style) == "r1m":
		return Vector2(ExhaustR1M.can_length(), ExhaustR1M.CAN_AREA_R * Units.MM_TO_SCENE)
	var length := spec.muffler_length_mm if spec.muffler_length_mm > 0.0 else float(part.get("length_mm", 380.0))
	var radius := spec.muffler_diameter_mm * 0.5 if spec.muffler_diameter_mm > 0.0 else float(part.get("radius_mm", 55.0))
	return Vector2(length, radius) * Units.MM_TO_SCENE


# A V twin with its own pipe and silencer for each cylinder, both down the right side (Sportster 883).
static func stacked_outlets(spec: EngineSpec) -> bool:
	return spec.vehicle_type != "car" and spec.layout == "V" and spec.cylinders == 2 and spec.exhaust_outlets == "twin"


# A V4 with a header per bank and its stock silencer in a box under the engine (Panigale V4).
static func box_silencer(spec: EngineSpec) -> bool:
	return spec.vehicle_type != "car" and spec.layout == "V" and spec.cylinders == 4 and spec.exhaust_route != "side" \
			and spec.muffler_style == "stock" and resolve_header(spec) == "4-2-1"


# Where a V's rear header lands after its slope down and back from over the swingarm's front cross tube.
static func v_foot_z(crank: Vector3, radius: float, run_y: float, drop_z: float) -> float:
	return drop_z - 0.5 * (crank.y + 0.55 + radius + FIT_GAP - run_y)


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
	var generated_ports := ports.is_empty()
	var mounted := not generated_ports and spec.vehicle_type != "car"
	if mounted and rear_axle_span > 0.0:
		tyre_r = axle.y - ground_y
	if generated_ports:
		ports = []
		var pitch := spec.bore_mm * Units.MM_TO_SCENE * spec.cylinder_pitch_factor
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
			var direction := port_directions[i] if i < port_directions.size() else Vector3.ZERO
			ExpansionChamber.add_to(chambers, ports[i], i, chamber_m, direction)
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
	# The dyno's synthetic ports have no chassis. Keep its standard test
	# routing independent of the mounted bike's available packaging space.
	var underbody := mounted and spec.exhaust_route != "side" and not anchored_col
	# The anchor's part identity picks the can geometry; without an anchor it is the spec's muffler_style.
	var can_style := spec.muffler_style
	if anchored_can and can_anchor.has("part"):
		can_style = str(can_anchor["part"])
		if LIBRARY.component("muffler_style", can_style).is_empty():
			anchor_errors.append("muffler part '%s' unknown — stock dimensions used" % can_style)
	if LIBRARY.component("muffler_style", can_style).is_empty():
		can_style = "stock"
	var ninja_slip_on := can_style == "sport" and spec.sport_muffler_model == NINJA_SLIP_ON \
			and spec.vehicle_type != "car" and spec.layout == "inline" and spec.cylinders == 2 \
			and spec.exhaust_route == "side" and not twin_outlets(spec) and spec.catalytic_converter \
			and spec.header == "stock" and not spec.r1_exhaust and spec.exhaust_header_model != "r1m" \
			and spec.exhaust_catalyst_model != "r1m"
	# only the three cans that exist as a low chamber can take that route
	# the Panigale's box carried over to a bike whose headers all leave forwards: its own shell, whatever muffler is picked
	var borrowed_box := mounted and spec.exhaust_route == "ducati_box" and spec.layout != "V" and not anchored_col and not anchored_can
	underbody = underbody or borrowed_box
	var can_size := can_dimensions(spec, can_style)
	can_style = LIBRARY.model("muffler_style", can_style)
	if ninja_slip_on:
		can_style = NINJA_SLIP_ON
		can_size = Vector2(NINJA_SLIP_ON_FRONT_MM + NINJA_SLIP_ON_SLEEVE_MM + NINJA_SLIP_ON_REAR_MM,
				NINJA_SLIP_ON_HEIGHT_MM * 0.5) * Units.MM_TO_SCENE
	var muffler_len := can_size.x
	var muffler_radius := can_size.y
	var low_y := ground_y + GROUND_CLEARANCE + CAT_R # the pipes run under the engine, their lowest point at the ground clearance
	if mounted: # only a built bike has the clutch cover that hangs where this run would be
		low_y -= spec.exhaust_drop_mm * Units.MM_TO_SCENE
	var centre_x := 0.0
	for p in ports:
		centre_x += p.x / n
	var hdr := resolve_header(spec)
	var sec_pairs := hdr == "4-2-1" and n >= 3
	var long_primaries := hdr != "stock"
	# the collector point: close under the engine for the stock manifold, further back for a long-primary header
	var collector := Vector3(centre_x - 0.35, low_y, crank.z + (-1.1 if sec_pairs else (-0.9 if long_primaries else 0.1)))
	if underbody:
		# Keep the hot catalyst beside the centreline, then run straight aft.
		collector.x = -0.72
	if anchored_col:
		# the user placed it: engine-local metres -> scene, origin at the crank centre. No heuristic may move it afterwards.
		collector = crank + (col_pos as Vector3) * M
		if col_anchor.has("part") and str(col_anchor["part"]) != "stock":
			anchor_errors.append("collector part '%s' unknown — stock collector geometry used" % str(col_anchor["part"]))
	# A V's collector is downstream of every port: behind the rear bank's drop, so all pipes reach it heading rearward.
	var v_bike := mounted and spec.layout == "V"
	var back_corner := GearboxModel.lower_rear_corner(crank, spec) if mounted else Vector2.ZERO
	var bore_r := spec.header_primary_mm * 0.005 if spec.header_primary_mm > 0.0 else PRIMARY_R
	var v_bend := maxf(bore_r * 2.5, 0.45)
	var v_drop_z := 0.0
	if v_bike:
		v_drop_z = back_corner.y - bore_r - FIT_GAP
		for port in ports:
			if port.z < crank.z - 0.4:
				v_drop_z = minf(v_drop_z, port.z - 0.45)
		# behind the swingarm's front cross tube (radius 0.2), not through it
		if not is_nan(Drivetrain.swingarm_pivot_z):
			v_drop_z = minf(v_drop_z, Drivetrain.swingarm_pivot_z - 0.2 - bore_r - FIT_GAP)
		if not anchored_col:
			collector.z = v_foot_z(crank, bore_r, low_y, v_drop_z) - v_bend
	if not anchored_col:
		collector.z -= spec.collector_back_mm * Units.MM_TO_SCENE # longer headers: the merge moves rearward
	# the pipe must be out beside the tyre before it reaches the tyre's front edge, so with little room (a long header
	# puts the collector far back) the whole run moves out to the side early
	# the canister has to clear the hub, not just the tyre: the axle nut and washer stand ~23 mm proud of the sidewall
	# on a real bike, so the can is placed outboard of them rather than outboard of the tyre.
	var rear_half := TYRE_HALF_WIDTH
	if spec.rear_tire_width_mm > 0.0:
		rear_half = spec.rear_tire_width_mm * 0.005 # mm width -> scene half width: w/2, and 1 mm = 0.01 units
	var hub_out := maxf(rear_half + HUB_PROUD, rear_axle_span + 0.1)
	# A V's rear drop pushes everything back to the tyre. Where that leaves no room for a low chamber ahead of it, the can goes
	# beside the wheel, and so do the header lanes, collector and catalyst.
	if v_bike and underbody and collector.z - 0.8 - (axle.z + tyre_r + 0.52) < 0.75:
		underbody = false
	if v_bike and not underbody and not anchored_col:
		collector.x = minf(collector.x, -(rear_half + FIT_GAP + maxf(CAT_R, bore_r + (0.0 if sec_pairs else (n - 1) * (bore_r + FIT_GAP * 0.5)))))
	var muffler_x := -(hub_out + muffler_radius + 0.12)
	var tyre_front_z := axle.z + sqrt(maxf(tyre_r * tyre_r - (low_y - axle.y) * (low_y - axle.y), 0.0))
	if rear_axle_span > 0.0:
		# Account for the spindle end, the nut and the strap around the muffler.
		muffler_x = minf(muffler_x, -(hub_out + muffler_radius * 1.04 + 0.14 + FIT_GAP))
	# catalyst axial length: generic 155 mm, or the per-bike ESTIMATE override (SC82 = 155 + 10 mm documented delta)
	var cat_len := 1.55
	if spec.catalyst_length_mm > 0.0:
		cat_len = spec.catalyst_length_mm * Units.MM_TO_SCENE
	# A low chamber needs room between the gearbox and the leading edge of
	# the tyre. Keep the inlet close to the centreline and use a short neck.
	var welded := underbody and sec_pairs and spec.layout == "inline" and n == 4 and spec.catalytic_converter
	var neck := 0.58 if welded else (0.38 if underbody else (0.55 if v_bike else 0.7)) # a V's merge is already far back
	if welded:
		collector.z += 0.20 # keep the converter station fixed
	if underbody and spec.catalyst_length_mm <= 0.0:
		cat_len = 0.60 if v_bike else 0.80
	if underbody and v_bike:
		neck = 0.2
	# A real 4-1 collector is about five pipe diameters long (Vibrant 10308), and it runs rearward from the merge.
	if spec.layout == "inline" and spec.vehicle_type != "car" and hdr == "4-1" and n >= 4 and not anchored_col and not underbody:
		layout.long_merge = true
		# The merge sits 55 mm further back, clear of the sump, so the upper stubs have room to rise into the collector.
		# Where the run is central, the collector is no longer than leaves it ahead of the rear tyre; where the rule
		# below already takes it outboard, it gets its full length.
		var central := collector.z - (neck + cat_len) - (tyre_front_z + 0.3) >= 1.2
		var full := 10.0 * bore_r - 0.55
		collector.z -= 0.55
		if not spec.gear_ratios.is_empty(): # two over two at the mouth: the upper pair must pass under the gearbox case
			collector.y = minf(collector.y, GearboxModel.lower_rear_corner(crank, spec).x - 2.2 * bore_r - FIT_GAP)
		neck = clampf(collector.z - cat_len - (tyre_front_z + 0.3) - 1.21, 0.5, full) if central else full
	var run_back := (neck if n > 1 else 0.0) + cat_len
	var integrated := underbody and not anchored_can and spec.catalytic_converter and (v_bike or spec.underbody_joint == "integrated")
	if integrated and not v_bike:
		# Keep the wide chamber behind the crankcase. Take up the distance
		# in the narrow upstream runners before the converter.
		var extra := maxf(0.0, collector.z - run_back - (crank.z - 2.35))
		if n > 1 and not welded:
			neck += extra
			run_back += extra
		else:
			collector.z -= extra
	if underbody and not v_bike:
		var inlet_z := collector.z - run_back
		if not integrated:
			inlet_z = minf(inlet_z - 0.28, crank.z - 2.35)
		# Where a short swingarm leaves little room for the outlet elbow,
		# put the outlet outside the sidewall before turning rearward.
		if inlet_z - (axle.z + tyre_r) < 1.40:
			collector.x = minf(collector.x, -rear_half - tail_radius(spec) - 2.0 * FIT_GAP)
	if not underbody and not anchored_col and not v_bike and collector.z - run_back - (tyre_front_z + 0.3) < 1.2:
		collector.x = muffler_x * 0.8

	if v_bike and not underbody and not anchored_col:
		collector.x = minf(collector.x, muffler_x * 0.8)

	var groups: Array = [range(n)]
	if sec_pairs:
		groups = [range(ceili(n / 2.0)), range(ceili(n / 2.0), n)]
	# The 2017 BN6 stocks the outer primaries (1/4) and inner primaries (2/3) into the two secondaries; the
	# common builder's adjacent pairing is the wrong 4-2-1 for this exhaust. The BN6 photographs show the
	# two secondaries stacked and entering the box one above the other, not the common side-by-side lanes.
	if mounted and ExhaustR6.fitted(spec) and sec_pairs and n == 4:
		groups = [[0, 3], [1, 2]]
	# V4 (Desmosedici Stradale): cylinder indices INTERLEAVE the banks — odd cylinders
	# (1, 3) are the rear bank, even (2, 4) the front (engine_model.gd cylinder layout,
	# firing_orders.gd V4 table). Adjacent pairing would merge each crankpin pair — one
	# cylinder per bank — so the two primaries of a secondary cross the valley. The stock
	# V4 pairs WITHIN each bank, two secondaries, one collector. Front bank first.
	if spec.layout == "V" and sec_pairs:
		if mounted:
			groups = [range(n).filter(func(i): return ports[i].z >= crank.z), range(n).filter(func(i): return ports[i].z < crank.z)]
			if groups[0].is_empty() or groups[1].is_empty():
				groups = [range(n).filter(func(i): return i % 2 == 0), range(n).filter(func(i): return i % 2 != 0)]
		elif n == 4:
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
	if spec.collector_mm > 0.0:
		collector_r = spec.collector_mm * 0.005
	var primary_y := low_y
	var bypass_pan := false
	var keep_clear := CAT_R if spec.catalytic_converter else collector_r
	if mounted:
		var bore := spec.bore_mm * Units.MM_TO_SCENE
		var shaft := (spec.crank_pin_count() - 1) * bore * spec.cylinder_pitch_factor + spec.crank_ends_mm * Units.MM_TO_SCENE
		var pan := _sump_bounds(spec, crank, shaft)
		# A wide low sump can leave room for the primaries but not the catalyst.
		# Move the automatic collector outboard before the under-engine run.
		var first_shell_z := collector.z - (neck if n > 1 else 0.0)
		var below_pan := low_y + collector_r + FIT_GAP > pan.position.y and collector.z + collector_r >= pan.position.z
		var below_cat := low_y + keep_clear + FIT_GAP > pan.position.y and first_shell_z + keep_clear >= pan.position.z
		if not anchored_col and (below_pan or below_cat):
			var side := pan.position.x
			var case_bottom := crank.y - EngineModel.crankcase_reach(spec)
			if low_y + keep_clear + FIT_GAP > case_bottom:
				side = -shaft * 0.5 - bore * 0.25
			collector.x = minf(collector.x, side - keep_clear - FIT_GAP)
			bypass_pan = true
		var underside := pan.position.y
		if spec.balancer_kg > 0.0:
			var shaft_offset := EngineModel.balance_offset(spec).rotated(Vector3.RIGHT, deg_to_rad(spec.slant_deg))
			var sweep := EngineSpec.BALANCER_RADIUS * M + EngineModel.BALANCER_WEIGHT_RADIUS
			underside = minf(underside, crank.y + shaft_offset.y - sweep)
		if not anchored_col and not sec_pairs and n > 2 and underside < ground_y + GROUND_CLEARANCE + 2.0 * radius:
			# A broad 4-1 bundle cannot stack between the rotating weight
			# and the road. Move its merge beyond the edge of the sump.
			collector.x = minf(collector.x, pan.position.x - keep_clear - FIT_GAP)
		primary_y = clampf(underside - radius - FIT_GAP, ground_y + GROUND_CLEARANCE + radius, low_y)
	if layout.long_merge: # the run under the sump stays no higher than the merge, or it humps into the oil filter
		primary_y = minf(primary_y, collector.y)
	# The R1M system brings its own headers, box and can, so it wins over the bike's own twin/stacked/box layout:
	# that is what lets the Exhaust page fit it to any four-stroke bike, not just the inline four it came on.
	if mounted and ExhaustR1M.fitted(spec) and not anchored_col and not anchored_can:
		ExhaustR1M.add(layout, spec, ports, port_directions, crank)
		return layout
	# whatever the muffler position says: two separate pipes have no room under a V, ahead of the rear tyre
	if mounted and stacked_outlets(spec) and not anchored_col and not anchored_can:
		_stacked(layout, spec, ports, port_directions, crank, minf(primary_y, back_corner.x - radius - FIT_GAP), v_drop_z, axle, rear_half,
				muffler_x, can_style, muffler_len, muffler_radius, radius)
		return layout
	if mounted and twin_outlets(spec) and not anchored_col and not anchored_can:
		_twin(layout, spec, ports, port_directions, crank, primary_y, axle, hub_out, can_style, muffler_len, muffler_radius, radius, collector_r, v_drop_z, ground_y, tyre_r)
		return layout
	if borrowed_box or (mounted and box_silencer(spec) and LIBRARY.model("exhaust_catalyst_model", spec.exhaust_catalyst_model) != "r1m" and not anchored_col and not anchored_can):
		_box(layout, spec, ports, port_directions, crank, axle, tyre_r, radius, collector_r)
		return layout
	if v_bike:
		_v_headers(layout, ports, port_directions, groups, collector, radius, secondary_r, crank,
			minf(primary_y, back_corner.x - radius - FIT_GAP), v_drop_z, v_bend)
		groups = [] if sec_pairs else [range(n)]
	var group_ends: Array[Vector3] = []
	var group_list: Array = groups if not v_bike else []
	for gi in group_list.size():
		var g: Array = group_list[gi]
		var gx := 0.0
		for idx in g:
			gx += ports[idx].x / g.size()
		# a group merges just ahead of the collector point when it is a pair, or at the collector point itself
		var merge := collector if groups.size() == 1 else Vector3(lerpf(gx, collector.x, 0.5), low_y + 0.1, crank.z - 0.5)
		if mounted and spec.layout == "inline" and groups.size() > 1 and not anchored_col:
			# Share the lateral offset between the runners and secondaries.
			# Keep each Y low and allow a long, rearward secondary approach.
			merge.z = crank.z - 0.22
			merge.y = maxf(primary_y, ground_y + GROUND_CLEARANCE + secondary_r)
		if mounted and ExhaustR6.fitted(spec) and groups.size() > 1 and not anchored_col:
			# BN6: the 1/4 outer pair and 2/3 inner pair finish on the centreline, stacked one above the
			# other at the box front inlets. Group 0 is the outer/lower pair, group 1 the inner/upper pair.
			var box_y := crank.y + ExhaustR6.BOX_CENTER_UP * Units.MM_TO_SCENE
			merge.x = 0.0
			merge.y = box_y + (-ExhaustR6.PAIR_STACK_Y if gi == 0 else ExhaustR6.UPPER_STACK_Y) * Units.MM_TO_SCENE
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
			if banked and (not mounted or spec.layout == "V"):
				out_x = signf(p.x) * 0.18
			var r6_primary := mounted and ExhaustR6.fitted(spec)
			var r6_outboard := signf(p.x) * ExhaustR6.PRIMARY_OUTBOARD if r6_primary else 0.0
			var ctrl := [
				p,
				# the pipe leaves the port tucked inboard: a forward bulge here walks into the front brake hose
				p + Vector3(-signf(p.x) * 0.12, -0.10, face_z * 0.30),
			]
			if idx < port_directions.size() and port_directions[idx].length_squared() > 0.5:
				ctrl[1] = p + port_directions[idx].normalized() * 0.30
			# Carry the port spacing down the front of an inline block.
			# Draw the pipes together at the lower bend, then into each Y.
			var straight_drop := mounted and spec.layout == "inline"
			var drop_x := p.x if straight_drop else lerpf(p.x, merge.x, 0.1) + out_x
			var elbow_x := lerpf(p.x, merge.x, 0.32) if straight_drop else lerpf(p.x, merge.x, 0.35) + out_x * 0.6
			if r6_primary:
				drop_x += r6_outboard
				elbow_x += r6_outboard * 0.6
			var reach := 0.80 if mounted and spec.layout == "V" else 0.85
			var tuck := spec.header_drop_back_mm * Units.MM_TO_SCENE if straight_drop else 0.0
			var drop_y := 0.85
			if r6_primary:
				reach = ExhaustR6.PRIMARY_FORWARD_REACH
				drop_y = ExhaustR6.PRIMARY_DROP
			ctrl.append(Vector3(drop_x, p.y - drop_y, p.z + face_z * reach - tuck))
			var rise := 0.0 if mounted and banked and sec_pairs else 0.15
			var second_reach := ExhaustR6.PRIMARY_FORWARD_SECOND if r6_primary else 0.6
			ctrl.append(Vector3(elbow_x, primary_y + rise, p.z + second_reach - tuck))
			if straight_drop and spec.header_balance_pipe and sec_pairs:
				layout.balance_pipe.append(ctrl[2])
			var approach_x := lerpf(p.x, merge.x, 0.8)
			if mounted and g.size() > 1:
				var rank := float(g.find(idx)) - float(g.size() - 1) * 0.5
				approach_x = merge.x + rank * (2.0 * radius + FIT_GAP)
				if straight_drop and sec_pairs and not anchored_col:
					approach_x += (gx - merge.x) * 0.35
			elif bypass_pan:
				approach_x = merge.x
			# the further a runner has to move sideways, the longer its run into the merge (no sharp elbow at the collector)
			ctrl.append(Vector3(approach_x, primary_y, minf(merge.z + maxf(0.5, 1.1 * absf(approach_x - merge.x)), p.z + 0.1)))
			ctrl.append(merge)
			var points := _spline(ctrl)
			if idx < port_directions.size() and port_directions[idx].length_squared() > 0.5:
				points[1] = p + port_directions[idx].normalized() * points[1].distance_to(p)
			var pipe := _pipe("primary %d" % (idx + 1), "primary", points, radius)
			pipe.cyl = idx
			layout.pipes.append(pipe)

	# The 2017 R6 brings a wide twin-catalyst box and its own EXUP outlet: keep the four common primaries and build the
	# R6 secondaries, box and can here, before the common secondaries would merge into one collector.
	if mounted and ExhaustR6.fitted(spec) and not anchored_col and not anchored_can:
		ExhaustR6.add_box(layout, spec, crank, group_ends, secondary_r)
		return layout
	var feed: Array[int] = []
	for i in layout.pipes.size():
		# (a V's secondaries are already built: only unfed ends go on to the collector)
		if not layout.pipes.any(func(p): return i in p.feeders):
			feed.append(i)
	if groups.size() > 1:
		var secondaries: Array[int] = []
		for gi in groups.size():
			var a: Vector3 = group_ends[gi]
			var secondary_mid := a.lerp(collector, 0.5) + Vector3(0.0, -0.03, 0.0)
			if mounted and spec.layout == "inline" and not anchored_col:
				secondary_mid = a.lerp(collector, 0.5)
			var pipe := _pipe("secondary %d" % (gi + 1), "secondary", _spline([a, secondary_mid, collector]), secondary_r)
			if welded:
				# Preserve two separate bores up to the face of the stamping.
				var socket := collector + Vector3.RIGHT * (2 * gi - 1) * secondary_r
				var lead := Vector3.FORWARD * (a.z - socket.z) * 0.34
				for j in pipe.pts.size():
					pipe.pts[j] = a.bezier_interpolate(a.lerp(socket, 0.38), socket - lead, socket, float(j) / (pipe.pts.size() - 1))
				pipe.pts[-2] = socket - lead * 0.18
			elif mounted and spec.layout == "inline" and not anchored_col and absf(collector.x - a.x) > 0.8 * absf(collector.z - a.z):
				# more sideways than rearward: one even S that leaves and arrives along the bike, not an elbow at the collector
				var lead := Vector3.FORWARD * (a.z - collector.z) * 0.4
				for j in pipe.pts.size():
					pipe.pts[j] = a.bezier_interpolate(a + lead, collector - lead, collector, float(j) / (pipe.pts.size() - 1))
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
		var pipe := _pipe("collector", "collector", PackedVector3Array([start, start + back * neck]), collector_r)
		if welded:
			pipe.socket_radius = secondary_r
			pipe.radii[0] = sqrt(2.0) * secondary_r
			pipe.radii[1] = CAT_R
		pipe.feeders = feed
		layout.pipes.append(pipe)
		feed = [layout.pipes.size() - 1]
		start += back * neck

	# catalytic converter: a short fat canister in the line. An aftermarket full system leaves it out (catalytic_converter = false):
	# the mid pipe then runs straight on from the collector over the same distance, with no canister and none of its loss.
	var cat_end := start + back * cat_len
	if mounted and spec.exhaust_route == "side" and spec.exhaust_outlets != "twin" and LIBRARY.model("exhaust_catalyst_model", spec.exhaust_catalyst_model) == "r1m" and spec.catalytic_converter and not anchored_can:
		ExhaustR1M.add_box_and_can(layout, spec, feed, crank + start - ExhaustR1M.at(crank, 0, ExhaustR1M.FACE, -190))
		return layout
	var mid_feeders: Array[int] = []
	var mid_start: Array[Vector3] = [cat_end, cat_end + back * 0.3]
	if spec.catalytic_converter:
		# the canister profile scales with the axial length override (shape fractions of the generic 155 mm part)
		var cs := cat_len / 1.55
		var cat := _axial("catalyst", "catalyst", start, back, [0.0, 0.25 * cs, 0.3 * cs, 1.25 * cs, 1.3 * cs, cat_len],
				[collector_r, CAT_R, CAT_R, CAT_R, CAT_R, collector_r])
		cat.loss = CAT_LOSS
		cat.channel_m = CAT_CHANNEL_M
		if welded:
			cat.radii[0] = CAT_R
		cat.feeders = feed
		layout.pipes.append(cat)
		mid_feeders = [layout.pipes.size() - 1]
	else:
		mid_start.push_front(start)
		mid_feeders.assign(feed)

	if underbody and not anchored_can:
		var inlet_z := cat_end.z if integrated else minf(cat_end.z - 0.28, crank.z - 2.35)
		var clearance := 0.15 if absf(cat_end.x) > rear_half + tail_radius(spec) + FIT_GAP else 0.52
		var drop := low_y + 0.4 - axle.y
		var reach := sqrt(maxf(0.0, tyre_r * tyre_r - drop * drop)) if v_bike else tyre_r
		var available := inlet_z - (axle.z + reach + clearance)
		# the R1M can only exists as a raised side silencer, so down here that bike gets the stock chamber
		var low_style := "stock" if can_style == "r1m" else can_style
		var low_size := can_dimensions(spec, low_style) if low_style != can_style else can_size
		var chamber := low_style in ["stock", "sport", "short"]
		if available >= (0.75 if chamber else low_size.x):
			var length := minf(available, 2.25 * low_size.x / MUFFLER_LEN)
			var volume := spec.underbody_volume_l if low_style == "stock" else 0.0
			var inlet := Vector3(cat_end.x, low_y + (0.08 if volume > 0.0 else -0.02), inlet_z)
			if integrated:
				# The shell opens straight into the chamber without a reducer.
				layout.pipes[-1].radii[-1] = CAT_R
				inlet = cat_end
			var join := cat_end if spec.catalytic_converter else start
			var bore := CAT_R if integrated else collector_r
			if chamber:
				_add_underbody(layout, mid_feeders, join, inlet, bore, length, low_size.y, volume, rear_half, tail_radius(spec))
			else:
				_append_can(layout, mid_feeders, join, inlet, Vector3.FORWARD, bore, low_style, low_size, tail_radius(spec))
			if spec.db_killer and low_style != "none":
				_fit_db_killer(layout, spec)
			return layout

	# the muffler sits beside the rear tyre, rising a little toward the back — unless the user placed it
	var dir := Vector3(0.0, MUFFLER_RISE, -1.0).normalized()
	var m0 := Vector3(muffler_x, low_y + 0.3, minf(axle.z + tyre_r + 0.1, cat_end.z - (0.5 if v_bike else 1.2)))
	if mounted and not anchored_can:
		# Aim the can at the rear hub height, with the hanger above the inlet.
		dir = Vector3(0.0, clampf((axle.y - m0.y) / muffler_len + 0.12, 0.25, 0.48), -1.0).normalized()
		if ninja_slip_on:
			# Side projection of the installed sleeve in the installation photos.
			dir = Vector3(0.0, sin(deg_to_rad(32.0)), -cos(deg_to_rad(32.0)))
			# Tuck the narrower hexagonal can inboard of the generic round-can lane.
			m0.x = move_toward(m0.x, 0.0, 20.0 * Units.MM_TO_SCENE)
	if anchored_can:
		m0 = crank + (can_pos as Vector3) * M
		dir = _anchor_axis(can_anchor, "axis", dir, anchor_errors, "muffler")
	var mid_pts: Array[Vector3] = mid_start.duplicate()
	mid_pts.append_array([
		Vector3(lerpf(cat_end.x, m0.x, 0.55), low_y + 0.08, lerpf(cat_end.z, m0.z, 0.55)),
		m0 - dir * 0.5,
		m0,
	])
	var mid_curve: PackedVector3Array
	if not anchored_col and not anchored_can:
		# Short links can put the two middle spline controls almost abreast,
		# folding the tube back on itself. A single curve leaves and arrives
		# tangent to the fittings, with handles proportional to the available run.
		var handle := (cat_end.z - m0.z) * 0.4
		if not spec.catalytic_converter:
			mid_curve.append(start)
		for i in 25:
			mid_curve.append(cat_end.bezier_interpolate(cat_end + back * handle, m0 - dir * handle, m0, i / 24.0))
	else:
		mid_curve = _spline(mid_pts)
	var mid := _pipe("mid pipe", "mid", mid_curve, collector_r)
	mid.feeders = mid_feeders
	layout.pipes.append(mid)

	var pieces := _ninja_slip_on(m0, dir, collector_r, muffler_len, spec.slip_on_insert_length_mm) if ninja_slip_on \
			else _can_and_tail(can_style, m0, dir, collector_r, muffler_radius, muffler_len, tail_radius(spec))
	for piece in pieces:
		piece.feeders = [layout.pipes.size() - 1]
		layout.pipes.append(piece)
	var muffler := layout.pipes[-2]
	if can_style == "stock" and spec.silencer_core == "three_chamber":
		_three_chamber(muffler, layout.pipes[-1])
	# The insert sits inside the visible tail. Keep the stock header,
	# catalyst and exterior dimensions when fitting a replacement core.
	if can_style == "stock" and spec.slip_on_outlet_mm > 0.0 and spec.slip_on_sleeve_mm > 0.0:
		var bore_m := minf(spec.slip_on_outlet_mm * 0.001, 2.0 * TAIL_R / M)
		layout.insert_area_m2 = PI * bore_m * bore_m * 0.25
		layout.insert_length_m = spec.slip_on_insert_length_mm * 0.001 if spec.slip_on_insert_length_mm > 0.0 else TAIL_LEN / M
		layout.sleeve_m = minf(spec.slip_on_sleeve_mm * 0.001, muffler.length_m())
	if spec.db_killer and can_style != "none" and not ninja_slip_on:
		_fit_db_killer(layout, spec)
	if not col_anchor.is_empty() or not can_anchor.is_empty():
		# report whenever an anchor was SUPPLIED — a malformed one keeps automatic geometry but still owes its errors.
		# The bend gate is relative to the automatic design, so build the anchor-free reference once (its own anchor
		# dicts are empty, so this recurses exactly one level). duplicate() is shallow but the build only reads.
		var auto_spec := spec.duplicate()
		auto_spec.exhaust_anchors = {}
		var auto_ports: Array[Vector3] = []
		if not generated_ports:
			auto_ports = ports
		var auto_layout := build(auto_spec, auto_ports, crank, ground_y, axle, port_directions, rear_axle_span, car)
		layout.anchor_report = _check_anchors(layout, auto_layout, ground_y, axle, tyre_r, rear_half, anchor_errors)
	return layout


# The silencer and its outlet, in gas-flow order. radii is what the gas sees, so each type sounds and flows by its own shape:
# chambered has two boxes and a neck, a megaphone is an open cone, and the others keep the pipe's bore as a perforated core with glass
# fibre between it and the case. ESTIMATE: no maker publishes the inside of a stock can, and many have baffles as well.
static func _can_and_tail(style: String, start: Vector3, dir: Vector3, inlet_r: float, radius: float, length: float, outlet_r := TAIL_R) -> Array[Pipe]:
	if style == "r1m" and is_equal_approx(outlet_r, TAIL_R):
		outlet_r = ExhaustR1M.TAIL_BORE * Units.MM_TO_SCENE
	var at: Array = [0.0, 0.4, 0.42, length - 0.42, length - 0.4, length]
	var radii: Array = [inlet_r, radius, radius, radius, radius, MUFFLER_OUTLET]
	var shell: Array = []
	var tail_r := minf(outlet_r, radius * 0.9)
	radii[-1] = clampf(tail_r * 1.3, MUFFLER_OUTLET, maxf(MUFFLER_OUTLET, radius)) # the end plate opens round the outlet
	var tail_at := length - TAIL_RECESS
	var tail_len := TAIL_RECESS + TAIL_LEN
	var packed := style not in CANLESS and style != "chambered"
	if packed:
		shell = radii
		radii = [inlet_r, inlet_r, inlet_r, inlet_r, inlet_r, tail_r]
	match style:
		"chambered":
			at = [0.0, 0.4, 0.42, length * 0.45, length * 0.45 + 0.02, length * 0.55, length * 0.55 + 0.02, length - 0.42, length - 0.4, length]
			radii = [inlet_r, radius, radius, radius, inlet_r, inlet_r, radius, radius, radius, radii[-1]]
			shell = [inlet_r, radius, radius, radius, radius, radius, radius, radius, radius, radii[-1]]
		"megaphone", "none":
			# the open mouth is the outlet: the "tail" is only its lip
			var mouth := radius if style == "megaphone" else inlet_r
			at = [0.0, length * 0.5, length]
			radii = [inlet_r, (inlet_r + mouth) * 0.5, mouth]
			tail_r = mouth
			tail_at = length - 0.02
			tail_len = 0.1
	var can := _axial("muffler", "muffler", start, dir, at, radii)
	can.shell_radii = PackedFloat32Array(shell)
	can.style = style
	can.loss = BARE_LOSS if style in CANLESS else MUFFLER_LOSS
	if packed:
		can.pack_m = radius / M
	var tail := _axial("tailpipe", "tail", start + dir * tail_at, dir, [0.0, tail_len], [tail_r, tail_r])
	if style == "r1m":
		var end := start + dir * length
		tail.pts = PackedVector3Array([end.lerp(start, 0.22), end])
	return [can, tail]

static func _ninja_slip_on(start: Vector3, axis: Vector3, inlet_r: float, length: float, insert_mm: float) -> Array[Pipe]:
	var mm := Units.MM_TO_SCENE
	var radius := NINJA_SLIP_ON_HEIGHT_MM * 0.5 * mm
	var insert_length := clampf(insert_mm, 1.0, NINJA_SLIP_ON_FRONT_MM + NINJA_SLIP_ON_SLEEVE_MM) * mm
	var outlet_r := NINJA_SLIP_ON_OUTLET_MM * 0.5 * mm
	var core_length := length - insert_length
	var can := _axial("Akrapovic silencer", "muffler", start, axis, [0.0, NINJA_SLIP_ON_FRONT_MM * mm, core_length],
			[inlet_r, inlet_r, inlet_r])
	can.shell_radii = PackedFloat32Array([inlet_r, radius, radius])
	can.style = NINJA_SLIP_ON
	can.loss = MUFFLER_LOSS
	# Area-equivalent radius for the native solver's annular packing model.
	can.pack_m = sqrt(0.75 * NINJA_SLIP_ON_WIDTH_MM * NINJA_SLIP_ON_HEIGHT_MM / PI) * 0.001
	var tail := _axial("Akrapovic noise insert", "tail", start + axis * core_length, axis,
			[0.0, insert_length], [outlet_r, outlet_r])
	return [can, tail]


static func _append_can(layout: ExhaustLayout, feeders: Array[int], from: Vector3, inlet: Vector3,
		axis: Vector3, bore: float, style: String, size: Vector2, outlet: float) -> void:
	if not from.is_equal_approx(inlet):
		var mid := _pipe("mid pipe", "mid", PackedVector3Array([from, inlet]), bore)
		mid.feeders = feeders
		layout.pipes.append(mid)
		feeders = [layout.pipes.size() - 1]
	for piece in _can_and_tail(style, inlet, axis, bore, size.y, size.x, outlet):
		piece.feeders = feeders
		layout.pipes.append(piece)
		feeders = [layout.pipes.size() - 1]


# The MT-07's stock can, from an owner who cut one open: catalyst, middle chamber, through a baffle to the rear chamber, through a long tube to the front
# chamber, out through the outlet pipe. ESTIMATE: three equal chambers, and a baffle opening and long tube of the can's inlet bore. The long tube
# crosses the middle chamber and the outlet pipe crosses the middle and rear ones, so each takes its room out of them.
static func _three_chamber(can: Pipe, tail: Pipe) -> void:
	var third := can.length_m() / 3.0
	var inlet := can.radii[0] / M
	var outlet := tail.radii[0] / M
	var shell := can.shell_radii[2] / M
	var middle := sqrt(shell * shell - inlet * inlet - outlet * outlet)
	var rear := sqrt(shell * shell - outlet * outlet)
	can.core = PackedVector2Array([Vector2(third, middle), Vector2(0.02, inlet), Vector2(third, rear), Vector2(third, inlet), Vector2(third, shell)])
	tail.core = PackedVector2Array([Vector2(2.0 * third + tail.length_m() - TAIL_RECESS / M, outlet)])


# The insert narrows the whole outlet tip. The outside of the pipe (shell_radii) stays.
static func _fit_db_killer(layout: ExhaustLayout, spec: EngineSpec) -> void:
	var bore_r := spec.db_killer_mm * 0.005 if spec.db_killer_mm > 0.0 else DB_KILLER_BORE_R
	for pipe in layout.pipes:
		if pipe.kind != "tail":
			continue
		if pipe.shell_radii.is_empty():
			pipe.shell_radii = pipe.radii.duplicate()
		for i in pipe.radii.size():
			pipe.radii[i] = minf(pipe.radii[i], bore_r)


static func tail_radius(spec: EngineSpec) -> float:
	return spec.exhaust_tail_mm * 0.005 if spec.exhaust_tail_mm > 0.0 else TAIL_R


# Two mirrored systems, after the CBX's 6-into-2 (docs/exhaust_references.md): the headers on a side drop down their own
# side of the engine front, run back under it side by side and merge into one collector, catalyst and silencer.
static func _twin(layout: ExhaustLayout, spec: EngineSpec, ports: Array[Vector3], directions: Array[Vector3], crank: Vector3,
		run_y: float, axle: Vector3, hub_out: float, style: String, can_len: float, can_r: float, radius: float, collector_r: float,
		v_drop_z: float, ground_y: float, tyre_r: float) -> void:
	var centre := 0.0
	for p in ports:
		centre += p.x / ports.size()
	var order: Array = range(ports.size())
	var v_engine := spec.layout == "V"
	order.sort_custom(func(a, b): return ports[a].z > ports[b].z if v_engine else ports[a].x < ports[b].x)
	var half := ceili(ports.size() / 2.0)
	var pitch := 2.0 * radius + FIT_GAP
	var back := Vector3(0.0, 0.0, -1.0)
	for side in [-1.0, 1.0]:
		var group: Array = order.slice(0, half) if side < 0.0 else order.slice(half)
		if side < 0.0:
			group.reverse() # both sides run from the innermost cylinder outward, so no header crosses another
		var spread := (group.size() - 1) * 0.5
		var cx: float = centre + side * (spread * pitch + 0.7)
		var meet := Vector3(cx, run_y, crank.z - 1.2 - spec.collector_back_mm * Units.MM_TO_SCENE)
		var z0 := meet.z + 0.3 + 2.8 * spread * pitch
		var feeders: Array[int] = []
		if v_engine:
			meet.z = minf(meet.z, v_foot_z(crank, radius, run_y, v_drop_z) - maxf(radius * 2.5, 0.45))
			var primary_start := layout.pipes.size()
			_v_headers(layout, ports, directions, [group], meet, radius, collector_r, crank, run_y, v_drop_z, maxf(radius * 2.5, 0.45))
			feeders.assign(range(primary_start, layout.pipes.size()))
		for j in (0 if v_engine else group.size()):
			var i: int = group[j]
			var p := ports[i]
			var out := directions[i].normalized() if i < directions.size() and directions[i].length_squared() > 0.5 else Vector3(0.0, -0.4, 1.0).normalized()
			var lip := p + out * 0.45
			var lane: float = cx + side * (j - spread) * pitch
			var pipe := _pipe("primary %d" % (i + 1), "primary",
					_route([p, lip, Vector3(lane, run_y, lip.z + 0.2), Vector3(lane, run_y, z0), meet], maxf(radius * 2.5, 0.45)), radius)
			pipe.cyl = i
			feeders.append(layout.pipes.size())
			layout.pipes.append(pipe)
		var start := meet + back * 0.7
		var collector := _pipe("collector", "collector", PackedVector3Array([meet, start]), collector_r)
		collector.feeders = feeders
		layout.pipes.append(collector)
		var mid_way: Array = [start]
		if spec.catalytic_converter:
			var length := spec.catalyst_length_mm * Units.MM_TO_SCENE if spec.catalyst_length_mm > 0.0 else 1.55
			var cs := length / 1.55
			var cat := _axial("catalyst", "catalyst", start, back, [0.0, 0.25 * cs, 0.3 * cs, 1.25 * cs, 1.3 * cs, length],
					[collector_r, CAT_R, CAT_R, CAT_R, CAT_R, collector_r])
			cat.loss = CAT_LOSS
			cat.channel_m = CAT_CHANNEL_M
			cat.feeders = [layout.pipes.size() - 1]
			layout.pipes.append(cat)
			mid_way = [start + back * length]
		var from: Vector3 = mid_way[0]
		if spec.exhaust_route == "underbody":
			var inlet := Vector3(side * maxf(can_r + FIT_GAP, absf(from.x)), maxf(run_y, ground_y + GROUND_CLEARANCE + can_r), from.z - 0.28)
			if inlet.z - can_len - TAIL_LEN >= axle.z + tyre_r + FIT_GAP:
				_append_can(layout, [layout.pipes.size() - 1], from, inlet, back, collector_r, style, Vector2(can_len, can_r), tail_radius(spec))
				continue
		var can_x: float = side * (hub_out + can_r * 1.04 + 0.14 + FIT_GAP)
		var m0 := Vector3(can_x, run_y + 0.3, minf(axle.z + Drivetrain.tire_outer_radius() + 0.1, from.z - 0.5))
		var dir := Vector3(0.0, clampf((axle.y - m0.y) / can_len + 0.12, 0.25, 0.48), -1.0).normalized()
		var run := minf(1.5, (from.z - m0.z) * 0.4)
		var mid := _pipe("mid pipe", "mid", _route([from, from + back * run, m0 - dir * run, m0], 2.0), collector_r)
		mid.feeders = [layout.pipes.size() - 1]
		layout.pipes.append(mid)
		for piece in _can_and_tail(style, m0, dir, collector_r, can_r, can_len, tail_radius(spec)):
			piece.feeders = [layout.pipes.size() - 1]
			layout.pipes.append(piece)


# Two separate systems down the right side, after the stock Sportster 883 (docs/exhaust_references.md): the front pipe drops
# ahead of the engine and turns back into a silencer under it, the rear one goes over the gearbox case and drops steeply into
# a second silencer that carries on from the end of the first. Each catalyst sits in its silencer's tapered nose.
static func _stacked(layout: ExhaustLayout, spec: EngineSpec, ports: Array[Vector3], directions: Array[Vector3], crank: Vector3,
		run_y: float, drop_z: float, axle: Vector3, rear_half: float, can_x: float, style: String, can_len: float, can_r: float,
		radius: float) -> void:
	var stock := style == "stock"
	if stock:
		can_x += can_r
		can_r = can_r if spec.muffler_diameter_mm > 0.0 else STACKED_CAN_R
		can_x -= can_r
		can_len = can_len if spec.muffler_length_mm > 0.0 else STACKED_CAN_LEN
		layout.black = true
	var x := minf(can_x, -(rear_half + can_r + FIT_GAP + 0.14))
	var over_y := crank.y + 0.55 + radius + FIT_GAP
	var back := Vector3(0.0, 0.0, -1.0)
	var shift := spec.collector_back_mm * Units.MM_TO_SCENE
	var low_y := run_y - 0.08
	var high_y := low_y + can_r + FIT_GAP
	var high_z := minf(axle.z - STACKED_PAST_AXLE + can_len, drop_z - 1.5) - shift # the rear silencer's nose
	for i in ports.size():
		var p := ports[i]
		var front := p.z >= crank.z
		var out := directions[i].normalized() if i < directions.size() and directions[i].length_squared() > 0.5 else Vector3(0.0, -0.4, 1.0 if front else -1.0).normalized()
		var lip := p + out * (0.45 if front else 0.5)
		var meet: Vector3
		var way: Array
		if front:
			meet = Vector3(x, low_y, lip.z - 0.5 - shift)
			way = [p, p + out * 0.12, lip, Vector3(x, low_y, lip.z + 0.2), meet]
		else:
			meet = Vector3(x, high_y, high_z + 0.45)
			way = [p, p + out * 0.12, lip, Vector3(x, maxf(lip.y + 0.15, over_y + 0.4), lerpf(lip.z, drop_z, 0.5)),
					Vector3(x, over_y + 0.3, drop_z - 0.42), Vector3(x, high_y, high_z + 0.8), meet]
		var pipe := _pipe("primary %d" % (i + 1), "primary", _route(way, maxf(radius * 2.5, 0.6)), radius)
		pipe.cyl = i
		pipe.feeders = []
		layout.pipes.append(pipe)
		var nose := meet + back * 0.45
		var collector := _pipe("collector", "collector", PackedVector3Array([meet, nose]), radius)
		collector.feeders = [layout.pipes.size() - 1]
		layout.pipes.append(collector)
		var length := can_len
		if stock:
			length = minf(length, nose.z - (high_z + 1.0 if front else axle.z - STACKED_PAST_AXLE))
		if spec.catalytic_converter:
			var brick := spec.catalyst_length_mm * Units.MM_TO_SCENE if spec.catalyst_length_mm > 0.0 else 1.0
			var cat := _axial("catalyst", "catalyst", nose, back, [0.0, brick * 0.7, brick], [radius, CAT_R, CAT_R])
			cat.shell_radii = PackedFloat32Array([radius, can_r, can_r])
			cat.style = "in_can"
			cat.loss = CAT_LOSS
			cat.channel_m = CAT_CHANNEL_M
			cat.feeders = [layout.pipes.size() - 1]
			layout.pipes.append(cat)
			nose += back * brick
			length = maxf(length - brick, 1.0)
		for piece in _can_and_tail(style, nose, back, radius, can_r, length, tail_radius(spec)):
			if stock and piece.kind == "muffler":
				piece.pts[1] = nose + back * 0.7 # a long cone in, and a square end
				piece.pts[2] = nose + back * 0.72
				piece.shell_radii = PackedFloat32Array([can_r if spec.catalytic_converter else radius, can_r, can_r, can_r, can_r, can_r * 0.94])
			elif stock:
				piece.pts[-1] = nose + back * (length + 0.03)
			piece.feeders = [layout.pipes.size() - 1]
			layout.pipes.append(piece)


# The stock Panigale V4 system, from photos of the loose parts and of the bike (docs/exhaust_references.md). The front pair
# drops ahead of the engine and joins two into one ahead of the box's nose. The rear pair dips out of the head, crosses to the
# right, arches over and drops side by side into a cone that stands on the back of the box. The gas solver lets pipes join only
# where a pipe begins, so the box is two lengths of one shell, split at the rear inlet. On a bike that is not a V
# (exhaust_route "ducati_box") every header is the front group: same place under the engine, same shell, no rear cone.
static func _box(layout: ExhaustLayout, spec: EngineSpec, ports: Array[Vector3], directions: Array[Vector3], crank: Vector3,
		axle: Vector3, tyre_r: float, radius: float, collector_r: float) -> void:
	var top := crank.y - EngineModel.crankcase_reach(spec) - CASE_RIBS - FIT_GAP # flat under the crankcase, higher behind it
	var high := top + (0.18 if spec.layout != "V" else 0.32) # an inline bike's rear suspension link hangs lower
	var bottom := top - 0.72
	var nose_y := top - CAT_R
	# a borrowed box keeps the Ducati's catalyst length and merge station: a longer canister would push its nose behind the crankcase
	var borrowed := spec.layout != "V"
	var brick := spec.catalyst_length_mm * Units.MM_TO_SCENE if spec.catalyst_length_mm > 0.0 and not borrowed else 0.9
	var meet_z := crank.z + 1.15 - (0.0 if borrowed else spec.collector_back_mm * Units.MM_TO_SCENE)
	var nose_z := meet_z - 0.55 - brick
	var tail_drop := axle.y - bottom
	var end_z := axle.z + sqrt(maxf(tyre_r * tyre_r - tail_drop * tail_drop, 0.0)) + 0.6
	end_z = maxf(end_z, axle.z + tyre_r + 0.15)
	var joint_z := end_z + 0.75
	var pitch := radius + WELD_WALL
	var drop := Vector3(-0.92, 0.0, axle.z + tyre_r + 0.70) # the rear pair's centre as it comes down, ahead of the tyre
	var ends: Array[int] = []
	for bank in (["front"] if borrowed else ["front", "rear"]):
		var front: bool = bank == "front"
		var group: Array = range(ports.size()).filter(func(i): return borrowed or (ports[i].z >= crank.z) == front)
		group.sort_custom(func(a, b): return ports[a].x < ports[b].x)
		var axis := Vector3(0.0, 0.0, -1.0) if front else Vector3(0.0, -1.0, 0.12).normalized()
		var meet := Vector3(0.0, nose_y, meet_z) if front else Vector3(drop.x, high + 1.15, drop.z)
		var feeders: Array[int] = []
		for k in group.size():
			var i: int = group[k]
			var p := ports[i]
			var out := directions[i].normalized() if i < directions.size() and directions[i].length_squared() > 0.5 else Vector3(0.0, -0.4, 1.0 if front else -1.0).normalized()
			# side by side for a pair, two over two for four
			var seat := Vector3.ZERO
			if group.size() == 2:
				seat = Vector3(pitch if k > 0 else -pitch, 0.0, 0.0)
			elif group.size() > 2:
				# the upper row level with the box's axis, the lower row under it: nothing rises into the crankcase
				seat = Vector3(pitch if k >= (group.size() + 1) / 2 else -pitch, 0.0 if k == 0 or k == group.size() - 1 else -2.0 * pitch, 0.0)
			var socket := meet + seat
			var lip := p + out * 0.5
			var way: Array = [p, p + out * 0.12, lip]
			if front:
				# an S: back under the head, then out ahead again at the foot, one bowing further than the other
				var bow := 0.2 if k % 2 == 1 else 0.0
				way.append(Vector3(lerpf(p.x, socket.x, 0.4), lerpf(lip.y, nose_y, 0.42), lip.z + (0.12 if borrowed else -0.30) + bow)) # an upright engine's case reaches further forward
				way.append(Vector3(socket.x, socket.y, lip.z + 0.05 + bow))
				way.append(socket + Vector3(0.0, 0.0, 0.3))
			else:
				# the one from the far side crosses above its neighbour before the shock, as the real pair does
				way.append(Vector3(socket.x, lip.y + (0.62 if k > 0 else 0.1), lip.z - 0.5))
				way.append(Vector3(socket.x, lip.y + (0.75 if k > 0 else 0.55), socket.z))
				way.append(socket - axis * 0.3)
			way.append(socket)
			var pipe := _pipe("primary %d" % (i + 1), "primary", _route(way, maxf(radius * 2.2, 0.42)), radius)
			pipe.cyl = i
			feeders.append(layout.pipes.size())
			if not front:
				layout.cover_pipes.append(layout.pipes.size())
			layout.pipes.append(pipe)
		var neck := 0.55 if front else 0.65
		var collector := _pipe("collector" if front else "collector 2", "collector", PackedVector3Array([meet, meet + axis * neck]), collector_r)
		collector.radii[0] = sqrt(float(group.size())) * radius
		if group.size() == 2:
			collector.socket_radius = radius + WELD_WALL
		collector.feeders = feeders
		layout.pipes.append(collector)
		var from := meet + axis * neck
		var run := brick if front else 0.6
		var link: Pipe
		if spec.catalytic_converter:
			link = _axial("catalyst" if front else "catalyst 2", "catalyst", from, axis, [0.0, run * 0.25, run * 0.3, run], [collector_r, CAT_R, CAT_R, CAT_R])
			link.loss = CAT_LOSS
			link.channel_m = CAT_CHANNEL_M
			link.style = "in_can" # the silencer's own nose encloses it: no separate canister or shield
		else:
			link = _axial("mid pipe" if front else "mid pipe 2", "mid", from, axis, [0.0, run], [collector_r, collector_r])
		link.feeders = [layout.pipes.size() - 1]
		ends.append(layout.pipes.size())
		layout.pipes.append(link)
	# the shell: z, top, bottom, half width
	var ramp_z := crank.z - 1.75
	var rows: Array = [[nose_z, top, top - 2.0 * CAT_R, CAT_R], [nose_z - 0.35, top, bottom + 0.02, 0.68], [nose_z - 0.95, top, bottom, 1.05],
			[ramp_z, top + 0.05, bottom, 1.2], [ramp_z - 0.45, high, bottom, 1.28], [joint_z, high, bottom, 1.3]]
	_box_shell_pipes(layout, spec, rows, end_z, [ends[0]], ends.slice(1))
	layout.valve_servo = Vector3(-0.70, high + 0.26, crank.z - 2.40)


# The box silencer itself, the last three pipes of the layout: two lengths of one shell and the outlet. rows ends at the joint;
# the rear length takes the pipes in rear_feeds too.
static func _box_shell_pipes(layout: ExhaustLayout, spec: EngineSpec, rows: Array, end_z: float, front_feeds: Array, rear_feeds: Array) -> void:
	var high: float = rows[-1][1]
	var bottom: float = rows[-1][2]
	var joint_z: float = rows[-1][0]
	var fore := _box_length("silencer front", rows)
	fore.feeders.assign(front_feeds)
	layout.pipes.append(fore)
	var body := _box_length("muffler", [rows[-1], [joint_z - 0.35, high, bottom, 1.28], [end_z, high - 0.18, bottom + 0.12, 1.1]])
	body.feeders.assign([layout.pipes.size() - 1] + rear_feeds)
	if spec.silencer_core == "two_chamber":
		# Both catalysts open into the front chamber, the rear one through the dividing wall. All the gas then passes the wall to the rear chamber and the outlet.
		fore.feeders.assign(front_feeds + rear_feeds)
		body.feeders.assign([layout.pipes.size() - 1])
		var room := (_volume_m3(fore) + _volume_m3(body)) * 0.5 - BOX_CAT_VOLUME_M3 # the wall stands about half way
		var half := (fore.length_m() + body.length_m()) * 0.5
		fore.core = PackedVector2Array([Vector2(half, sqrt(room / (PI * half)))])
		body.core = PackedVector2Array([BOX_LINK_M, Vector2(half, sqrt(room / (PI * half)))])
	layout.pipes.append(body)
	var tail_r := tail_radius(spec)
	var mouth := Vector3(-0.72, bottom + 0.16 + tail_r, end_z + 0.35)
	var tail := _pipe("tailpipe", "tail", PackedVector3Array([mouth, mouth + Vector3(-0.1, 0.0, -0.45)]), tail_r)
	tail.feeders = [layout.pipes.size() - 1]
	layout.pipes.append(tail)


static func _volume_m3(pipe: Pipe) -> float:
	var total := 0.0
	for i in pipe.pts.size() - 1:
		var a := pipe.radii[i] / M
		var b := pipe.radii[i + 1] / M
		total += pipe.pts[i].distance_to(pipe.pts[i + 1]) / M * PI / 3.0 * (a * a + a * b + b * b)
	return total


# One length of the box silencer. radii holds the round pipe of the same section, for the gas.
static func _box_length(pipe_name: String, rows: Array) -> Pipe:
	var pipe := Pipe.new()
	pipe.name = pipe_name
	pipe.kind = "muffler"
	pipe.style = "stock"
	pipe.loss = MUFFLER_LOSS
	for row in rows:
		var half := Vector2(row[3], (row[1] - row[2]) * 0.5)
		pipe.pts.append(Vector3(0.0, (row[1] + row[2]) * 0.5, row[0]))
		pipe.box.append(half)
		var ring := box_ring(half)
		var area := 0.0
		for k in ring.size():
			area += ring[k].cross(ring[(k + 1) % ring.size()]) * 0.5
		pipe.radii.append(sqrt(area / PI))
	return pipe


# The box's section: a circle at the round nose, a rounded rectangle where it is wide.
static func box_ring(half: Vector2, segments := 48) -> PackedVector2Array:
	var power := lerpf(1.0, 0.5, clampf(half.x / half.y - 1.0, 0.0, 1.0))
	var ring := PackedVector2Array()
	for k in segments:
		var a := TAU * k / segments
		ring.append(Vector2(signf(cos(a)) * pow(absf(cos(a)), power) * half.x, signf(sin(a)) * pow(absf(sin(a)), power) * half.y))
	return ring


# A V's headers, from photos of real systems (docs/exhaust_references.md): each primary drops and turns rearward into a
# lane of its own (front bank outboard), and every merge is entered heading rearward, so nothing doubles back.
static func _v_headers(layout: ExhaustLayout, ports: Array[Vector3], directions: Array[Vector3], groups: Array,
		collector: Vector3, radius: float, secondary_r: float, crank: Vector3, run_y: float, drop_z: float, bend: float) -> void:
	var over_y := crank.y + 0.15 + 0.2 + radius + FIT_GAP # above the swingarm's cross tube
	var foot_z := v_foot_z(crank, radius, run_y, drop_z)
	var order: Array = []
	var by_bank := func(a, b): return ports[a].x < ports[b].x if (ports[a].z >= crank.z) == (ports[b].z >= crank.z) else ports[a].z >= crank.z
	for g in groups:
		order.append_array(g)
	order.sort_custom(by_bank)
	var pitch := 2.0 * radius + FIT_GAP
	var lane := {}
	for k in order.size():
		lane[order[k]] = collector.x + (k - (order.size() - 1) * 0.5) * pitch
	for g in groups:
		var end := collector
		var rear: bool = ports[g[0]].z < crank.z
		if groups.size() > 1:
			var x := 0.0
			for idx in g:
				x += lane[idx] / g.size()
			end = Vector3(x, lerpf(over_y + 0.2, run_y, 0.75), lerpf(drop_z, foot_z, 0.75)) if rear else Vector3(x, run_y, collector.z + 1.8)
		var feeders: Array[int] = []
		for idx in g:
			var p: Vector3 = ports[idx]
			var front := p.z >= crank.z
			var out := directions[idx].normalized() if idx < directions.size() and directions[idx].length_squared() > 0.5 else Vector3(0.0, -0.4, 1.0 if front else -1.0).normalized()
			var lip := p + out * (0.45 if front else 0.5) # a rear header turns later, clear of its flange
			var way: Array = [p, p + out * 0.12, lip] # the stub keeps the tube square to its flange
			# of a bank's pair, the one crossing from the far side passes outside its neighbour, not through it
			var wide := 2.0 * radius + FIT_GAP if groups.size() > 1 and p.x > 0.0 else 0.0
			if front:
				way.append(Vector3(lane[idx], run_y, lip.z + 0.2 - wide))
				# unpaired: front and rear turn in to the collector at the same station, so neither cuts across the other
				way.append(Vector3(lane[idx], run_y, end.z + 1.4 if groups.size() > 1 else foot_z))
			else:
				# like a real rear header: up a little out of the head, over the clutch side, then down and back on a slope
				way.append(Vector3(lane[idx], maxf(lip.y + 0.15, over_y + 0.4) + 1.2 * wide, lerpf(lip.z, drop_z, 0.5)))
				way.append(Vector3(lane[idx], over_y + 0.2, drop_z))
				if groups.size() == 1:
					way.append(Vector3(lane[idx], run_y, foot_z))
			way.append(end)
			var pipe := _pipe("primary %d" % (idx + 1), "primary", _route(way, bend), radius)
			pipe.cyl = idx
			feeders.append(layout.pipes.size())
			layout.pipes.append(pipe)
		if groups.size() > 1:
			var way: Array = [end, Vector3(collector.x if rear else end.x, run_y, foot_z if rear else collector.z + 0.9), collector] # out beside the tyre early
			var secondary := _pipe("secondary %d" % (1 if not rear else 2), "secondary", _route(way, bend), secondary_r)
			secondary.feeders = feeders
			layout.pipes.append(secondary)


# Straight tube joined by constant-radius bends, as mandrel-bent pipe is made. It cannot loop or overshoot: the gas only
# ever turns as much as the waypoints do. A corner gets the largest radius up to bend_r that its two legs have room for.
static func _route(way: Array, bend_r: float) -> PackedVector3Array:
	var pts: Array[Vector3] = [way[0]]
	for w in way:
		if not pts[-1].is_equal_approx(w):
			pts.append(w)
	var out := PackedVector3Array([pts[0]])
	for i in range(1, pts.size() - 1):
		var c := pts[i]
		var u := (c - pts[i - 1]).normalized()
		var v := (pts[i + 1] - c).normalized()
		var turn := u.angle_to(v)
		if turn < 0.02 or turn > PI - 0.05:
			out.append(c)
			continue
		var half := tan(turn * 0.5)
		var t := minf(bend_r * half, minf(pts[i - 1].distance_to(c) * (1.0 if i == 1 else 0.5),
				pts[i + 1].distance_to(c) * (1.0 if i == pts.size() - 2 else 0.5)))
		var start := c - u * t
		var axis := u.cross(v).normalized()
		var centre := start + axis.cross(u) * (t / half)
		var steps := ceili(turn / deg_to_rad(9.0))
		for k in steps + 1:
			var q := centre + Quaternion(axis, turn * k / steps) * (start - centre)
			if not out[-1].is_equal_approx(q):
				out.append(q)
	if not out[-1].is_equal_approx(pts[-1]):
		out.append(pts[-1])
	return out


# Sum of all pipe lengths, metres. A change in it tells the caller the sound must be rebuilt.
# The layout as the native solver takes it (ExhaustNative.build). The native solver stores positions and radii as doubles.
# Loss coefficient of one bend: its angle, and the radius of its centre line in pipe diameters. A turn tighter than half a diameter
# is a mitred corner, whose 90 degree value (1.19) the curve meets there.
static func bend_loss(angle_deg: float, radius_over_d: float) -> float:
	var by_angle := 0.9 * sin(deg_to_rad(minf(angle_deg, 70.0)))
	if angle_deg > 100.0:
		by_angle = 0.7 + 0.35 * angle_deg / 90.0
	elif angle_deg > 90.0:
		by_angle = remap(angle_deg, 90.0, 100.0, 1.0, 0.7 + 35.0 / 90.0)
	elif angle_deg > 70.0:
		by_angle = remap(angle_deg, 70.0, 90.0, by_angle, 1.0)
	var tight := maxf(radius_over_d, 0.5)
	return by_angle * 0.21 * pow(tight, -0.5 if tight >= 1.0 else -2.5)


func to_native_dict() -> Dictionary:
	var out_pipes := []
	var packs := ClassDB.class_has_method("ExhaustNative", "has_packing") # an older library knows a packed can only as an empty box
	for p in pipes:
		var radii := PackedFloat64Array()
		for r in (p.radii if packs or p.pack_m <= 0.0 or p.style == "straight" else p.shell_radii):
			radii.append(r)
		out_pipes.append({"pts": p.pts, "radii": radii, "cyl": p.cyl, "feeders": PackedInt32Array(p.feeders), "loss": p.loss, "channel_m": p.channel_m, "pack_m": p.pack_m, "bend_k": p.bend_k()})
	# Each chamber and tube inside a silencer is a pipe of its own to the gas. The last one keeps the silencer's index, the others go to the end.
	for i in pipes.size():
		var feeders: PackedInt32Array = out_pipes[i].feeders
		for k in pipes[i].core.size():
			var part := pipes[i].core[k]
			var piece: Dictionary = out_pipes[i].duplicate()
			piece.merge({"pts": PackedVector3Array([Vector3.ZERO, Vector3.FORWARD * part.x * M]), "radii": PackedFloat64Array([part.y * M, part.y * M]),
				"feeders": feeders, "pack_m": 0.0, "bend_k": PackedFloat64Array([0.0, 0.0])}, true)
			if k == pipes[i].core.size() - 1:
				out_pipes[i] = piece
			else:
				feeders = PackedInt32Array([out_pipes.size()])
				out_pipes.append(piece)
	return {"scene_per_m": M, "preserve_pipe_lengths": true, "pipes": out_pipes}


func total_length_m() -> float:
	var total := 0.0
	for p in pipes:
		total += p.length_m()
	return total


# The short outlet turns away from the wheel before the tyre reaches the
# housing. Equivalent radii preserve the section area of each oval ring.
static func _add_underbody(layout: ExhaustLayout, feeders: Array[int], start: Vector3, inlet: Vector3,
		bore: float, length: float, can_radius: float, litres: float, rear_half: float, outlet_r: float) -> void:
	var tail_r := minf(outlet_r, can_radius * 0.9)
	if not start.is_equal_approx(inlet):
		var link := PackedVector3Array()
		var handle := Vector3.FORWARD * (start.z - inlet.z) * 0.4
		for i in 13:
			link.append(start.bezier_interpolate(start + handle, inlet - handle, inlet, i / 12.0))
		var mid := _pipe("mid pipe", "mid", link, bore)
		mid.feeders.assign(feeders)
		layout.pipes.append(mid)
	var body := _axial("muffler", "muffler", inlet, Vector3.FORWARD,
		[0.0, length * 0.12, length * 0.22, length * 0.78, length * 0.88, length],
		[bore, can_radius, can_radius, can_radius, can_radius, tail_r])
	body.oval = 1.55
	# In scene units 1 cubic unit is one litre. Integrate both tapered ends
	# as frusta when solving for the equivalent radius of a specified volume.
	var r := can_radius * 1.08
	if litres > 0.0:
		var b := 0.04 * (bore + tail_r)
		var c := 0.04 * (bore * bore + tail_r * tail_r) - litres / (PI * length)
		r = (-b + sqrt(maxf(0.0, b * b - 4.0 * 0.84 * c))) / (2.0 * 0.84)
	for i in range(1, 5):
		body.radii[i] = r
	body.shell_radii = body.radii.duplicate()
	body.radii.fill(bore)
	body.radii[-1] = tail_r
	body.pack_m = r / M
	body.loss = MUFFLER_LOSS
	body.feeders = [layout.pipes.size() - 1]
	layout.pipes.append(body)
	var mouth := body.pts[-1]
	var exit := Vector3(minf(mouth.x - 0.85, -rear_half - tail_r - 0.35), mouth.y + 0.32, mouth.z - 0.82)
	var tip := PackedVector3Array()
	for i in 17:
		tip.append(mouth.bezier_interpolate(mouth + Vector3.FORWARD * 0.32,
			exit + Vector3(0.32, -0.15, 0.35), exit, i / 16.0))
	var tail := _pipe("tailpipe", "tail", tip, tail_r)
	tail.feeders = [layout.pipes.size() - 1]
	layout.pipes.append(tail)


static func _sump_bounds(spec: EngineSpec, crank: Vector3, shaft: float) -> AABB:
	var bore := spec.bore_mm * Units.MM_TO_SCENE
	var radius := EngineModel.crankcase_radius(spec)
	var size := EngineModel.oil_pan_size(bore, radius, shaft)
	var lean := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(spec.slant_deg)), crank)
	return lean * AABB(Vector3(-size.x * 0.5, -radius - size.y, -size.z * 0.5), size)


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
				bend["ok"] = b_r < 0.0 or b_r >= minf(auto_r * 0.999, bend["required_m"]) # over the 1.5D floor, or no tighter than the accepted design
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
		var need_m := MIN_BEND_CLR_FACTOR * 2.0 * pipe.outer_radii()[i] / M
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
		min_skin = minf(min_skin, pts[i].y - pipe.outer_radii()[i])
		if i < pts.size() - 1:
			var mid := pts[i].lerp(pts[i + 1], 0.5)
			var mid_r := lerpf(pipe.outer_radii()[i], pipe.outer_radii()[i + 1], 0.5)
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
		worst = maxf(worst, pipe.outer_radii()[i] - Vector2(out, side).length())
	return {"ok": worst <= 0.02, "penetration_m": worst / M}
