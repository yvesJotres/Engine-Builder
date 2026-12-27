class_name Drivetrain
extends Node3D

# Drive side of the bike: 15T front sprocket on the crank, chain, 45T rear sprocket on the
# 130/70-17 rear wheel. Scene units follow EngineModel: 1 unit = 10 cm.

const MM := Units.MM_TO_SCENE
const CHAIN_PITCH := 15.875 * MM # 520 chain: 5/8 inch pitch
const CHAIN_LINKS := 102 # even, so inner and outer links alternate all the way round; the axle solver sets the tension
const TEETH_FRONT := 15
const TEETH_REAR := 45
# a transform that draws nothing: an instance of a kind this joint does not use
const _HIDDEN := Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
const FINAL_DRIVE := 45.0 / 15.0 # rear wheel turns this many times per front sprocket turn
const RIM_DIAMETER_MM := 17.0 * 25.4
const TIRE_WIDTH_MM := 130.0
const TIRE_ASPECT := 0.70 # sidewall height is 70% of the tyre width
const WHEELBASE := 1310.0 * MM # 1310 mm, Honda CBR150R spec, front axle to rear axle
const CHAIN_X := 0.9 # the chain plane, on the RIDER'S LEFT. The bike faces +Z (the front wheel sits at axle.z + wheelbase),
# so world +X is the rider's left and -X the rider's right: side words in this file are rider words, not world axes.
# Outboard of the tyre (half width 0.65) and of the flywheel. `chain_side` mirrors this plane for a bike that chains on the
# rider's right, and with it the swingarm and, on a single-sided bike, the rear brake (see build()).
# Chain sizes, mm: pitch, roller diameter, inner width, pin diameter, plate height, plate thickness.
# Sources and gaps: docs/chain_sprocket_references.md. The constants below are the 520 row; the builder uses chain_dims().
const CHAIN_SIZES := {
	428: [12.7, 8.51, 7.75, 4.45, 11.8, 1.6],
	520: [15.875, 10.16, 6.35, 5.08, 15.0, 2.0],
	525: [15.875, 10.16, 7.95, 5.08, 15.0, 2.0],
	530: [15.875, 10.16, 9.53, 5.08, 15.0, 2.0],
}
const ROLLER_RADIUS := 5.08 * MM
const PIN_RADIUS := 2.54 * MM
const PLATE_THICKNESS := 2.0 * MM
const ROLLER_WIDTH := 6.35 * MM
const PLATE_END_RADIUS := 7.5 * MM
const PLATE_WAIST_RADIUS := PLATE_END_RADIUS * (0.30 / 0.42) # shortcut: waist shape is not dimensioned by any source
const PLATE_CLEAR := 0.005 * CHAIN_PITCH # so the outer plate's inner face never z-fights the inner plate's outer face

# Layering across the chain, in the order it is assembled: roller in the middle, inner plates against it, outer plates
# outboard of those, pins through the lot with their heads proud.
const INNER_PLATE_T := PLATE_THICKNESS
const OUTER_PLATE_T := PLATE_THICKNESS
const INNER_WIDTH := ROLLER_WIDTH
const PLATE_OFFSET := ROLLER_WIDTH * 0.5 + INNER_PLATE_T * 0.5
const OUTER_PLATE_X := ROLLER_WIDTH * 0.5 + INNER_PLATE_T + OUTER_PLATE_T * 0.5 + PLATE_CLEAR
const CHAIN_OUTER_FACE := OUTER_PLATE_X + OUTER_PLATE_T * 0.5
const BUSHING_LENGTH := ROLLER_WIDTH + INNER_PLATE_T * 2.0 # pressed right through both inner plates
const ROLLER_LENGTH_SHORT := ROLLER_WIDTH
const PIN_HALF := ROLLER_WIDTH * 0.5 + INNER_PLATE_T * 2.0 + 0.004
const PLATE_HEIGHT := PLATE_END_RADIUS * 2.0
const ROLLER_LENGTH := ROLLER_WIDTH
const ROLLER_TURN := Basis(Vector3.BACK, PI / 2.0) # turns the cylinder's axis from Y to X
const ROTOR_THICKNESS := BikeMeshes.ROTOR_THICKNESS
const ROTOR_INNER := BikeMeshes.ROTOR_INNER
# The ABS target ring, from how the real part works: a steel disc with teeth round its circumference bolted to the
# carrier, one pulse per tooth per revolution, read by a pickup whose tip sits over the toothed band with a small air gap.
# Bosch/aftermarket reluctor rings run 44-52 teeth (48 is the common figure, and 48 pulses/rev is what a 250 mm disc at
# 100 km/h needs for the module to resolve low speed); the air gap is 0.4-1.2 mm for a passive (inductive) sensor and
# 0.5-2.0 mm for an active/Hall one, with workshop specs landing around 1.3-1.9 mm on some bikes and 0.1-1.5 mm on
# others. The ring itself is 1.5-2.5 mm of steel; ours is 2 mm.
# Real brake sizes, not guesses: a litre-class sport bike runs 330 mm twin front discs with radial four-piston
# calipers and a 220 mm rear (CBR1000RR-R: "330 mm discs paired with radial-mount Brembo Stylema calipers").
const FRONT_DISC_RADIUS := BikeBrakes.FRONT_DISC_RADIUS
const REAR_DISC_RADIUS := BikeBrakes.REAR_DISC_RADIUS
const CALIPER_ANGLE_DEG := BikeBrakes.CALIPER_ANGLE_DEG
const SWINGARM_AXLE_OFFSET := BikeChassis.SWINGARM_AXLE_OFFSET
const AXLE_FRONT_RADIUS := BikeAxles.AXLE_FRONT_RADIUS
const AXLE_REAR_RADIUS := BikeAxles.AXLE_REAR_RADIUS
const TONE_RING_THICKNESS := BikeBrakes.TONE_RING_THICKNESS
const TONE_RING_TEETH := BikeBrakes.TONE_RING_TEETH
const TONE_RING_INNER := BikeBrakes.TONE_RING_INNER
const TONE_RING_OUTER := BikeBrakes.TONE_RING_OUTER
const TONE_RING_WINDOW_LO := BikeMeshes.TONE_RING_WINDOW_LO
const TONE_RING_WINDOW_HI := BikeMeshes.TONE_RING_WINDOW_HI
const TONE_RING_DUTY := BikeMeshes.TONE_RING_DUTY
# Radius a wheel-speed pickup reads at: the middle of the window band, where a real pole piece sits.
const TONE_RING_READ_SHARE := BikeBrakes.TONE_RING_READ_SHARE
const CARRIER_THICKNESS := BikeBrakes.CARRIER_THICKNESS
const CARRIER_OFFSET := BikeBrakes.CARRIER_OFFSET

var _front_pivot: Node3D
var _wheel_pivot: Node3D
var _front_sprocket: Node3D
var _rear_sprocket: Node3D
var _front_wheel: Node3D
var _wheel_angle := 0.0
var _front_angle := 0.0
var _front_teeth := TEETH_FRONT
var _rear_teeth := TEETH_REAR
var _chain_links := CHAIN_LINKS
var _dims := chain_dims(520)
var _front_brake_side := -1.0
var _rear_brake_side := -1.0 # which side the rear DISC + caliper sit on; the pedals are not this (BikeChassis.REAR_BRAKE_PEDAL_SIDE)
var _front_disc_radius := FRONT_DISC_RADIUS
var _single_front_disc := false
var _running_gear := BikeRunningGear.new()
var _rear_axle_span := 0.0
var _path := PackedVector2Array() # chain loop, (y, z) points
var _path_cum := PackedFloat32Array() # cumulative length along the loop
var _path_total := 0.0
var _links: MultiMesh # side plates, two per link
var _link_points: Array[Vector3] = [] # where each link's joint sits, filled by _place_links: the chain as data, for tests
var _rollers: MultiMesh
var _links_outer: MultiMesh # the pin-carrying plates, one per link
var _pins: MultiMesh
var _bushings: MultiMesh # the sleeve the pin turns in, inside the roller
var _pin_bosses: MultiMesh # the washers on the outside of each outer plate
var _clip: MultiMesh # master link clip
var _chain_offset := 0.0 # how far the chain has travelled, along the loop
var _belt_drive := false
var _single_sided_arm := false # one cast swingarm on the chain side; the other side of the rear wheel is an open hub
var _rear_radius := 0.0
var _rear_tire_radius := 0.0
var _front_tire_radius := 0.0
var _chain_x := CHAIN_X
var front_axle := Vector3.ZERO
var _front_half := 0.5
var _rear_half := 0.65
var rear_axle := Vector3.ZERO # rear axle centre, set by build
var _brake_pedal: Node3D
var _shift_pedal: Node3D
var _head := Vector3.ZERO # steering head, set by _build_chassis: where the bars, the fork and the throttle hang
var _brake_lever: Node3D # front brake lever, swings in as the lever is pulled
var _clutch_lever: Node3D
var _throttle_grip: Node3D # the grip at the world -X bar end (the rider's right) and its tube, which twists
# Clip-on and lever sizes, in scene units (1 unit = 100 mm): a clip-on tube runs about 320 mm from the fork clamp out to
# the end of the grip, the grip itself is 120 mm of rubber, and a lever is about 170 mm from its pivot to the tip.
# A clip-on clamps to the fork tube and runs OUT and back from it: the grips end up wider than the tubes, because a bike's
# bars are about 720 mm across while its fork legs are 160 mm apart. Splaying them inwards put both grips in the middle of
# the machine.
const BAR_END_X := BikeCockpit.BAR_END_X
const BAR_END_Z := BikeCockpit.BAR_END_Z
const BAR_RADIUS := BikeCockpit.BAR_RADIUS
const GRIP_LENGTH := BikeCockpit.GRIP_LENGTH
const GRIP_RADIUS := BikeCockpit.GRIP_RADIUS
const LEVER_LENGTH := BikeCockpit.LEVER_LENGTH
const LEVER_PIVOT_OFFSET := BikeCockpit.LEVER_PIVOT_OFFSET
const LEVER_TRAVEL := 0.34 # rad the brake and clutch levers swing when pulled right in (~19 degrees)
const THROTTLE_TWIST := 0.30 # rad a quarter-turn twist grip moves through
const SHIFT_PEDAL_ANGLE := 0.26
const SHIFT_PEDAL_RETURN_RATE := 2.0


# Where the throttle housing sits: the world -X bar end (the rider's right, the same bar end the
# front brake master cylinder clamps to). The grip turns a tube that hits a mechanical stop, so the
# clank is a sound at the bar, not at the exhaust: 15 cm inboard of the 1.3-unit tube end, the same axis as the brake
# master cylinder.
func throttle_housing_position() -> Vector3:
	return to_global(_head + Vector3(-1.15, 0.66, -0.16))


# Outer radius of the 100/80-17 front tyre, scene units: rim radius plus an 80 mm sidewall (80% of 100 mm).
static func front_tire_outer_radius() -> float:
	return (RIM_DIAMETER_MM * 0.5 + 100.0 * 0.80) * MM


# One wheel: tyre, rim, spokes and hub, centred on the pivot.
func _add_tyre(pivot: Node3D, tire_r: float, tire_width: float, black: Material, alu: Material, dark: Material, rim_radius: float = RIM_DIAMETER_MM * 0.5 * MM, rim_scene: PackedScene = null, split_spokes := false, stock_rim_width := 0.0, front := false) -> void:
	# A tyre is a section of revolution, not a scaled torus: bead, sidewall bulge, shoulder, crown.
	var rim_w := stock_rim_width if stock_rim_width > 0.0 else BikeTyre.rim_width(roundi(tire_width * 100.0))
	var paired := _running_gear != null and _running_gear.paired_spokes
	var tire := BikeTyre.build(tire_r, tire_width, rim_radius, black, 360.0, rim_w,
		_running_gear.tyre_model if _running_gear != null else "sport_v", front, BikeRim.FLANGE if paired else 0.0)
	tire.rotation.z = PI / 2.0 # revolved about Y, the wheel turns about X
	pivot.add_child(tire)
	var authored := rim_scene.instantiate() if rim_scene != null else null
	if authored is Node3D:
		authored.name = "AuthoredRim"
		pivot.add_child(authored)
		return
	if authored != null:
		authored.free()
		push_warning("Rim scene must have a Node3D root")
	# a cast wheel: bead lips, five spokes tapering from the hub, and a hub with a bearing bore
	var paint: Material = Materials.custom(BikeRim.PAIRED_COLOUR, 0.4) if paired else (dark if split_spokes else alu)
	pivot.add_child(BikeRim.build(rim_radius, rim_w, rim_radius * 0.30, paint, dark, split_spokes, paired, front))
	_add_disc(pivot, 0.3, 0.55, alu, dark, 0.0)


# Set when a chassis is built: the exhaust has to route its rear headers round the pivot. NAN before the first build.
static var swingarm_pivot_z := NAN


# Outer radius of the tyre, scene units. 130/70-17: rim radius 215.9 mm + sidewall 91 mm.
static func tire_outer_radius() -> float:
	return (RIM_DIAMETER_MM * 0.5 + TIRE_WIDTH_MM * TIRE_ASPECT) * MM


# Every dimension of one chain size, scene units. An unknown size draws as 520.
static func chain_dims(size: int) -> Dictionary:
	var mm: Array = CHAIN_SIZES.get(size, CHAIN_SIZES[520])
	var width: float = mm[2] * MM
	var thick: float = mm[5] * MM
	var pitch: float = mm[0] * MM
	var outer_x := width * 0.5 + thick * 1.5 + 0.005 * pitch
	return {
		"pitch": pitch, "roller_r": mm[1] * 0.5 * MM, "width": width, "pin_r": mm[3] * 0.5 * MM,
		"end_r": mm[4] * 0.5 * MM, "thick": thick, "plate_x": width * 0.5 + thick * 0.5, "outer_x": outer_x,
		"outer_face": outer_x + thick * 0.5, "pin_half": width * 0.5 + thick * 2.0 + 0.004,
	}


# Pitch radius of a sprocket for the chain pitch, scene units.
static func sprocket_radius(teeth: int, pitch := CHAIN_PITCH) -> float:
	return pitch / (2.0 * sin(PI / teeth))


# The preset's real tooth counts when they agree with its final drive ratio; otherwise an estimate from the ratio
# (which also covers a build whose final drive was changed in the panel).
static func drive_teeth(spec: EngineSpec) -> Vector2i:
	if spec == null:
		return _visual_teeth(FINAL_DRIVE)
	if spec.front_sprocket_teeth > 0 and \
			absf(float(spec.rear_sprocket_teeth) / spec.front_sprocket_teeth - spec.final_drive) <= spec.final_drive * 0.03:
		return Vector2i(spec.front_sprocket_teeth, spec.rear_sprocket_teeth)
	return _visual_teeth(spec.final_drive)


# Length of the chain loop around two sprockets whose centres are c apart, scene units.
static func loop_length(c: float, r1: float, r2: float) -> float:
	var theta := acos(clampf((r1 - r2) / c, -1.0, 1.0))
	var straight := 2.0 * sqrt(maxf(c * c - (r1 - r2) * (r1 - r2), 0.0))
	return straight + r2 * 2.0 * theta + r1 * (TAU - 2.0 * theta)


# Rear axle z (behind the front sprocket, negative) so the loop equals target length.
# dy: height of the rear axle above the front sprocket.
static func rear_axle_z(dy: float, r1: float, r2: float, target: float) -> float:
	var lo := maxf(absf(dy), absf(r1 - r2)) + 0.0001
	var hi := 40.0
	for i in 60:
		var mid := 0.5 * (lo + hi)
		if loop_length(mid, r1, r2) < target:
			lo = mid
		else:
			hi = mid
	var c := 0.5 * (lo + hi)
	return -sqrt(maxf(c * c - dy * dy, 0.0))


# ground_y: the height the tyre sits on. crank: the front sprocket axis, the gearbox countershaft.
var airbox := AABB() # what the frame, tank rails and seat pass outside of: EngineModel.intake_envelope(), set before build()
var tank_box := AABB() # Seat.tank_box(), set before build()
var tank_paint: Material # the tail is painted like the tank
var bodywork: Node3D # the preset's bodywork.glb: fairing, seat, tail and front mudguard in one, or null
var seat_id := "" # the preset, for its seat height and tail shape
var seat_style := "" # EngineSpec.seat_style
var seat := {} # Seat.plan(), built with the chassis
var engine_boxes: Array[AABB] = [] # Frames.engine_boxes(), set before build(); empty falls back to the covers' width


func build(ground_y: float, crank: Vector3, tank_bottom: Vector3 = Vector3.INF, frame_half_width: float = 0.85, has_abs: bool = false, engine_bounds: AABB = AABB(), spec: EngineSpec = null, preset_id: String = "") -> void:
	for c in get_children():
		remove_child(c) # now, or the new parts are renamed round the old ones
		c.queue_free()
	# every colour comes from scripts/model/materials.gd: one palette for the whole model
	var steel := Materials.steel()
	var alu := Materials.alu()
	var black := Materials.tyre()
	var dark := Materials.dark()
	_belt_drive = spec != null and spec.final_drive_style == "belt"
	_single_sided_arm = spec != null and spec.swingarm_style == "single_sided"
	_chain_links = clampi(spec.final_drive_chain_links, 60, 160) if spec != null else CHAIN_LINKS
	_chain_links += _chain_links % 2
	_front_brake_side = -1.0
	_rear_brake_side = -1.0
	_running_gear = BikeRunningGear.from_spec(spec)
	_front_disc_radius = _running_gear.front.radius
	_single_front_disc = _running_gear.single_front_disc
	_front_angle = 0.0
	_wheel_angle = 0.0
	_chain_offset = 0.0
	var teeth := drive_teeth(spec)
	_dims = chain_dims(spec.final_drive_chain_size if spec != null else 520)
	_front_teeth = teeth.x
	_rear_teeth = teeth.y

	var rear_width := spec.rear_tire_width_mm if spec != null and spec.rear_tire_width_mm > 0.0 else TIRE_WIDTH_MM
	var front_width := spec.front_tire_width_mm if spec != null and spec.front_tire_width_mm > 0.0 else 100.0
	_front_half = front_width * MM * 0.5
	_rear_half = rear_width * MM * 0.5
	var rear_rim := (spec.rear_rim_in if spec != null else 17.0) * 25.4 * 0.5 * MM
	var front_rim := (spec.front_rim_in if spec != null else 17.0) * 25.4 * 0.5 * MM
	var tire_r := rear_rim + rear_width * (spec.rear_tire_aspect if spec != null else TIRE_ASPECT) * MM
	_rear_tire_radius = tire_r
	var wheelbase := spec.wheelbase_mm * MM if spec != null and spec.wheelbase_mm > 0 else WHEELBASE
	_chain_x = drive_plane(spec)
	if _single_sided_arm:
		# A single-sided arm is one casting that carries the wheel, the sprocket and the brake, so the rear disc and caliper
		# sit on the ARM side, tucked behind it, and the open side shows a clean wheel face with the hub nut and nothing else.
		# Derived from the chain plane, never from a hardcoded side: mirror a preset's chain and the brake follows the arm.
		_rear_brake_side = signf(_chain_x)
	var drive_half_width: float = 0.12 if _belt_drive else _dims.outer_face
	_rear_axle_span = _rear_half + SWINGARM_AXLE_OFFSET
	if _running_gear.split_spokes:
		_rear_axle_span = maxf(_rear_axle_span, absf(_chain_x) + drive_half_width + 0.035 + BikeSwingarm.AXLE_W)
	var pitch: float = _dims.pitch
	var r_front := sprocket_radius(_front_teeth, pitch)
	var r_rear := sprocket_radius(_rear_teeth, pitch)
	var axle_y := ground_y + tire_r
	var axle := Vector3(0.0, axle_y, rear_axle_z(axle_y - crank.y, r_front, r_rear, _chain_links * pitch))
	# The closed-form axle position uses a belt-length formula that does not match the path the chain is actually drawn on:
	# it left the loop 100 mm short of 128 pitches, so every link sat 0.9 mm off its tooth. Solve for the axle on the real
	# path instead - moving the axle back lengthens both runs roughly one for one.
	for _pass in 20:
		var loop_len := path_length(chain_path(Vector2(crank.y, crank.z), Vector2(axle.y, axle.z), r_front, r_rear))
		var err := loop_len - _chain_links * pitch
		if absf(err) < 0.001:
			break
		axle.z += err * 0.5

	_front_pivot = Node3D.new()
	_front_pivot.name = "FrontSprocketPivot" # named so the built scene can be read as a tree
	_front_pivot.position = Vector3(_chain_x, crank.y, crank.z)
	add_child(_front_pivot)
	var tooth_width: float = _dims.width - 0.004
	_front_sprocket = _belt_pulley(r_front, steel) if _belt_drive else Sprocket.build(_front_teeth, tooth_width, steel, false, -1.0, pitch, _dims.roller_r)
	if not _belt_drive:
		(_front_sprocket.get_node("Teeth") as CSGPolygon3D).position.x = tooth_width * 0.5
	_front_pivot.add_child(_front_sprocket)
	if not _belt_drive:
		# held on the countershaft by a lock washer and one nut, both turning with it
		# shortcut: no maker's nut size was found; sized off the model's shaft, replace when measured
		var out := signf(_chain_x)
		var washer := Sprocket.hex_nut(GearboxModel.SHAFT_RADIUS * 3.4, 2.0 * MM)
		washer.name = "LockWasher"
		(washer.mesh as CylinderMesh).radial_segments = 24
		washer.position.x = out * (tooth_width * 0.5 + 1.0 * MM)
		_front_pivot.add_child(washer)
		var nut := Sprocket.hex_nut(GearboxModel.SHAFT_RADIUS * 3.0, 8.0 * MM)
		nut.name = "SprocketNut"
		nut.position.x = out * (tooth_width * 0.5 + 6.0 * MM)
		_front_pivot.add_child(nut)

	rear_axle = axle
	_wheel_pivot = Node3D.new()
	_wheel_pivot.name = "RearWheel"
	_wheel_pivot.position = axle
	add_child(_wheel_pivot)
	_add_tyre(_wheel_pivot, tire_r, rear_width * MM, black, alu, dark, rear_rim,
		_rim_scene(preset_id, "rear_rim"), _running_gear.split_spokes,
		_running_gear.stock_rim_width(rear_width, false))

	# front wheel: 80/90-17 tyre (stock front size from owner's manual sources), WHEELBASE ahead of the rear axle,
	# resting on the same ground as the rear
	var front_r := front_rim + front_width * (spec.front_tire_aspect if spec != null else 0.80) * MM
	_front_tire_radius = front_r
	_front_wheel = Node3D.new()
	_front_wheel.name = "FrontWheel"
	_front_wheel.position = Vector3(0.0, ground_y + front_r, axle.z + wheelbase)
	front_axle = _front_wheel.position
	add_child(_front_wheel)
	_add_tyre(_front_wheel, front_r, front_width * MM, black, alu, dark, front_rim,
		_rim_scene(preset_id, "front_rim"), _running_gear.split_spokes,
		_running_gear.stock_rim_width(front_width, true), true)
	# twin front discs, one either side of the wheel: the standard litre-class layout. The ABS tone ring goes on the
	# outboard disc only, which is what the single front pickup reads.
	var r1m := _running_gear.front.rotor == BikeRunningGear.Rotor.R1M # its photo shows the ring on the left disc
	BikeBrakes.add_brake_rotor(_front_wheel, _front_brake_side * (_front_half + 0.06), _front_disc_radius,
		steel, dark, has_abs and not r1m, _rim_scene(preset_id, "front_rotor"), "", _running_gear.front)
	if not _single_front_disc:
		# the second disc is the world +X one, i.e. the rider's LEFT, so its suffix is the rider's word. The first disc
		# above carries no suffix and is the _front_brake_side one (world -X, the rider's right, and the only one with a
		# tone ring for the single front pickup).
		BikeBrakes.add_brake_rotor(_front_wheel, _front_half + 0.06, _front_disc_radius, steel, dark, has_abs and r1m, null, "Left",
			_running_gear.front if r1m else null)
	BikeBrakes.add_brake_rotor(_wheel_pivot, _rear_brake_side * (_rear_half + 0.06 - _running_gear.rear.inset), _running_gear.rear.radius,
		steel, dark, has_abs, _rim_scene(preset_id, "rear_rotor"), "", _running_gear.rear)
	# the axles: the spindles the wheels turn on. They belong to the fork and the swingarm, not to the wheel, so they are
	# built here and pass through the hub - a wheel with no axle is a wheel hanging in the air.
	var axles := Node3D.new()
	axles.name = "Axles"
	add_child(axles)
	BikeAxles.add_axle(axles, _front_wheel.position, _front_half + _running_gear.fork_leg_offset() + BikeForks.BOSS_HALF + 0.005, _running_gear.front_axle_radius,
		steel, dark, 1.0, "Front")
	# the collars that hold the wheel between the legs, each through a dust seal in the hub's bore
	var bore := _front_wheel.get_node_or_null("Rim/RimBore") as MeshInstance3D
	if bore != null:
		var bore_shape := bore.mesh as CylinderMesh
		var seal_at := bore_shape.height * 0.5
		for side: int in [-1, 1]:
			var out := Vector3(side, 0.0, 0.0)
			var from := _front_wheel.position + out * seal_at
			BikeChassis.add_member(axles, "FrontWheelSeal%d" % side, from - out * 0.02, from + out * 0.02, bore_shape.top_radius + 0.02, dark)
			BikeChassis.add_member(axles, "FrontWheelCollar%d" % side, from, _front_wheel.position + out * (_front_half + _running_gear.fork_leg_offset() - BikeForks.BOSS_HALF), 0.19, steel)
	var rear_nut_side := -1.0
	var rear_axle_span := _rear_axle_span
	if _single_sided_arm:
		rear_nut_side = -signf(_chain_x) if _chain_x != 0.0 else 1.0 # the open side, opposite the one arm (which is on the chain side)
		rear_axle_span = _rear_half + 0.02 # the axle ends at the hub face, where the hub nut sits; the arm side is carried by AxleRear
	BikeAxles.add_axle(axles, _wheel_pivot.position, rear_axle_span, _running_gear.rear_axle_radius,
		steel, dark, rear_nut_side, "Rear")
	seat_id = preset_id
	seat_style = spec.seat_style if spec != null else ""
	var panels := _preset_scene(preset_id, "bodywork")
	bodywork = null
	if panels != null:
		bodywork = panels.instantiate() as Node3D
	else:
		var zx25r := preload("res://scripts/model/bike/parts/bodywork_zx25r.gd")
		if zx25r.applies(preset_id):
			bodywork = zx25r.build(self, Presets.oe_parts(preset_id).get("bodywork_special_edition", false))
	if bodywork != null:
		bodywork.name = "Bodywork"
		bodywork.position = _front_wheel.position
	BikeChassis.build_chassis(self, axle, _front_wheel.position, crank, tank_bottom, frame_half_width, steel, dark, engine_bounds, _preset_scene(preset_id, "body") if not BikeChassis.Seat.STYLES.has(BikeChassis.Seat.chosen_style(seat_style)) else null, _preset_scene(preset_id, "headlight"))
	var zx25r_swingarm: bool = Presets.oe_parts(preset_id).get("swingarm_model") == "braced_double_sided" and not _single_sided_arm
	if zx25r_swingarm:
		preload("res://scripts/model/bike/parts/swingarm_zx25r.gd").fit(get_node("Chassis"))
	BikeCockpit.build_cockpit(self, _head, steel, alu, black) # the yokes, the clip-ons and the levers that work them
	# pegs sit off the pivot plates, outboard of the chain
	BikeChassis.build_foot_controls(self, crank, maxf(BikeChassis.RearSuspension.frame_half(self), absf(_chain_x) + 0.14), steel, dark)
	preload("res://scripts/model/bike/ram_duct.gd").build(self, preset_id, dark)
	BikeBrakes.build_brakes(self, axle, _front_wheel.position, crank, frame_half_width, has_abs, steel, dark)
	if is_instance_valid(_brake_pedal):
		RearR1M.move_pushrod(self, _brake_pedal)
	var rear := _belt_pulley(r_rear, steel) if _belt_drive else Sprocket.build(_rear_teeth, tooth_width, Materials.named("sprocket"), true, -signf(_chain_x), pitch, _dims.roller_r)
	rear.position = Vector3(_chain_x, 0.0, 0.0)
	_wheel_pivot.add_child(rear)
	if not _belt_drive:
		var hubs := _wheel_pivot.find_children("RimHub", "MeshInstance3D", true, false)
		if not hubs.is_empty():
			var wheel_hub := hubs[0] as MeshInstance3D
			var hub_bounds: AABB = wheel_hub.transform * wheel_hub.mesh.get_aabb()
			var hub_face := hub_bounds.end.x if _chain_x >= 0.0 else hub_bounds.position.x
			var depth := absf(_chain_x - hub_face)
			var carrier := rear.get_node("WheelCarrier") as CSGCombiner3D
			carrier.position.x = -signf(_chain_x) * depth * 0.5
			(carrier.get_node("CarrierHub") as CSGCylinder3D).height = depth + 0.08
	_rear_sprocket = rear

	_rear_radius = r_rear
	if _belt_drive:
		var path := chain_path(Vector2(crank.y, crank.z), Vector2(axle.y, axle.z), r_front, r_rear)
		var belt := BeltVisual.build(path, 0.24, black)
		belt.name = "FinalDriveBelt"
		belt.position.x = _chain_x
		add_child(belt)
	else:
		_build_chain(Vector2(crank.y, crank.z), Vector2(axle.y, axle.z), r_front, r_rear, steel)
	# the teeth have to be phased to the rollers, or the chain rides on the tooth tips instead of sitting in the seats
		_align_sprocket(_front_sprocket, Vector2(crank.y, crank.z), _front_teeth, r_front)
		_align_sprocket(_rear_sprocket, Vector2(axle.y, axle.z), _rear_teeth, r_rear)
		if zx25r_swingarm:
			preload("res://scripts/model/bike/parts/swingarm_zx25r.gd").add_covers(self, black)


# The wheel and the crankcase recess must use the same signed chain plane.
static func drive_plane(spec: EngineSpec) -> float:
	var width := spec.rear_tire_width_mm if spec != null and spec.rear_tire_width_mm > 0.0 else TIRE_WIDTH_MM
	var offset := maxf(CHAIN_X, width * MM * 0.5 + 0.25)
	return -offset if spec != null and spec.chain_side == "right" else offset


static func drive_sweep(spec: EngineSpec) -> float:
	var dims := chain_dims(spec.final_drive_chain_size)
	return sprocket_radius(drive_teeth(spec).x, dims.pitch) + dims.end_r


static func _visual_teeth(ratio: float) -> Vector2i:
	# Fallback for a preset without tooth counts: the pair closest to the ratio.
	var best := Vector2i(TEETH_FRONT, TEETH_REAR)
	var error := absf(float(best.y) / best.x - ratio)
	for front in range(12, 18): # 18-20T fronts push the gearbox and frame into the tank
		var rear := maxi(3, roundi(front * ratio))
		var candidate := absf(float(rear) / front - ratio)
		if candidate < error - 0.000001:
			best = Vector2i(front, rear)
			error = candidate
	return best


static func _belt_pulley(radius: float, material: Material) -> Node3D:
	var pulley := Node3D.new()
	pulley.name = "Pulley"
	var disc := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.24
	mesh.radial_segments = 48
	disc.mesh = mesh
	disc.material_override = material
	disc.rotation.z = PI * 0.5
	pulley.add_child(disc)
	return pulley


# Rotates a sprocket so its roller seats line up with the chain that is already on it. Seats sit at (i + 0.5) * step in the
# sprocket's own frame; a rotation of +phi about the axle moves them by -phi in the plane the chain is laid out in.
func _align_sprocket(sprocket: Node3D, centre: Vector2, teeth: int, pitch_radius: float) -> void:
	if sprocket == null:
		return
	var step := TAU / float(teeth)
	for joint in _link_points:
		var v := Vector2(joint.y, joint.z) - centre
		if absf(v.length() - pitch_radius) > pitch_radius * 0.05:
			continue
		var theta := atan2(v.y, v.x)
		var seat: float = round((theta - 0.5 * step) / step) * step + 0.5 * step
		sprocket.rotation.x = seat - theta
		return


static func _rim_scene(preset_id: String, part: String) -> PackedScene:
	return _preset_scene(preset_id, part)


# Authored per-preset part: res://assets/models/<preset>/<part>.glb, or null to use the generated part.
static func _preset_scene(preset_id: String, part: String) -> PackedScene:
	if preset_id.is_empty() or preset_id != preset_id.validate_filename():
		return null
	var path := "res://assets/models/%s/%s.glb" % [preset_id, part]
	return load(path) as PackedScene if ResourceLoader.exists(path, "PackedScene") else null


func add_v3r_bodywork(tank_bottom: Vector3) -> void:
	# Approximate sculpted panels, based on the planned-production bike's asymmetric styling.
	var body := Node3D.new()
	body.name = "V3RBodywork"
	add_child(body)
	var titanium := Materials.titanium()
	var dark := Materials.black()
	for side in [-1, 1]:
		var panel := MeshInstance3D.new()
		panel.name = "SidePanel%d" % side
		var shape := BoxMesh.new()
		shape.size = Vector3(0.18, 0.9 if side < 0 else 0.65, 2.2 if side < 0 else 1.6)
		panel.mesh = shape
		panel.material_override = titanium if side < 0 else dark
		panel.position = tank_bottom + Vector3(side * 0.85, -0.65, 0.1 if side < 0 else 0.4)
		panel.rotation.x = -0.2
		body.add_child(panel)


func update(_crank_deg: float, wheel_rpm: float, delta: float, brake: float = 0.0, throttle: float = 0.0, clutch: float = 0.0, rear_rpm := -1.0) -> void:
	if _front_pivot == null:
		return
	if is_instance_valid(_brake_pedal):
		_brake_pedal.rotation.x = clampf(brake, 0.0, 1.0) * 0.25
		RearR1M.move_pushrod(self, _brake_pedal)
	# the front brake lever swings in towards the grip, and the clutch lever with it; the throttle tube twists
	# the blades lie along the bars, so a swing about the vertical is what pulls them back towards the grips. The sign
	# belongs to the SIDE, not to the control: a lever on the world +X bar swings in with +theta, one on -X with -theta,
	# and the twist mirrors with it. Move a control to the other bar end without moving its sign and it swings 18 mm
	# outboard through the air instead of in towards the grip.
	if is_instance_valid(_brake_lever):
		_brake_lever.rotation.y = -clampf(brake, 0.0, 1.0) * LEVER_TRAVEL
	if is_instance_valid(_clutch_lever):
		_clutch_lever.rotation.y = clampf(clutch, 0.0, 1.0) * LEVER_TRAVEL
		BikeControlLines.follow_lever(_clutch_lever)
	if is_instance_valid(_throttle_grip):
		_throttle_grip.rotation.y = clampf(throttle, 0.0, 1.0) * THROTTLE_TWIST
	if is_instance_valid(_shift_pedal):
		_shift_pedal.rotation.x = move_toward(_shift_pedal.rotation.x, 0.0, SHIFT_PEDAL_RETURN_RATE * maxf(delta, 0.0))
	var driven := rear_rpm if rear_rpm >= 0.0 else wheel_rpm # wheelspin and a locked wheel are the chain's, not the road's
	_wheel_angle = fmod(_wheel_angle + driven * 6.0 * delta, 360.0)
	_front_angle = fposmod(_front_angle + driven * 6.0 * delta * float(_rear_teeth) / _front_teeth, 360.0)
	_front_pivot.rotation.x = deg_to_rad(_front_angle)
	_wheel_pivot.rotation.x = deg_to_rad(_wheel_angle)
	_front_wheel.rotation.x = fmod(_front_wheel.rotation.x + deg_to_rad(wheel_rpm * 6.0 * delta) * _rear_tire_radius / _front_tire_radius, TAU)
	if not _belt_drive:
		var travel := driven * delta / 60.0 * _rear_teeth * (_path_total / _chain_links)
		_chain_offset = fposmod(_chain_offset - travel, _path_total)
		_place_links()


func animate_shift(up: bool) -> void:
	if is_instance_valid(_shift_pedal):
		var lift: float = _shift_pedal.get_meta("up", -SHIFT_PEDAL_ANGLE) # a lever that lies behind its pivot lifts the other way
		_shift_pedal.rotation.x = lift if up else -lift


func _add_disc(parent: Node3D, radius: float, width: float, mat: Material, marker_mat: Material, x: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = width
	mesh.radial_segments = 24
	var disc := MeshInstance3D.new()
	disc.mesh = mesh
	disc.material_override = mat
	disc.position = Vector3(x, 0.0, 0.0)
	disc.rotation.z = PI / 2.0
	parent.add_child(disc)

	var box := BoxMesh.new()
	box.size = Vector3(width * 1.2, radius * 0.25, radius * 0.12)
	var marker := MeshInstance3D.new()
	marker.mesh = box
	marker.material_override = marker_mat
	marker.position = Vector3(x, radius * 0.75, 0.0)
	parent.add_child(marker)


# The chain loop is two tangent lines and two arcs, sampled, then filled with links at pitch spacing.
# The closed loop the chain runs on: two straight runs tangent to both sprockets and the wrap around each. A function, not a
# method, because the axle position is solved against it before anything is drawn.
static func chain_path(a: Vector2, b: Vector2, r1: float, r2: float) -> PackedVector2Array:
	var d := b - a
	var c := d.length()
	var ang := d.angle()
	var theta := acos(clampf((r1 - r2) / c, -1.0, 1.0))
	var n_up := ang + theta
	var n_down := ang - theta
	var pts := PackedVector2Array()
	pts.append_array(_line_points(a + Vector2.from_angle(n_up) * r1, b + Vector2.from_angle(n_up) * r2))
	pts.append_array(_arc_points(b, r2, n_up, n_down))
	pts.append_array(_line_points(b + Vector2.from_angle(n_down) * r2, a + Vector2.from_angle(n_down) * r1))
	pts.append_array(_arc_points(a, r1, n_down, n_up - TAU))
	return pts


static func path_length(pts: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i].distance_to(pts[i - 1])
	return total


func _build_chain(a: Vector2, b: Vector2, r1: float, r2: float, mat: Material) -> void:
	var pts := chain_path(a, b, r1, r2)
	_path = pts
	_path_cum = PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		_path_cum.append(_path_cum[i - 1] + pts[i].distance_to(pts[i - 1]))
	_path_total = _path_cum[_path_cum.size() - 1]

	# Side plates, two per joint - and a joint is either an inner joint (plates hold the bushings, so they sit against the
	# rollers) or an outer joint (plates hold the pins, so they sit outboard of the inner plates). Instances alternate:
	# even joints carry their inner plates, odd joints their outer ones, on both sides of the chain.
	var plate := ChainLink.plate_mesh(_dims.pitch, _dims.thick, _dims.end_r)
	_links = _multimesh(plate, _chain_links * 2)
	_add_multimesh(_links, mat, "ChainInnerPlates")
	var outer_plate := ChainLink.plate_mesh(_dims.pitch, _dims.thick, _dims.end_r)
	_links_outer = _multimesh(outer_plate, _chain_links * 2)
	_add_multimesh(_links_outer, Materials.dark(), "ChainOuterPlates")
	# the roller: the part that engages the sprocket tooth, running on the bushing, so it is shorter than the bushing
	var roller := CylinderMesh.new()
	roller.top_radius = _dims.roller_r
	roller.bottom_radius = _dims.roller_r
	roller.height = _dims.width
	roller.radial_segments = 12
	_rollers = _multimesh(roller, _chain_links)
	_add_multimesh(_rollers, Materials.alu(), "ChainRollers")
	# the bushing: pressed into the inner plates, the pin turns inside it, the roller turns outside it
	var bushing := CylinderMesh.new()
	bushing.top_radius = _dims.pin_r * 1.35
	bushing.bottom_radius = _dims.pin_r * 1.35
	bushing.height = _dims.width + _dims.thick * 2.0
	bushing.radial_segments = 10
	_bushings = _multimesh(bushing, _chain_links)
	_add_multimesh(_bushings, Materials.steel(), "ChainBushings")
	# the pin: through both bushings and both outer plates, with a head proud of each side
	var pin := CylinderMesh.new()
	pin.top_radius = _dims.pin_r
	pin.bottom_radius = _dims.pin_r
	pin.height = _dims.pin_half * 2.0
	pin.radial_segments = 8
	_pins = _multimesh(pin, _chain_links)
	_add_multimesh(_pins, Materials.steel(), "ChainPins")
	var boss := ChainLink.pin_boss_mesh(_dims.roller_r, _dims.thick * 0.35)
	_pin_bosses = _multimesh(boss, _chain_links * 2)
	_add_multimesh(_pin_bosses, Materials.steel(), "ChainPinBosses")
	# master link clip: a small pin clip on the outside of link 0, where the chain joins
	var clip := BoxMesh.new()
	clip.size = Vector3(0.02, 0.02, 0.03)
	_clip = _multimesh(clip, 1)
	_add_multimesh(_clip, Materials.named("clip"), "ChainClip")
	_place_links()


func _multimesh(mesh: Mesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	return mm


func _add_multimesh(mm: MultiMesh, mat: Material, node_name := "") -> void:
	var mmi := MultiMeshInstance3D.new()
	if node_name != "":
		mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)


# Puts every link on the loop, shifted by the chain's travel so far. Links are spaced
# evenly, so the loop stays closed even as it moves.
func _place_links() -> void:
	var count := _chain_links
	var spacing := _path_total / count
	var idx := 0
	_link_points.clear()
	for k in count:
		var s := fmod((k + 0.5) * spacing + _chain_offset, _path_total)
		idx = 0
		while idx < _path_cum.size() - 2 and _path_cum[idx + 1] < s:
			idx += 1
		var span := _path_cum[idx + 1] - _path_cum[idx]
		var p := _path[idx].lerp(_path[idx + 1], (s - _path_cum[idx]) / span if span > 0.0 else 0.0)
		_link_points.append(Vector3(_chain_x, p.x, p.y))
	for k in count:
		var joint := _link_points[k]
		var next: Vector3 = _link_points[(k + 1) % count]
		var t := next - joint
		var link_basis := Basis(Vector3.RIGHT, atan2(-t.y, t.z))
		var middle := (joint + next) * 0.5
		# a joint is inner (plates against the rollers) or outer (plates outboard, carrying the pins), never both
		var inner_joint: bool = (k % 2) == 0
		for side in [-1.0, 1.0]:
			var slot := k * 2 + (0 if side < 0.0 else 1)
			var inner_at := Transform3D(link_basis if inner_joint else _HIDDEN,
				middle + Vector3(side * _dims.plate_x, 0.0, 0.0))
			var outer_at := Transform3D(_HIDDEN if inner_joint else link_basis,
				middle + Vector3(side * _dims.outer_x, 0.0, 0.0))
			_links.set_instance_transform(slot, inner_at)
			_links_outer.set_instance_transform(slot, outer_at)
			_pin_bosses.set_instance_transform(slot, Transform3D(link_basis * ROLLER_TURN,
				joint + Vector3(side * (_dims.outer_face + 0.004), 0.0, 0.0)))
		_rollers.set_instance_transform(k, Transform3D(link_basis * ROLLER_TURN, joint))
		_bushings.set_instance_transform(k, Transform3D(link_basis * ROLLER_TURN, joint))
		_pins.set_instance_transform(k, Transform3D(link_basis * ROLLER_TURN, joint))
		if k == 0:
			_clip.set_instance_transform(0, Transform3D(link_basis,
				joint + Vector3(signf(_chain_x) * (_dims.outer_face + 0.012), 0.0, 0.0)))


static func _line_points(from: Vector2, to: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var steps := 32
	for i in range(0, steps + 1):
		out.append(from.lerp(to, float(i) / float(steps)))
	return out


static func _arc_points(centre: Vector2, r: float, from_angle: float, to_angle: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var steps := 64
	for i in range(0, steps + 1):
		out.append(centre + Vector2.from_angle(lerpf(from_angle, to_angle, float(i) / float(steps))) * r)
	return out


func _line(pts: PackedVector2Array, from: Vector2, to: Vector2) -> void:
	var steps := 32
	for i in range(0, steps + 1):
		pts.append(from.lerp(to, float(i) / steps))


func _arc(pts: PackedVector2Array, centre: Vector2, r: float, from_angle: float, to_angle: float) -> void:
	var steps := 64
	for i in range(0, steps + 1):
		var ang := lerpf(from_angle, to_angle, float(i) / steps)
		pts.append(centre + Vector2.from_angle(ang) * r)


static func _mat(c: Color, rough: float) -> StandardMaterial3D:
	return BikeMaterials.make(c, rough)
