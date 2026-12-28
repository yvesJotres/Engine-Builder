class_name EngineModel
extends Node3D

# The engine drawn from the simulation's own numbers, and only the parts the simulation uses: crankshaft (webs, pin, shaft),
# flywheel, balancer, and per cylinder a barrel, head, plug, four valves with their two camshafts, piston, rod, exhaust port, intake runner, throttle body and injector.
# Sizes come from EngineSpec, Cylinder, EngineAir and FuelTank, so a bigger bore, a longer stroke or a different compression
# ratio changes what is drawn. Everything else (cases, fins, covers) is left out because nothing in the simulation depends on it.
# Single-cylinder engines are just one unit. V layouts are drawn from their bank and fire angles, as engine-sim's panigale_v4.mr places them.

const MM := Units.MM_TO_SCENE
const PITCH_FACTOR := EngineSpec.CYLINDER_PITCH_FACTOR # cylinder centre spacing, in bores
const ENGINE_LOW := 0.75 # scene units, how far the lowest engine part hangs below the crank (the balancer weight)

const BALANCER_WEIGHT_RADIUS := 0.12
const BALANCE_TEETH := 24
const IDLER_TEETH := 12
const EngineR1M := preload("res://scripts/model/engine/engine_r1m.gd")
const HeadR1M := preload("res://scripts/model/engine/head_r1m.gd")
const TIMING_LANE := 0.16 # room for both link plates, studs and running clearance


# The photographed four-cylinder case has no separate forward shaft
# housing. Keep the simulator's inertia estimate out of that visual profile.
static func has_visible_balancer(spec: EngineSpec) -> bool:
	return spec.balancer_kg > 0.0 and spec.casting_profile != "ribbed_primary"


# A twin-cam head has a hump over each camshaft and the plug gallery between them.
func _twin_crown() -> bool:
	return not _sohc() and not _ohv()


func _timing_crank_radius(bore: float) -> float:
	return 0.175 if _inclined_head() else bore * 0.10 # clears the 28 mm crank journal; the cams turn at twice this


# The clutch's end of the engine carries the cam chain, outboard of the primary drive gear.
func _chain_on_right() -> bool:
	return _spec.cam_drive_side == "right" and _spec.layout == "inline"


func _enclosed_timing() -> bool:
	return _spec.cam_drive_style == "chain" and not _ohv() # a cam chain runs in oil, inside the block and head


static func balance_offset(spec: EngineSpec) -> Vector3:
	var sweep := EngineSpec.BALANCER_RADIUS * Units.M_TO_SCENE + BALANCER_WEIGHT_RADIUS
	var distance := crankcase_radius(spec) + sweep + 0.025
	var y := -minf(0.24, maxf(0.08, 0.60 - distance * 0.54))
	var tilt := asin(-y / distance) - deg_to_rad(spec.slant_deg)
	if spec.layout == "V":
		var bank_clear := spec.bore_mm * MM * 0.59 + sweep + 0.025
		tilt = maxf(tilt, deg_to_rad(spec.bank_angle * 0.5) - acos(clampf(bank_clear / distance, 0.0, 1.0)))
	return Vector3(0, -sin(tilt), cos(tilt)) * distance
const ReciprocatingParts := preload("res://scripts/model/engine/reciprocating_parts.gd")
const Revolved := preload("res://scripts/model/parts/revolved_mesh.gd")
const OilSystem := preload("res://scripts/model/engine/oil_system.gd")

const PISTON_CROWN := 0.30 # crown height above the piston pin, in bores, estimate
const PISTON_SKIRT := 0.32 # skirt depth below the pin, in bores, estimate
const HEAD_HEIGHT := 0.45 # in bores, estimate
const HEAD_RADIUS := 0.62 # in bores, estimate
const BARREL_WALL := 0.06 # scene units, 6 mm
const STEEL_DENSITY := 7800.0 # kg/m³
const STUB := 0.45 # scene units, crank shaft past the outer cylinder's throw on each side, holds the flywheel and the primary gear
const CAM_BASE := ValvetrainHardware.CAM_BASE
const LOBE_WIDTH := ValvetrainHardware.LOBE_WIDTH
const SOHC_PIVOT_VALVE := ValvetrainHardware.SOHC_PIVOT_VALVE
const OHV_RATIO := ValvetrainHardware.OHV_RATIO
const OHV_CAM_DROP := ValvetrainHardware.OHV_CAM_DROP
const OHV_CAM_SIDE := ValvetrainHardware.OHV_CAM_SIDE
const ValvetrainHardware = preload("res://scripts/model/engine/valvetrain_hardware.gd")
const CamProfile = preload("res://scripts/model/engine/cam_profile.gd")
const SideCover = preload("res://scripts/model/engine/side_cover.gd")
const BoostAttach = preload("res://scripts/model/engine/boost_attach.gd")
const CombustionVisuals = preload("res://scripts/model/engine/combustion_visuals.gd")
const ValvetrainParts = preload("res://scripts/model/engine/valvetrain_parts.gd")
const IgnitionHardware = preload("res://scripts/model/engine/ignition_hardware.gd")
const AirboxZx25r = preload("res://scripts/model/engine/airbox_zx25r.gd")
const AirCleaner = preload("res://scripts/model/engine/air_cleaner.gd")
var _airbox_top := -INF # lid of a drawn air cleaner, engine space
var _airbox_bounds := AABB() # air cleaner and ECU, engine space: what the tank arches over
var _rail_feed := Vector3.INF # where the hose plugs into the fuel rail, engine space
var _cam_profiles: Dictionary = {}
# Valve gear proportions, scaled off the cutaways in docs/valvetrain_references.md. ESTIMATE: no drawing gives the sizes.
const BUCKET_CROWN := 0.03
const BUCKET_SKIRT := 0.13
const STEM_PROUD := 0.025 # the tip above the retainer where a lever presses it
const RETAINER_BOSS := 0.03
const SPRING_SEAT := 0.58 # height above the valve face, in head heights
const FINGER_WIDTH := 0.07
const ROCKER_DROP := 0.05 # the rocker's ends below its shaft
const OHV_CAM_RISE := 0.47 # cam row above the crank centre
const OHV_CAM_SPACING := 0.26
const OHV_SHAFT_R := 0.04
const OHV_GEAR_TEETH := 24


var _pistons: Array[Node3D] = []
var _rods: Array[Node3D] = [] # rod groups, one per cylinder
var _rod_smalls: Array[MeshInstance3D] = []
var _rod_bigs: Array[MeshInstance3D] = []
var _pin_x: Array[float] = [] # cylinder position along the crank, scene units
var _pin_phase: Array[float] = [] # crank-pin angle per cylinder, degrees
var _plates: Array[MeshInstance3D] = [] # butterfly plate per throttle body
var _ports: Array[Vector3] = [] # exhaust port per cylinder, model space
var _port_directions: Array[Vector3] = []
var _cams: Array[Dictionary] = [] # each: node, intake flag, cylinder index
var _rotation_direction := -1.0
var _preset_id := ""
var _oe_parts: Dictionary
var _sohc_hw := {} # the SOHC lever geometry for the cylinder being built; empty for any other layout
var _timing_chains: Array[Dictionary] = []
var _timing_last_angle := 0.0
var _timing_crank_travel := 0.0
var _spec: EngineSpec # the spec the drawing was built from: its cam timing and lift drive the valves
var _valves: Array[Dictionary] = [] # each: node, seat height, intake flag, cylinder index; intake first within a cylinder
var _valve_spring_meshes := {} # by coil size: valves of one port share a mesh
var _banks: Array[Node3D] = [] # one per cylinder: the bank's own turned frame, so a test can ask which way it faces
var _throttle_bodies: Array[Node3D] = [] # one per cylinder: the drawn throttle body, carrying its length and bore
var _high_points: Array[Vector3] = [] # highest parts (plugs, throttle bodies), model space, so the tank can sit above them
var _injector_local := Vector3.ZERO # nozzle on the first throttle body, model space
var _throttle_local := Vector3.ZERO # centre of the first throttle body, model space
var _throttle_cable_local := Vector3.INF
var _intake_mouths: Array[Vector3] = [] # where each cylinder breathes in, model space: a velocity stack or a carburettor mouth
var _airbox_gap := 0.0 # scene units between the mouths and the airbox front wall: the rubber boot on a carburettor
var airbox_direction := Vector3(0.0, 0.0, -1.0) # the way the airbox lies from its mouths, model space
var _injector_points: Array[Vector3] = [] # every nozzle, model space: one per cylinder with an injector or a carburettor jet
var _carb_feed_points: Array[Vector3] = [] # external fuel inlets on carburettor float bowls
var _stroke := 0.0
var _rod_len := 0.0
var _crank_node: Node3D
var _crank_y := 0.0 # crank centre height, set so the piston pin bottoms out at y = 0
var _balance_idlers: Array[Node3D] = []
var _balancer: Node3D # counter-balancer shaft, turns opposite the crank
var _oil_pump_rotor: Node3D
var _oil_drive: Array[Node3D] = [] # the oil pump's chain sprockets (oil_system.gd)
var _flywheel: Node3D
var _span := 0.0 # distance between the outer cylinder centres
var _shaft_len := 0.0 # crank shaft between the stubs
var _assembled := false
var _covers: Array[Node3D] = []
var _inspection_shells: Array[Node3D] = []
var _two_stroke_exterior: Array[Node3D] = []
var _chambers: Array[Dictionary] = [] # per cylinder: the bank frame, the plug point and the bore, for the flame and spark
var _flames: Array[MeshInstance3D] = []
var _sparks: Array[MeshInstance3D] = []
var _spark_lights: Array[OmniLight3D] = []
var _spark_left: Array[float] = [] # s the spark still shows for
var _burn_seen: Array[float] = [] # burn fraction last frame, so this frame's ignition can be found
var _flame_level: Array[float] = [] # 0..1 brightness, held for FLAME_FADE after the burn ends
var _flame_front: Array[float] = [] # 0..1 of the way from the plug to the wall: the flame front's radius
var boost_model: Node3D # drawn turbo or blower, null when the engine has neither


# Height of the crank above the ground: the exhaust runs under the engine at the ground clearance, so the engine sits on it.
static func crank_world_y() -> float:
	return Ground.Y + ExhaustLayout.GROUND_CLEARANCE + ExhaustLayout.CAT_R + ExhaustLayout.COLLECTOR_R + ENGINE_LOW + 0.05


# True during the loading screen's staged start: a frame passes after each cylinder, so a big engine does not hold the screen still. Off, a build is
# one straight run, as it always was (nothing awaits).
var build_yield := false


func build(spec: EngineSpec, preset_id := "") -> void:
	_spec = spec
	_preset_id = preset_id
	_oe_parts = Presets.oe_parts(preset_id)
	_rotation_direction = float(_oe_parts.get("inline_crank_direction", -1.0)) if spec.layout == "inline" else -1.0
	if build_yield: # an `await` that does not need to wait still costs a frame, so the plain path never executes one
		await _build_engine(spec)
	else:
		_build_engine(spec)
	_bake_valvetrain_ride() # measure the drawn lobes and store the follower ride before the first pose
	if _side_pushrods() and not _cams.is_empty():
		_build_ohv_gears(_mat(Color(0.62, 0.63, 0.65), 0.35))
	_attach_boost_hardware(spec)
	# lean the whole engine about the crankshaft, which sits at its real height above the ground
	var rot := Basis(Vector3.RIGHT, deg_to_rad(spec.slant_deg))
	var c := _crank_node.position if _crank_node != null else Vector3.ZERO
	transform = Transform3D(rot, Vector3(0.0, crank_world_y() + spec.engine_rise_mm * MM, 0.0) - rot * c)


# Forced-induction hardware (turbo or blower): the drawing, its seating on the exhaust, the charge loop and the wheel spin live in
# boost_attach.gd. These keep the model's own entry points, which main.gd and the tests call.
func _attach_boost_hardware(spec: EngineSpec) -> void:
	BoostAttach.attach(self, spec)


func place_boost_on_exhaust(layout: ExhaustLayout) -> void:
	BoostAttach.place(self, layout)


func update_boost(shaft_rpm: float, crank_rpm: float, dt: float) -> void:
	BoostAttach.update(self, shaft_rpm, crank_rpm, dt)


# Inner radius of the crankcase shell about the crank centre line, scene units: it holds the counterweights, the web arms and
# the rod eyes at the crank pin with 0.02 to spare. The drawn shell and the gearbox spacing both read this, so the gearbox
# stands clear of the case it is drawn behind.
static func crankcase_inner_radius(spec: EngineSpec) -> float:
	var bore := spec.bore_mm * MM
	var r := spec.stroke_mm * MM * 0.5
	var rod_eye_radius := maxf(bore * 0.22, EngineSpec.CRANK_PIN_RADIUS * Units.M_TO_SCENE * 1.3)
	return maxf(spec.counterweight_radius_m() * Units.M_TO_SCENE, maxf(spec.web_arm_radius_m() * Units.M_TO_SCENE, r + rod_eye_radius)) + 0.02


# Outer radius of the crankcase shell, scene units (the inner radius and one wall).
static func crankcase_radius(spec: EngineSpec) -> float:
	return crankcase_inner_radius(spec) + spec.bore_mm * MM * 0.04


# How far the crankcase reaches behind the crank, scene units, once the engine is leaned about the crank by its slant: the
# shell is a box, so its corner swings out to radius × (cos + sin of the slant). Plus the raised bosses cast on some covers.
static func crankcase_reach(spec: EngineSpec) -> float:
	var lean := deg_to_rad(spec.slant_deg)
	return crankcase_radius(spec) * (absf(cos(lean)) + absf(sin(lean))) + spec.bore_mm * MM * 0.03


# Where the primary drive gear sits along the crank, on the world -X stub (the rider's RIGHT end, the bike facing +Z;
# the flywheel is on the +X stub, the rider's left), so the gearbox and clutch can line up.
# The cover's end plate stands bore/4 beyond the shaft's half length, so the gear sits that far out plus 0.03 of clearance.
func primary_gear_x() -> float:
	var bore := _spec.bore_mm * MM if _spec != null else 0.0
	return -(_shaft_len * 0.5 + maxf(0.2, bore * 0.25 + 0.03))


func _build_engine(spec: EngineSpec) -> void:
	for c in get_children():
		remove_child(c) # now, not at the end of the frame: the frame and exhaust measure what is under this node
		c.queue_free()
	_pistons.clear()
	_rods.clear()
	_rod_smalls.clear()
	_rod_bigs.clear()
	_pin_x.clear()
	_pin_phase.clear()
	_plates.clear()
	_ports.clear()
	_port_directions.clear()
	_valves.clear()
	_valve_spring_meshes.clear()
	_cams.clear()
	_cam_profiles.clear()
	_timing_chains.clear()
	_balance_idlers.clear()
	_timing_last_angle = 0.0
	_timing_crank_travel = 0.0
	_high_points.clear()
	_airbox_top = -INF
	_airbox_bounds = AABB()
	_rail_feed = Vector3.INF
	_injector_points.clear()
	_carb_feed_points.clear()
	_intake_mouths.clear()
	_banks.clear()
	_throttle_bodies.clear()
	_throttle_cable_local = Vector3.INF
	_covers.clear()
	_inspection_shells.clear()
	_oil_pump_rotor = null
	_oil_drive = []
	_two_stroke_exterior.clear()
	_chambers.clear()
	_flames.clear()
	_sparks.clear()
	_spark_lights.clear()
	_spark_left.clear()
	_burn_seen.clear()
	_flame_level.clear()
	_flame_front.clear()
	_airbox_gap = 0.0

	var n := spec.cylinders
	var bore := spec.bore_mm * MM
	var s := spec.stroke_mm * MM
	var r := s * 0.5
	var L := s * spec.rod_ratio
	_stroke = s
	_rod_len = L
	_crank_y = r - L
	var pitch := bore * spec.cylinder_pitch_factor
	_span = (n - 1) * pitch
	var fire := FiringOrders.for_spec(spec)
	# Each cylinder's bank angle and its crank-pin angle. As engine-sim's panigale_v4.mr places them, wires 1 and 3 (cylinders 1 and 3)
	# are on the -45 degree bank and wires 2 and 4 on the +45 degree bank. A pin angle is bank angle + fire angle, so the
	# cylinders on one pin share it: a V takes two pins, 120 degrees apart, as the wiring implies.
	var alpha: Array[float] = []
	var pin_deg: Array[float] = []
	var is_v := spec.layout == "V" or spec.layout == "boxer"
	var is_w := spec.layout == "W"
	var shared_pairs := is_v and spec.shared_v_crankpins
	var boxer := is_v and spec.layout == "boxer"
	for i in n:
		var a := (spec.bank_angle * 0.5 if i % 2 == 1 else -spec.bank_angle * 0.5) if is_v else 0.0
		if spec.v3r_style and is_v and n == 3:
			a = -a # two cylinders lean towards the front of the motorcycle
		if is_w:
			var outer := spec.bank_angle * 0.5
			var inner := 7.5
			a = [-outer - inner, -outer + inner, outer - inner, outer + inner][i % 4]
		alpha.append(a)
		if boxer:
			pin_deg.append(fposmod([0.0, 120.0, 240.0][i % 3] - _rotation_direction * fire[i], 360.0))
		else:
			pin_deg.append(fposmod(a - _rotation_direction * fire[i], 360.0))
	# pins: one per unique pin angle (V), so cylinders that share a pin share its x position; one per cylinder inline
	var pins: Array[float] = []
	var pin_of: Array[int] = []
	for i in n:
		if is_w:
			pins.append(pin_deg[i])
			pin_of.append(int(i / 4.0))
			continue
		if boxer:
			pin_of.append(i % 3)
			if i < 3:
				pins.append(pin_deg[i])
			continue
		if shared_pairs:
			if i % 2 == 0:
				pins.append(pin_deg[i])
			pin_of.append(int(i / 2.0))
			continue
		if is_v:
			# A dual-pin V gives every cylinder its own journal, even when two of them sit at the same angle (0 or
			# 360 degrees of separation). Merging them by angle drew a single-pin crank while the firing was dual-pin.
			pins.append(pin_deg[i])
			pin_of.append(pins.size() - 1)
			continue
		# inline: one pin per cylinder
		pins.append(pin_deg[i])
		pin_of.append(pins.size() - 1)
	var stations := ceili(n / 4.0) if is_w else pins.size()
	_span = (stations - 1) * pitch
	_shaft_len = _span + spec.crank_ends_mm * MM

	var steel := _metal_surface(Color(0.45, 0.45, 0.48), 0.4)
	var iron := _metal_surface(Color(0.2, 0.2, 0.22), 0.5)
	var alu := _metal_surface(Color(0.6, 0.6, 0.63), 0.35)
	# shortcut: estimated casting contour and shaft openings; replace with measured factory geometry.
	var case_inner_radius := crankcase_inner_radius(spec)
	var case_wall := bore * 0.04
	var case_radius := crankcase_radius(spec)
	var case := MeshInstance3D.new()
	var case_length := _shaft_len + bore * 0.5
	var journal_hole := EngineSpec.MAIN_JOURNAL_RADIUS * Units.M_TO_SCENE + 0.02
	var unit_case := spec.vehicle_type != "car" and not spec.gear_ratios.is_empty() and not GearboxModel.CASE_CONFLICTS.has(_preset_id)
	if _oe_parts.get("casting_detail") == "crossplane_inline_four":
		case.mesh = EngineR1M.crankcase(spec, _make_case_shell(case_length, case_radius, case_wall, journal_hole), case_length * 0.5)
	elif unit_case:
		var casting := preload("res://scripts/model/engine/transmission_casting.gd").new()
		case.mesh = casting.build(spec, case_length, case_radius, case_wall, journal_hole, stations, pitch)
		case.set_meta("sump_floor", casting.sump_floor)
	else:
		case.mesh = _make_case_shell(case_length, case_radius, case_wall, journal_hole)
	var light_casting: bool = spec.casting_profile == "ribbed_primary" or _oe_parts.get("casting_detail") == "inline_twin_ribbed" or _oe_parts.get("casting_detail") == "crossplane_inline_four"
	var case_material := (alu if light_casting else iron).duplicate() as StandardMaterial3D
	case_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	case.material_override = case_material
	case.position = Vector3(0, _crank_y, 0)
	add_child(case)
	case.name = "CrankcaseCover"
	_covers.append(case)
	if _oe_parts.get("casting_detail") == "inline_twin_ribbed" and spec.layout == "inline" and n == 2 and spec.stroke_type != "two_stroke":
		# shortcut: raised cast bosses suggest the MC51 exterior; replace with measured profiles.
		for side in [-1.0, 1.0]:
			for end in [-1.0, 1.0]:
				var boss := _add_cyl(case, case_radius * 0.34, bore * 0.05, Vector3(end * _shaft_len * 0.23, -case_radius * 0.12, side * case_radius), alu)
				boss.name = "CaseBoss%d_%d" % [int(end), int(side)]
				boss.rotation.x = PI * 0.5
				_covers.append(boss)
	# crank: nose pulley, main journals, counterweights, crank pins and the flywheel flange, built by Crankshaft from
	# EngineSpec's own sizes, so the drawing and crank_mass_kg()/crank_inertia() describe the same hardware
	var m := Units.M_TO_SCENE
	var crank_layout: Array = []
	for k in pins.size():
		var x := -(stations - 1) * pitch * 0.5 + (pin_of[k] if is_w else k) * pitch
		crank_layout.append({"deg": pins[k], "x": x})
	var crank := Crankshaft.new()
	# Give each bank its own lane between the case and the alternator.
	# Extend only the flywheel end so the primary gear stays on the clutch plane.
	var drive_banks := {}
	if spec.stroke_type != "two_stroke" and not _chain_on_right():
		for angle in alpha:
			drive_banks[angle] = true
	var cover_start := case_length * 0.5 + TIMING_LANE * drive_banks.size()
	var extension := cover_start + 0.16 - (_shaft_len * 0.5 + STUB)
	if _chain_on_right():
		extension -= 0.06 # nothing turns between the case and the rotor on this side
	else:
		extension = maxf(0.0, extension)
	crank.build(spec, crank_layout, pitch, _shaft_len * 0.5 + STUB, extension, _shaft_len * 0.5 + 0.01)
	_crank_node = crank
	_crank_node.position = Vector3(0, _crank_y, 0)
	add_child(_crank_node)
	_flywheel = crank.flywheel
	# the alternator cover: closes over the flywheel and stator on the +X side, from the case end face outward
	# shortcut: round shell sized to the flywheel with 10 mm margin; replace with the measured stator cover.
	var fw_t := clampf(spec.flywheel_width_mm, 5.0, 120.0) * Units.MM_TO_SCENE
	var fw_r := maxf(spec.rotor_radius_m() * Units.M_TO_SCENE, 0.05)
	var alternator_cover := SideCover.build(Vector2(_crank_y, 0.0), fw_r, Vector2(_crank_y, 0.0), fw_r, cover_start, _flywheel.position.x + fw_t * 0.5 + 0.06, 0.1, 0.03, case_material)
	alternator_cover.name = "AlternatorCover"
	add_child(alternator_cover)
	_covers.append(alternator_cover)
	if not drive_banks.is_empty():
		# The rotor cup sits beyond the timing lanes. Bosses carry the back
		# plate from the lower crankcase, below both chain runs.
		var plate := _add_rod_eye(self, fw_r + 0.099, journal_hole, 0.014, alu)
		plate.name = "AlternatorBackplate"
		plate.position = Vector3(cover_start + 0.007, _crank_y, 0)
		plate.rotation.z = PI * 0.5
		_covers.append(plate)
		var length := cover_start - case_length * 0.5
		for i in (0 if _enclosed_timing() else 3):
			var axis := Vector3.DOWN.rotated(Vector3.RIGHT, (i - 1) * 0.55)
			var at := Vector3(cover_start - length * 0.5, _crank_y, 0) + axis * 0.30
			var post := _add_cyl(self, 0.038, length, at, steel)
			post.name = "AlternatorPost%d" % i
			post.rotation.z = PI * 0.5
	if spec.vehicle_type != "car":
		_build_stator(fw_r, fw_t, steel)
	# shortcut: generic bearing supports sized to the drawn journals; replace with measured case geometry.
	for journal in crank.journals:
		var journal_mesh := journal.mesh as CylinderMesh
		var support_radius := journal_mesh.top_radius * 1.45
		var support_width := minf(journal_mesh.height * 0.7, bore * 0.15)
		var support := _add_rod_eye(self, support_radius, journal_mesh.top_radius, support_width, alu)
		support.name = "MainBearingSupport%d" % _inspection_shells.size()
		support.position = Vector3(journal.position.x, _crank_y, 0)
		support.rotation.z = PI / 2.0
		_inspection_shells.append(support)
		# shortcut: simple support webs connect to the estimated case; replace with measured bulkheads.
		var web_length := case_inner_radius - support_radius
		if web_length > 0.0:
			for axis in [Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
				var web_size := Vector3(support_width, support_radius * 0.4, support_radius * 0.4)
				if axis.y != 0.0:
					web_size.y = web_length
				else:
					web_size.z = web_length
				var web := _add_box(self, web_size, support.position + axis * (support_radius + web_length * 0.5), alu)
				web.name = "BearingWeb%d" % _inspection_shells.size()
				web.set_meta("journal_x", journal.position.x)
				_inspection_shells.append(web)
	if spec.stroke_type != "two_stroke" and not _oe_parts.get("dry_sump", false):
		if _oe_parts.get("oil_model") == "crossplane_inline_four":
			EngineR1M.build(self, case_material)
		else:
			_build_oil_pan(bore, case_radius, alu)
	if _oe_parts.get("casting_detail") == "inline_twin_ribbed" and spec.layout == "inline" and n == 2 and spec.stroke_type != "two_stroke":
		_build_cbr250rr_oil_parts(bore, case_radius, alu, steel)

	for i in n:
		var x := -(stations - 1) * pitch * 0.5 + pin_of[i] * pitch
		if shared_pairs and (i % 2 == 1 or i + 1 < n):
			x += (-1.0 if i % 2 == 0 else 1.0) * bore * 0.075
		_pin_x.append(x)
		_pin_phase.append(-fire[i]) # crank - fire, as the simulator's cylinder phase

	# balancer shaft below and ahead of the crank, its weight of balancer_kg at BALANCER_RADIUS, turning opposite the crank
	_balancer = Node3D.new()
	_balancer.name = "BalanceShaft"
	_balancer.position = Vector3(0.0, _crank_y, 0.0) + balance_offset(spec)
	add_child(_balancer)
	var bal_r := BALANCER_WEIGHT_RADIUS
	var bal_len := spec.balancer_kg / STEEL_DENSITY / (PI * pow(bal_r / m, 2.0)) * m
	if has_visible_balancer(spec):
		_build_balance_drive(steel, iron)
		var bal_weight := _add_cyl(_balancer, bal_r, bal_len, Vector3(0.0, -EngineSpec.BALANCER_RADIUS * m, 0.0), iron)
		bal_weight.name = "BalancerWeight"
		bal_weight.rotation.z = PI / 2.0
		var web_x := minf(bal_len * 0.34, _shaft_len * 0.37)
		for side in [-1.0, 1.0]:
			var bridge := _add_box(_balancer, Vector3(minf(bal_len * 0.18, 0.055), 0.105, 0.092),
				Vector3(side * web_x, -0.10, 0), iron)
			bridge.name = "EccentricWeb" + ("L" if side < 0 else "R")

	# each cylinder sits in its own bank, turned by its bank angle about the crank centre; inline banks are not turned
	var centre := Vector3(0.0, _crank_y, 0.0)
	var timing_banks: Array[float] = []
	var casting_banks := {}
	if spec.block_model == "bank_casting" and spec.stroke_type != "two_stroke":
		for i in n:
			if not casting_banks.has(alpha[i]):
				casting_banks[alpha[i]] = []
			casting_banks[alpha[i]].append(i)
	for i in n:
		var rot := Basis(Vector3.RIGHT, deg_to_rad(alpha[i]))
		var xf := Transform3D(rot, centre - rot * centre)
		var bank := Node3D.new()
		bank.transform = xf
		bank.name = "Bank%d" % i
		add_child(bank)
		_banks.append(bank)
		# a bank's exhaust leaves on its outside and its intake faces the valley, so the sign of the lean picks the side;
		# an upright cylinder has no valley, and keeps the exhaust at the front
		var outboard := -1.0 if alpha[i] < 0.0 else 1.0
		var shares_casting: bool = casting_banks.has(alpha[i]) and casting_banks[alpha[i]].size() > 1
		_build_cylinder(spec, _pin_x[i], bore, s, alu, steel, i, bank, xf, outboard, shares_casting)
		if build_yield:
			await get_tree().process_frame
		if spec.stroke_type != "two_stroke" and not timing_banks.has(alpha[i]):
			var bank_end := _pin_x[i]
			for j in alpha.size():
				if alpha[j] == alpha[i]:
					bank_end = minf(bank_end, _pin_x[j]) if _chain_on_right() else maxf(bank_end, _pin_x[j])
			_build_timing_drive(bank, _pin_x[i], bore, bank_end, timing_banks.size(), steel)
			timing_banks.append(alpha[i])
	_join_camshafts(alpha, bore * spec.cylinder_pitch_factor)
	if _hw().get("rocker_shaft", false):
		_build_rocker_shafts()
	if not casting_banks.is_empty():
		for angle in casting_banks:
			var cylinders: Array = casting_banks[angle]
			if cylinders.size() > 1:
				_build_shared_castings(cylinders, -1.0 if angle < 0.0 else 1.0, bore, s, steel)
		if _oe_parts.get("casting_detail") == "inline_twin_ribbed" and spec.layout == "inline" and n == 2:
			_build_cbr250rr_coolant_paths(bore, s)
	if spec.induction == "injection" and spec.resolved_intake_display() == "stock":
		if _oe_parts.get("air_cleaner") == "side_elbow":
			AirboxZx25r.build(self, bore)
		else:
			AirCleaner.build(self, _preset_id)
	IgnitionHardware.build(self, bore)
	if spec.layout == "inline" and spec.stroke_type != "two_stroke":
		_build_inline_deck(bore, case_radius, case_material)
	if spec.vehicle_type != "car" and has_node("OilPan"):
		OilSystem.build(self, bore, not has_node("OilPumpHousing"))
	if spec.induction == "injection" and _injector_points.size() > 1:
		IntakeModel.build_fuel_rail(self, steel)
		if _oe_parts.get("air_cleaner") == "side_elbow":
			AirboxZx25r.build_injectors(self)
	# fuel-injected four-strokes breathe straight from their velocity stacks for now; only carburettors get the airbox
	if spec.induction == "carburettor" and not _intake_mouths.is_empty():
		IntakeModel.build_airbox(self, spec, steel)
	if IntakeModel._has_side_cleaner(self) and _intake_mouths.size() == 2:
		IntakeModel.build_side_cleaner(self, steel)
	_update_shadow_lod()
	set_assembled_view(_assembled)


# shortcut: rounded lower casting with a flat open cylinder deck; use measured OEM contours when available.
static func _make_case_shell(length: float, radius: float, wall: float, shaft_hole: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 64
	var hole_radius := shaft_hole / cos(PI / float(count))
	for i in count:
		var a := Vector2.from_angle(TAU * float(i) / count)
		var b := Vector2.from_angle(TAU * float(i + 1) / count)
		var oa := _case_profile(a, radius)
		var ob := _case_profile(b, radius)
		var ca := _case_profile(a, radius - wall)
		var cb := _case_profile(b, radius - wall)
		var left := -length * 0.5
		var right := length * 0.5
		# Leave the upper deck open for the cylinders; connect the inner and outer lips.
		# the deck above the cylinders is open; behind the crank the gearbox top is closed
		var open_deck := oa.x >= radius - 0.00001 and ob.x >= radius - 0.00001 and absf(oa.y) <= radius + 0.00001 and absf(ob.y) <= radius + 0.00001
		if not open_deck:
			var normal := Vector3(0, ob.y - oa.y, oa.x - ob.x).normalized()
			_case_quad(surface, Vector3(left, oa.x, oa.y), Vector3(right, oa.x, oa.y), Vector3(right, ob.x, ob.y), Vector3(left, ob.x, ob.y), normal)
			_case_quad(surface, Vector3(left, ca.x, ca.y), Vector3(left, cb.x, cb.y), Vector3(right, cb.x, cb.y), Vector3(right, ca.x, ca.y), -normal)
		else:
			_case_quad(surface, Vector3(left, oa.x, oa.y), Vector3(right, oa.x, oa.y), Vector3(right, ca.x, ca.y), Vector3(left, ca.x, ca.y), Vector3.UP)
		for side in [-1.0, 1.0]:
			var outer_x: float = side * length * 0.5
			var inner_x: float = side * (length * 0.5 - wall)
			var ia := a * hole_radius
			var ib := b * hole_radius
			_case_quad(surface, Vector3(outer_x, oa.x, oa.y), Vector3(outer_x, ob.x, ob.y), Vector3(outer_x, ib.x, ib.y), Vector3(outer_x, ia.x, ia.y), Vector3(side, 0, 0))
			_case_quad(surface, Vector3(inner_x, oa.x, oa.y), Vector3(inner_x, ob.x, ob.y), Vector3(inner_x, ib.x, ib.y), Vector3(inner_x, ia.x, ia.y), Vector3(-side, 0, 0))
			var inward := -(a + b).normalized()
			_case_quad(surface, Vector3(outer_x, ia.x, ia.y), Vector3(outer_x, ib.x, ib.y), Vector3(inner_x, ib.x, ib.y), Vector3(inner_x, ia.x, ia.y), Vector3(0, inward.x, inward.y))
	return preload("res://scripts/model/parts/mesh_finish.gd").commit(surface, 40.0, true)


static func _case_profile(direction: Vector2, radius: float) -> Vector2:
	var at := direction * (radius / maxf(absf(direction.x), absf(direction.y)))
	var corner := radius * 0.4
	if at.x >= -radius + corner or absf(at.y) <= radius - corner:
		return at
	var centre := Vector2(-radius + corner, signf(at.y) * (radius - corner))
	var projection := direction.dot(centre)
	return direction * (projection + sqrt(maxf(projection * projection - centre.length_squared() + corner * corner, 0.0)))

static func _case_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	surface.set_normal(normal)
	surface.set_uv(Vector2.ZERO)
	for vertex in [a, b, c, a, c, d]:
		surface.add_vertex(vertex)


func _build_inline_deck(bore: float, case_radius: float, material: Material) -> void:
	var base := _crank_y + case_radius - 0.016
	var top := -(PISTON_SKIRT + 0.03) * bore
	if top - base <= 0.024:
		return
	# The upper case casting rises to the cylinder base. Leave its interior
	# open and put the bore registers in the thin mounting face.
	var case_half_width := (_shaft_len + bore * 0.5) * 0.5
	var deck_half_width := (_span + bore * 1.18) * 0.5
	var deck_half_depth := bore * 0.59
	var lower := _deck_corners(case_half_width, case_radius, base)
	var upper := _deck_corners(deck_half_width, deck_half_depth, top)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var j := (i + 1) % 4
		var outward := (lower[j] - lower[i]).cross(upper[i] - lower[i]).normalized()
		_case_quad(surface, lower[i], lower[j], upper[j], upper[i], outward)
	var skirt := MeshInstance3D.new()
	skirt.name = "CrankcaseDeckWalls"
	skirt.mesh = surface.commit()
	skirt.material_override = material
	add_child(skirt)
	_covers.append(skirt)
	var face := _make_barrel(self, Vector3(deck_half_width * 2.0, 0.037, deck_half_depth * 2.0),
		Vector3(0.0, top - 0.025, 0.0), bore, _pin_x, material)
	face.name = "CrankcaseMountingDeck"
	_covers.append(face)


static func _deck_corners(half_width: float, half_depth: float, y: float) -> PackedVector3Array:
	return PackedVector3Array([
		Vector3(-half_width, y, half_depth), Vector3(half_width, y, half_depth),
		Vector3(half_width, y, -half_depth), Vector3(-half_width, y, -half_depth),
	])


# The oil pan every wet-sump four-stroke carries under its crankcase, with cooling ribs. A two-stroke has no sump (its crankcase is the charge pump) and the
# Bugatti W16 is dry-sump, so neither gets one. shortcut: box pan sized from the bore and case; replace with measured casting dimensions.
static func oil_pan_size(bore: float, case_radius: float, shaft_length: float) -> Vector3:
	return Vector3(shaft_length * 0.7, bore * 0.18, case_radius * 1.4)


func _build_oil_pan(bore: float, case_radius: float, aluminium: Material) -> void:
	var size := oil_pan_size(bore, case_radius, _shaft_len)
	var pan_height := size.y
	var pan_top := _crank_y - case_radius
	var pan := _add_box(self, size, Vector3(0, pan_top - pan_height * 0.5, 0), aluminium)
	pan.name = "OilPan"
	_covers.append(pan)
	for i in 6:
		for side in [-1.0, 1.0]:
			var rib := _add_box(pan, Vector3(bore * 0.035, pan_height * 0.8, bore * 0.035), Vector3((float(i) - 2.5) * _shaft_len * 0.1, -pan_height * 0.1, side * case_radius * 0.7), aluminium)
			rib.name = "SumpRib%d_%d" % [i, int(side)]
			_covers.append(rib)


func _build_cbr250rr_oil_parts(bore: float, case_radius: float, aluminium: Material, steel: Material) -> void:
	# shortcut: catalogue confirms these parts; their dimensions and positions are illustrative until measured.
	var pan_height := bore * 0.18
	# The pan bolts to the casting's flat sump floor, level with the bike, as far forward as the flat runs (Honda 2017
	# cutaway: under the lower case). Its size and fore-aft place are estimates.
	var pan := get_node("OilPan") as MeshInstance3D
	var mount: Vector3 = get_node("CrankcaseCover").get_meta("sump_floor")
	pan.basis = Basis(Vector3.RIGHT, -deg_to_rad(_spec.slant_deg))
	var pan_size := oil_pan_size(bore, case_radius, _shaft_len)
	pan.position = Vector3(0, _crank_y, 0) + pan.basis * Vector3(0, mount.x - pan_height * 0.5, mount.z - pan_size.z * 0.5)
	# Drive: a 21T gear on the clutch end of the crank meshes with the pump's 43T driven gear (Honda parts catalogue
	# K64N, E-16 ref. 18 and E-14 ref. 5). Tooth counts sourced; module, centre distance and position are estimates.
	# The pump sits 22 deg below level behind the crank: clear of the gearbox mainshaft above and the drawn casing below.
	var offset := Vector3(0.0, -0.56 * bore, -0.62 * bore) # crank axis to pump axis
	var tooth_module := 2.0 * offset.length() / (21.0 + 43.0)
	var line := atan2(offset.z, offset.y)
	# shortcut: E-16 puts this gear outboard of the primary drive gear; there the 43T gear runs into the clutch as modelled,
	# so both sit inboard of it until the clutch and pump positions are measured.
	var gear_x := -(_shaft_len * 0.5 - bore * 0.1)
	var pump_x := gear_x + bore * 0.12
	var reach := pump_x - gear_x # pump shaft, out to its gear
	var drive_gear := _add_drive_gear(_crank_node, "OilPumpDriveGear", 21, tooth_module, (_crank_node as Crankshaft).journals[0].mesh.top_radius, bore * 0.07, line, steel)
	drive_gear.position.x = gear_x
	var pump := _add_cyl(self, bore * 0.14, bore * 0.12, Vector3(pump_x, _crank_y, 0.0) + offset, steel)
	pump.name = "OilPumpHousing"
	pump.rotation.z = PI / 2.0
	_inspection_shells.append(pump)
	_oil_pump_rotor = Node3D.new()
	_oil_pump_rotor.name = "OilPumpRotor"
	pump.add_child(_oil_pump_rotor)
	var rotor := _add_cyl(_oil_pump_rotor, bore * 0.07, reach + bore * 0.14, Vector3(0, reach * 0.5, 0), aluminium)
	rotor.name = "RotorShaft"
	_add_box(_oil_pump_rotor, Vector3(bore * 0.04, bore * 0.02, bore * 0.04), Vector3(bore * 0.045, -bore * 0.12, 0), aluminium).name = "RotationMark"
	var driven := _add_drive_gear(_oil_pump_rotor, "OilPumpDrivenGear", 43, tooth_module, bore * 0.07, bore * 0.07, line + PI + PI / 43.0, steel)
	driven.position.y = reach # the housing's local y is the model's -x
	driven.rotation.z = -PI / 2.0
	var strainer := _add_box(self, Vector3(bore * 0.3, pan_height * 0.25, bore * 0.25), pan.transform * Vector3(-_shaft_len * 0.28, -pan_height * 0.2, case_radius * 0.5), steel) # front of the pan: the pickup clears the gearbox
	strainer.name = "OilPickupStrainer"
	strainer.basis = pan.basis
	_inspection_shells.append(strainer)
	# shortcut: schematic oil connections, replace with the engine's measured passage routing.
	var oil_mat := _mat(Color(0.72, 0.49, 0.14), 0.5)
	var oil_radius := bore * 0.015
	_add_schematic_connection("OilSchematicPickup", strainer.position, pump.position, oil_radius, oil_mat)
	var header_z := -case_radius + oil_radius
	var header_y := _crank_y + bore * 0.3 # over the top of the 43T pump gear
	var pump_header := Vector3(pump.position.x, header_y, header_z)
	_add_schematic_connection("OilSchematicPumpFeed", pump.position, pump_header, oil_radius, oil_mat)
	var journals := (_crank_node as Crankshaft).journals
	var left := pump_header.x
	var right := pump_header.x
	for journal in journals:
		left = minf(left, journal.position.x)
		right = maxf(right, journal.position.x)
	_add_schematic_connection("OilSchematicMainGallery", Vector3(left, header_y, header_z), Vector3(right, header_y, header_z), oil_radius, oil_mat)
	for i in journals.size():
		var journal := journals[i]
		var bearing_radius := (journal.mesh as CylinderMesh).top_radius * 1.45
		_add_schematic_connection("OilSchematicBearing%d" % i, Vector3(journal.position.x, header_y, header_z), Vector3(journal.position.x, _crank_y, -bearing_radius), oil_radius, oil_mat)


# A spur gear about the x axis, one tooth pointing at angle `phase` from +y toward +z.
func _add_drive_gear(parent: Node3D, part_name: String, teeth: int, tooth_module: float, hole: float, width: float, phase: float, material: Material) -> Node3D:
	var gear := Node3D.new()
	gear.name = part_name
	parent.add_child(gear)
	var pitch := tooth_module * teeth * 0.5
	_add_rod_eye(gear, pitch - 0.95 * tooth_module, hole, width, material).rotation.z = PI / 2.0
	for t in teeth:
		var a := phase + TAU * t / teeth
		var tooth := _add_box(gear, Vector3(width, 2.0 * tooth_module, 1.4 * tooth_module), Vector3(0, cos(a), sin(a)) * pitch, material)
		tooth.rotation.x = a
	return gear


func _build_cbr250rr_coolant_paths(bore: float, stroke: float) -> void:
	# shortcut: pump position and connected passages are schematic until measured.
	var deck := stroke + PISTON_CROWN * bore + stroke / (_spec.compression_ratio - 1.0)
	var jacket_top := deck
	var jacket_bottom := -(PISTON_SKIRT + 0.03) * bore
	var header_y := jacket_top + _head_height(bore) * 0.35
	var z := -bore * 0.55
	var coolant := _mat(Color(0.12, 0.48, 0.78), 0.3)
	var radius := bore * 0.025
	var pump_pos := Vector3(_pin_x[-1] + bore * 0.74, jacket_bottom, z)
	var pump := _add_cyl(self, bore * 0.12, bore * 0.12, pump_pos, _mat(Color(0.48, 0.5, 0.53), 0.48))
	pump.name = "CoolingSchematicWaterPump"
	pump.rotation.z = PI * 0.5
	_inspection_shells.append(pump)
	_add_schematic_connection("CoolingSchematicInletHeader", Vector3(_pin_x[0], jacket_bottom, z), pump_pos, radius, coolant)
	for i in _pin_x.size():
		_add_schematic_connection("CoolingSchematicHeadPassage%d" % i, Vector3(_pin_x[i], jacket_top, z), Vector3(_pin_x[i], header_y, z), radius, coolant)
	_add_schematic_connection("CoolingSchematicHeadHeader", Vector3(_pin_x[0], header_y, z), Vector3(_pin_x[-1], header_y, z), radius, coolant)


func _add_schematic_connection(part_name: String, from: Vector3, to: Vector3, radius: float, material: Material) -> void:
	var direction := to - from
	if direction.length_squared() < 1.0e-12:
		return
	var connection := _add_cyl(self, radius, direction.length(), (from + to) * 0.5, material)
	connection.name = part_name
	connection.quaternion = Quaternion(Vector3.UP, direction.normalized())
	connection.set_meta("from", from)
	connection.set_meta("to", to)
	_inspection_shells.append(connection)


func _build_shared_castings(indices: Array, outboard: float, bore: float, stroke: float, steel: Material) -> void:
	var centres: Array = []
	for i in indices:
		centres.append(_pin_x[i])
	for i in indices:
		for prefix in ["CylinderCover", "HeadCover", "HeadGasket", "RockerCover"]:
			var part := _banks[i].get_node_or_null(prefix + str(i))
			if part != null:
				_covers.erase(part)
				part.free()
	var bank: Node3D = _banks[indices[0]]
	var span: float = centres.max() - centres.min()
	var centre_x: float = (centres.max() + centres.min()) * 0.5
	var prefix := "Inline" if _spec.layout == "inline" else "Bank"
	var deck := stroke + PISTON_CROWN * bore + stroke / (_spec.compression_ratio - 1.0)
	var bottom := -(PISTON_SKIRT + 0.03) * bore
	var head_h := _head_height(bore)
	var exterior := _metal_surface(Color(0.48, 0.5, 0.53), 0.48)
	var thick := 1.09 if HeadR1M.fits(self) else bore * 1.18 # the R1M block is as deep as its head
	var barrel := _make_barrel(bank, Vector3(span + bore * 1.18, deck - bottom, thick),
		Vector3(centre_x, (deck + bottom) * 0.5, 0), bore, centres, exterior)
	barrel.name = prefix + "CylinderCasting"
	var half_h := (deck - bottom) * 0.5
	if HeadR1M.fits(self):
		HeadR1M.drill_block(barrel, barrel.position, bore, deck, centres, true)
	else:
		_drill(barrel, Vector3(0, deck - bottom, 0), centre_x, bore, centres, Vector2(-half_h + bore * 0.07, half_h - bore * 0.07), 1.0)
	_covers.append(barrel)
	# The applicable manufacturer catalogues list a separate cylinder and base gasket.
	var base_gasket := _make_barrel(bank, Vector3(span + bore * 1.18, bore * 0.018, bore * 1.18),
		Vector3(centre_x, bottom, 0), bore, centres, iron_material())
	base_gasket.name = prefix + "CylinderBaseGasket"
	_drill(base_gasket, Vector3(0, bore * 0.018, 0), centre_x, bore, centres)
	_covers.append(base_gasket)
	if HeadR1M.fits(self):
		var joint := _make_barrel(bank, Vector3(span + bore * 1.25, bore * 0.035, 1.11), Vector3(centre_x, deck, 0), bore, centres, iron_material())
		joint.name = prefix + "HeadGasket"
		HeadR1M.drill_block(joint, joint.position, bore, deck, centres, false)
		_covers.append(joint)
		HeadR1M.build(self, bank, bore, deck, centres)
		return
	var head := _make_head(bank, Vector3(span + bore * 1.24, head_h, bore * 1.24),
		Vector3(centre_x, deck + head_h * 0.5, 0), bore, centres, outboard)
	head.name = prefix + "CylinderHead"
	_drill(head, Vector3(0, head_h, 0), centre_x, bore, centres, _head_jacket(bore, head_h), -1.0)
	_covers.append(head)
	var gasket := _make_barrel(bank, Vector3(span + bore * 1.25, bore * 0.035, bore * 1.25),
		Vector3(centre_x, deck, 0), bore, centres, iron_material())
	gasket.name = prefix + "HeadGasket"
	_drill(gasket, Vector3(0, bore * 0.035, 0), centre_x, bore, centres, Vector2(-0.001, 0.001))
	_covers.append(gasket)
	var cover := _make_cam_cover(bank, centre_x, span + bore * _spec.cylinder_pitch_factor, bore, deck, head_h, centres)
	cover.name = prefix + "CamCover"
	_covers.append(cover)
	for x in _stud_xs(bore, centres):
		for side in [-1.0, 1.0]:
			_add_cyl(head, bore * 0.08, bore * 0.04, Vector3(x - centre_x, head_h * 0.5, side * bore * 0.47), steel)


# Cross section through the two cam crowns and the lower plug gallery.
# See docs/engine_block_references.md for the end and top views. Keep
# the original roof over each swept lobe and form the cavity with the
# same section, inset by the existing roof stock.
static func _cam_roof(parent: CSGBox3D, size: Vector3, sweep: float, inset: float) -> void:
	var roof := CSGPolygon3D.new()
	roof.name = "CamArch"
	roof.operation = CSGShape3D.OPERATION_INTERSECTION
	roof.rotation.y = PI * 0.5
	roof.depth = size.x * 2.0
	roof.position = Vector3(size.x, -parent.position.y, 0)
	var half := size.z * 0.5
	var top := size.y * 0.5
	var shoulder := half - sweep
	var section := PackedVector2Array([Vector2(half, -size.y), Vector2(half, top - sweep)])
	for i in range(1, 9):
		var angle := PI * 0.5 * i / 8
		section.append(Vector2(shoulder, top - sweep) + Vector2.from_angle(angle) * (sweep - inset))
	section.append(Vector2(shoulder - sweep, top - inset))
	for i in range(1, 9):
		var angle := PI * 0.5 * i / 8
		section.append(Vector2(shoulder - sweep, top - sweep) + Vector2(-sin(angle), cos(angle)) * (sweep - inset))
	var polygon := section.duplicate()
	for i in range(section.size() - 1, -1, -1):
		polygon.append(Vector2(-section[i].x, section[i].y))
	roof.polygon = polygon
	parent.add_child(roof)


func _make_cam_cover(bank: Node3D, x: float, width: float, bore: float, deck: float, head_h: float, centres: Array) -> CSGCombiner3D:
	# shortcut: contours and fasteners are illustrative; replace with measured castings when available.
	var bottom := deck + head_h
	var lift := maxf(_spec.intake_lift_mm, _spec.exhaust_lift_mm) * MM
	var top := deck + head_h * 1.1 + 2.0 * _cam_base() + lift + 0.05
	var size := Vector3(width + 0.08, top - bottom, maxf(bore * 1.24, (0.78 if _inclined_head() else bore * 0.44) + 2.0 * (_cam_base() + lift + _cam_lateral()) + 0.08))
	if _side_pushrods():
		var reach := bore * 0.5 + 0.28 - size.x * 0.5 # out over the pushrod ends, on the rider's right
		size.x += reach
		x -= reach * 0.5
	if _enclosed_timing() and _cams.size() >= 2:
		# wide enough to hold both cam sprockets, so the chain case runs flush with it
		for cam in _cams.slice(-2):
			size.z = maxf(size.z, 2.0 * (absf((cam.node as Node3D).position.z) + 2.0 * _timing_crank_radius(bore) + 0.08))
	var cover := CSGCombiner3D.new()
	var meets_tunnel := _enclosed_timing() and centres.size() == _spec.cylinders
	cover.position = Vector3(x, (top + bottom) * 0.5, 0)
	bank.add_child(cover)
	var casting := CSGBox3D.new()
	casting.name = "Casting"
	casting.size = size
	casting.material = _metal_surface(Color(0.56, 0.56, 0.57) if _spec.casting_profile == "ribbed_primary" else Color(0.22, 0.24, 0.26), 0.42)
	cover.add_child(casting)
	_bevel_casting(cover, size, 0.018)
	var twin_crown := _twin_crown()
	if twin_crown:
		_cam_roof(casting, size, _cam_base() + lift, 0.0)
	var cavity := CSGBox3D.new()
	cavity.name = "CamCavity"
	cavity.operation = CSGShape3D.OPERATION_SUBTRACTION
	cavity.size = size - Vector3(0.04, 0.01, 0.04)
	cavity.position.y = -0.025
	if meets_tunnel:
		# The bored inner wall of the tunnel closes this end of the head.
		cavity.size.x += 0.04
		cavity.position.x += -0.02 if _chain_on_right() else 0.02
	cover.add_child(cavity)
	if twin_crown:
		_cam_roof(cavity, size, _cam_base() + lift, (size.y - cavity.size.y) * 0.5 - cavity.position.y)
	for cx in centres:
		var well := CSGCylinder3D.new()
		well.name = "PlugWell%d" % cover.get_child_count()
		well.operation = CSGShape3D.OPERATION_SUBTRACTION
		well.radius = 0.0 if _oe_parts.get("angled_spark_plug", false) else IgnitionHardware.well_radius(bore)
		well.height = size.y + 0.1
		well.sides = 24
		well.position.x = float(cx) - x
		cover.add_child(well)
		for side in [-1.0, 1.0]:
			var seat := size.z * 0.5 - 1.5 * (_cam_base() + lift) if twin_crown else size.z * 0.39
			var bolt := _add_cyl(cover, 0.035, 0.025, Vector3(float(cx) - x, size.y * 0.5 + 0.0125, side * seat), _metal_surface(Color(0.62, 0.65, 0.68), 0.25))
			bolt.name = "CoverBolt%d" % cover.get_child_count()
			(bolt.mesh as CylinderMesh).radial_segments = 6
	return cover


static func _bevel_casting(parent: CSGCombiner3D, size: Vector3, bevel: float, edge_limit := INF) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var cut := CSGBox3D.new()
			cut.name = "CornerChamfer%d" % parent.get_child_count()
			cut.operation = CSGShape3D.OPERATION_SUBTRACTION
			cut.size = Vector3(bevel * sqrt(2.0), size.y + 0.02, bevel * sqrt(2.0))
			cut.position = Vector3(sx * size.x * 0.5, 0, sz * size.z * 0.5)
			cut.rotation.y = PI * 0.25
			parent.add_child(cut)


	# shortcut: generic edge bevels, replace with measured casting profiles when available.
	var edge := minf(minf(bevel, size.y * 0.2), edge_limit)
	for side in [-1.0, 1.0]:
		for top in [-1.0, 1.0]:
			var cut := CSGBox3D.new()
			cut.name = "EdgeChamfer%d" % parent.get_child_count()
			cut.operation = CSGShape3D.OPERATION_SUBTRACTION
			cut.size = Vector3(size.x + 0.02, edge * sqrt(2.0), edge * sqrt(2.0))
			cut.position = Vector3(0, top * size.y * 0.5, side * size.z * 0.5)
			cut.rotation.x = PI * 0.25
			parent.add_child(cut)


func set_assembled_view(assembled: bool) -> void:
	_assembled = assembled
	for cover in _covers:
		cover.visible = true
		_set_cover_opacity(cover, 1.0 if assembled else 0.20)
	for shell in _inspection_shells:
		shell.visible = not assembled
	for cover in _two_stroke_exterior:
		_set_cover_opacity(cover, 1.0 if assembled else 0.20)


static func _set_cover_opacity(cover: Node3D, alpha: float) -> void:
	var part: Node = cover.get_node_or_null("Casting") if cover is CSGCombiner3D else cover
	if not (part is MeshInstance3D or part is CSGPrimitive3D):
		return
	var current: Material = part.material_override if part is MeshInstance3D else part.material
	if current == null:
		return
	if not part.has_meta("opaque_material"):
		part.set_meta("opaque_material", current)
	var material: StandardMaterial3D = (part.get_meta("opaque_material") as StandardMaterial3D).duplicate()
	material.albedo_color.a = alpha
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if alpha < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
	if part is MeshInstance3D:
		part.material_override = material
	else:
		cover.material_override = material


func _head_height(bore: float) -> float:
	var intake_r := sqrt(Cylinder.runner_area_of(_spec) / PI) * Units.M_TO_SCENE
	var exhaust_r := _spec.header_primary_mm * 0.5 * MM if _spec.header_primary_mm > 0.0 else ExhaustLayout.PRIMARY_R
	return maxf(float(_hw().get("head_h", 0.65)) if _inclined_head() else HEAD_HEIGHT * bore, 2.0 * maxf(intake_r, exhaust_r) + 0.06)


func _inclined_head() -> bool:
	return _spec.stroke_type != "two_stroke"


func head_half_depth(bore: float) -> float:
	return maxf(bore * HEAD_RADIUS, 0.5) if _inclined_head() else bore * HEAD_RADIUS


func _valve_inclination(z: float, head_h: float, port = null) -> float:
	if not _inclined_head():
		return 0.0
	var hw: Dictionary = _hw()
	# sourced per-side angles from the cylinder axis; never mix them with an included angle.
	# bank mirroring (outboard) flips z's sign, so with a known port the tilt follows the PORT.
	if hw.has("intake_angle_deg") and not is_zero_approx(z):
		var deg: float
		if port == null:
			deg = float(hw.intake_angle_deg) if z < 0.0 else float(hw.exhaust_angle_deg)
		else:
			deg = float(hw.intake_angle_deg) if bool(port) else float(hw.exhaust_angle_deg)
		return signf(z) * deg_to_rad(deg)
	return atan2(signf(z) * 0.39 - z, head_h * 1.1 + _cam_base())


# Head stud positions along a casting: the two outer ends and one pair shared at each bore boundary.
static func _stud_xs(bore: float, centres: Array) -> Array:
	var sorted := centres.duplicate()
	sorted.sort()
	var xs: Array = [sorted[0] - bore * 0.47]
	for i in range(1, sorted.size()):
		xs.append((sorted[i - 1] + sorted[i]) * 0.5)
	xs.append(sorted[-1] + bore * 0.47)
	return xs


# Stud holes right through, and where the engine is liquid cooled a jacket ring round each bore
# from `jacket.x` to `jacket.y`, fed by four small holes through the face at `face` (-1 bottom, 1 top, 0 both).
# shortcut: layout follows a ZX-25R head gasket photo; every size is an estimate until measured.
func _drill(body: CSGCombiner3D, size: Vector3, at_x: float, bore: float, centres: Array, jacket := Vector2.ZERO, face := 0.0) -> void:
	for x in _stud_xs(bore, centres):
		for side in [-1.0, 1.0]:
			_cut_head_hole(body, "StudHole", Vector3(x - at_x, 0, side * bore * 0.47), bore * 0.06, size.y + 0.05, false)
	if _spec.block_model == "finned_block" or jacket == Vector2.ZERO:
		return
	for cx in centres:
		var x: float = cx - at_x
		if jacket.y - jacket.x > bore * 0.05:
			var ring := CSGCombiner3D.new()
			ring.name = "WaterJacket%d" % body.get_child_count()
			ring.operation = CSGShape3D.OPERATION_SUBTRACTION
			ring.position = Vector3(x, (jacket.x + jacket.y) * 0.5, 0)
			body.add_child(ring)
			_cut_head_hole(ring, "Outer", Vector3.ZERO, bore * 0.54, jacket.y - jacket.x, false)
			(ring.get_child(0) as CSGCylinder3D).operation = CSGShape3D.OPERATION_UNION
			_cut_head_hole(ring, "Liner", Vector3.ZERO, bore * 0.515, jacket.y - jacket.x + 0.02, false)
			for outline: CSGCylinder3D in ring.get_children():
				outline.sides = 32
		var from := -size.y * 0.5 - 0.02 if face <= 0.0 else jacket.y - 0.01
		var to := size.y * 0.5 + 0.02 if face >= 0.0 else jacket.x + 0.01
		for i in 4:
			var around := Vector2.from_angle(PI * (0.25 + 0.5 * i)) * bore * 0.56
			_cut_head_hole(body, "CoolantHole", Vector3(x + around.x, (from + to) * 0.5, around.y), bore * 0.03, to - from, false)


func _make_barrel(bank: Node3D, size: Vector3, at: Vector3, bore: float, cylinders: Array, material: Material) -> CSGCombiner3D:
	var barrel := CSGCombiner3D.new()
	barrel.position = at
	barrel.set_meta("barrel_envelope", true)
	bank.add_child(barrel)
	var casting := CSGBox3D.new()
	casting.name = "Casting"
	casting.size = size
	casting.material = material
	barrel.add_child(casting)
	# shortcut: corner size is estimated from bore; replace with measured casting profiles.
	var jacket := size.y > bore * 0.35 and _spec.block_model != "finned_block" and _spec.casting_profile == "ribbed_primary"
	_bevel_casting(barrel, size, bore * 0.14, bore * 0.032)
	if jacket:
		for cx in cylinders:
			_jacket_relief(barrel, size, bore, float(cx) - at.x, false)
		_jacket_relief(barrel, size, bore, 0, true)
	for i in cylinders.size():
		var hole := CSGCylinder3D.new()
		hole.name = "CylinderBore%d" % i
		hole.operation = CSGShape3D.OPERATION_SUBTRACTION
		hole.sides = 32
		hole.radius = bore * 0.5 / cos(PI / float(hole.sides))
		hole.height = size.y + 0.04
		hole.position.x = float(cylinders[i]) - at.x
		barrel.add_child(hole)
	return barrel


# A drafted recess around each liner leaves full-width deck and foot
# flanges, with vertical lands between adjacent jackets. Profile in bores.
static func _jacket_relief(body: CSGCombiner3D, size: Vector3, bore: float, centre: float, ends: bool) -> void:
	var half := (size.x if ends else size.z) * 0.5
	var rim := minf(0.085 * bore, size.y * 0.18)
	for side in [-1.0, 1.0]:
		var cut := CSGPolygon3D.new()
		cut.name = "JacketRelief%d" % body.get_child_count()
		cut.operation = CSGShape3D.OPERATION_SUBTRACTION
		cut.depth = size.y - 2.0 * rim
		cut.position = Vector3(centre, -cut.depth * 0.5, 0)
		cut.rotation.x = PI * 0.5
		var profile := PackedVector2Array()
		for p in [Vector2(-0.44, -0.04), Vector2(-0.37, 0.14), Vector2(-0.32, 0.15),
				Vector2(-0.22, 0.087), Vector2(-0.11, 0.05), Vector2(0, 0.038),
				Vector2(0.11, 0.05), Vector2(0.22, 0.087), Vector2(0.32, 0.15),
				Vector2(0.37, 0.14), Vector2(0.44, -0.04)]:
			var point := Vector2(p.x * bore, side * (half - p.y * bore))
			profile.append(Vector2(point.y, point.x) if ends else point)
		cut.polygon = profile
		body.add_child(cut)


# The head's jacket sits low round the chamber, under the ports.
func _head_jacket(bore: float, height: float) -> Vector2:
	var intake := sqrt(Cylinder.runner_area_of(_spec) / PI) * Units.M_TO_SCENE
	var exhaust := _spec.header_primary_mm * 0.5 * MM if _spec.header_primary_mm > 0.0 else ExhaustLayout.PRIMARY_R
	return Vector2(-height * 0.5 + bore * 0.07, minf(-height * 0.5 + bore * 0.2, -maxf(intake, exhaust) - bore * 0.03))


func _make_head(bank: Node3D, size: Vector3, at: Vector3, bore: float, cylinders: Array, outboard := 1.0) -> CSGCombiner3D:
	var head := CSGCombiner3D.new()
	head.position = at
	bank.add_child(head)
	if _inclined_head():
		size.z = maxf(size.z, 1.0)
	var casting := CSGBox3D.new()
	casting.name = "Casting"
	casting.size = size
	casting.material = _metal_surface(Color(0.48, 0.5, 0.53), 0.48)
	head.add_child(casting)
	_bevel_casting(head, size, bore * 0.14, bore * 0.055)
	if _spec.casting_profile == "ribbed_primary":
		_jacket_relief(head, size, bore, 0, true)
	for cylinder in cylinders:
		var cx: float = float(cylinder) - at.x
		_cut_plug_hole(head, cx, size.y, bore)
		var vpc := _drawn_valves()
		var n_in := int(ceilf(vpc * 0.5))
		for intake in [true, false]:
			var diameter := _valve_head(intake)
			var z := (-1.0 if intake else 1.0) * bore * 0.22 * outboard
			for offs in _valve_offsets(n_in if intake else vpc - n_in, minf(diameter, bore * 0.44)):
				var angle := _valve_inclination(z, size.y, intake)
				var seat_raise := minf(diameter, bore * 0.44) * 0.5 * absf(sin(angle))
				var centre_z := z + (size.y * 0.5 - seat_raise) * tan(angle)
				_cut_head_hole(head, "ValveBore", Vector3(cx + offs, 0, centre_z), diameter * 0.25, size.y * 1.3 / cos(angle), false)
				(head.get_child(head.get_child_count() - 1) as CSGCylinder3D).rotation.x = angle
			var port_radius := (sqrt(Cylinder.runner_area_of(_spec) / PI) * Units.M_TO_SCENE - IntakeModel.OPEN_TUBE_WALL) if intake else ((_spec.header_primary_mm * 0.5 * MM if _spec.header_primary_mm > 0.0 else ExhaustLayout.PRIMARY_R) - Exhaust.WALL)
			var port_length := head_half_depth(bore) - bore * 0.22 + bore * 0.04
			var port_centre := head_half_depth(bore) - port_length * 0.5 + bore * 0.02
			_cut_head_hole(head, "IntakePort" if intake else "ExhaustPort", Vector3(cx, 0, signf(z) * port_centre), port_radius, port_length, true)
	return head


# Thread hole from the chamber roof to the seat, then the well the socket and coil come down.
func _cut_plug_hole(head: CSGCombiner3D, cx: float, height: float, bore: float) -> void:
	var plug := IgnitionHardware.plug_size(_spec, _preset_id)
	var floor_y := -height * 0.5
	var well := IgnitionHardware.well_radius(bore)
	if _oe_parts.get("angled_spark_plug", false):
		var axis := Vector3(sin(IgnitionHardware.SIDE_TILT), cos(IgnitionHardware.SIDE_TILT), 0)
		for part in [[plug.x, 0.0, plug.y], [well, plug.y, 1.2]]:
			_cut_head_hole(head, "SparkPlugBore", Vector3(cx, floor_y, 0) + axis * (part[1] + part[2]) * 0.5, part[0], part[2] - part[1], false)
			(head.get_child(head.get_child_count() - 1) as CSGCylinder3D).rotation.z = -IgnitionHardware.SIDE_TILT
		return
	_cut_head_hole(head, "SparkPlugBore", Vector3(cx, floor_y + plug.y * 0.5, 0), plug.x, plug.y + 0.04, false)
	_cut_head_hole(head, "SparkPlugWell", Vector3(cx, (floor_y + plug.y + height * 0.5) * 0.5, 0), well, height * 0.5 - floor_y - plug.y + 0.02, false)


static func _cut_head_hole(head: CSGCombiner3D, label: String, pos: Vector3, radius: float, length: float, sideways: bool) -> void:
	var hole := CSGCylinder3D.new()
	hole.name = label + str(head.get_child_count())
	hole.operation = CSGShape3D.OPERATION_SUBTRACTION
	hole.radius = radius
	hole.height = length
	hole.sides = 16
	hole.position = pos
	if sideways:
		hole.rotation.x = PI * 0.5
	head.add_child(hole)


# One cylinder: barrel, head with its plug, piston, rod, exhaust port, and the intake runner to a throttle body with its injector.
func _build_cylinder(spec: EngineSpec, x: float, bore: float, s: float, alu: Material, steel: Material, index: int, bank: Node3D, xf: Transform3D, outboard: float, shares_casting: bool) -> void:
	if spec.stroke_type == "two_stroke":
		_build_two_stroke_cylinder(spec, x, bore, s, alu, steel, index, bank, xf)
		return
	var bottom := -(PISTON_SKIRT + 0.03) * bore # barrel bottom, below the skirt at the bottom of the stroke
	# the deck sits where the piston crown reaches at the top, plus the clearance height that gives the compression ratio
	var deck := s + PISTON_CROWN * bore + s / (spec.compression_ratio - 1.0)
	var head_h := _head_height(bore)

	var barrel_pos := Vector3(x, (deck + bottom) * 0.5, 0)
	var head_pos := Vector3(x, deck + head_h * 0.5, 0)
	var exterior := _metal_surface(Color(0.48, 0.5, 0.53), 0.48)
	# Estimated liquid-cooled castings: the bore stays round inside the rectangular outer jackets.
	var jacket_width := bore * (1.105 if spec.block_model == "finned_block" else 1.18)
	var barrel_cover := _make_barrel(bank, Vector3(jacket_width, deck - bottom, jacket_width), barrel_pos, bore, [x], exterior)
	barrel_cover.name = "CylinderCover%d" % index
	var rim := bore * 0.07
	_drill(barrel_cover, Vector3(jacket_width, deck - bottom, jacket_width), x, bore, [x], Vector2(-(deck - bottom) * 0.5 + rim, (deck - bottom) * 0.5 - rim), 1.0)
	_covers.append(barrel_cover)
	if not shares_casting:
		var base_gasket := _make_barrel(bank, Vector3(bore * 1.18, bore * 0.018, bore * 1.18),
			Vector3(x, bottom, 0.0), bore, [x], iron_material())
		base_gasket.name = "CylinderBaseGasket%d" % index
		_drill(base_gasket, Vector3(0, bore * 0.018, 0), x, bore, [x])
		_covers.append(base_gasket)
	if spec.block_model == "finned_block":
		_build_barrel_fins(bank, x, bore, bottom, deck, exterior)
	# shortcut: generic bore surface, replace with sourced liner construction when available.
	var bore_mat := _mat(Color(0.55, 0.58, 0.60), 0.4, 0.16)
	bore_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bore_surface := _add_rod_eye(bank, bore * 0.505, bore * 0.5, deck - bottom, bore_mat)
	bore_surface.name = "BoreSurface%d" % index
	bore_surface.position = barrel_pos
	_inspection_shells.append(bore_surface)
	if _oe_parts.get("casting_detail") == "inline_twin_ribbed" and spec.layout == "inline" and spec.cylinders == 2:
		# shortcut: schematic coolant jacket, replace with measured jacket geometry.
		var coolant_mat := _mat(Color(0.12, 0.48, 0.78), 0.3, 0.15)
		coolant_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var jacket := _add_rod_eye(bank, bore * 0.57, bore * 0.53, deck - bottom, coolant_mat, PI, PI)
		jacket.name = "CoolingSchematicJacket%d" % index
		jacket.position = barrel_pos
		_inspection_shells.append(jacket)
	var head_cover := _make_head(bank, Vector3(bore * 1.24, head_h, bore * 1.24), head_pos, bore, [x], outboard)
	head_cover.name = "HeadCover%d" % index
	_drill(head_cover, Vector3(0, head_h, 0), x, bore, [x], _head_jacket(bore, head_h), -1.0)
	_covers.append(head_cover)
	var gasket := _make_barrel(bank, Vector3(bore * 1.25, bore * 0.035, bore * 1.25), Vector3(x, deck, 0.0), bore, [x], iron_material())
	gasket.name = "HeadGasket%d" % index
	_drill(gasket, Vector3(0, bore * 0.035, 0), x, bore, [x], Vector2(-0.001, 0.001))
	_covers.append(gasket)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var bolt := _add_cyl(head_cover, bore * 0.08, bore * 0.04, Vector3(sx * bore * 0.47, head_h * 0.5, sz * bore * 0.47), steel)
			bolt.name = "HeadBolt%d_%d" % [int(sx), int(sz)]
	_build_valves(x, bore, deck, head_h, bore * spec.cylinder_pitch_factor, index, steel, bank, outboard)
	# Estimated rocker cover bridges the two camshafts on this cylinder.
	var rocker := _make_cam_cover(bank, x, bore * spec.cylinder_pitch_factor, bore, deck, head_h, [x])
	rocker.name = "RockerCover%d" % index
	_covers.append(rocker)
	var ignition_top := IgnitionHardware.plug(self, bank, xf, index, x, bore, deck, head_h)
	_high_points.append(xf * Vector3(x, ignition_top, 0.0))
	# exhaust port on the outside of the head: the front on an upright cylinder, the outboard face of a V bank
	_ports.append(xf * (HeadR1M.exhaust_port(x, deck) if HeadR1M.fits(self) else Vector3(x, deck + head_h * 0.5, outboard * head_half_depth(bore))))
	_port_directions.append(xf.basis * (HeadR1M.exhaust_direction() if HeadR1M.fits(self) else Vector3(0, 0, outboard)))

	IntakeModel.build_runner(self, bank, x, bore, deck, head_h, index, xf, alu, steel, -outboard)

	_build_piston_rod(bank, bore, steel, index)
	_add_combustion(bank, x, bore, deck)


# Every nozzle, in world space: the fuel rail and the injector pulses use these.
func injector_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p in _injector_points:
		out.append(transform * p)
	return out


func fuel_feed_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if _spec.induction == "carburettor" and not _carb_feed_points.is_empty():
		for point in _carb_feed_points:
			out.append(transform * point)
		return out
	if _rail_feed.is_finite():
		out.append(transform * _rail_feed)
		return out
	var rail_offset := Vector3(0, 0.12, 0) if _spec.induction == "injection" and _injector_points.size() > 1 else Vector3.ZERO
	for point in _injector_points:
		out.append(transform * (point + rail_offset))
	return out


# The assemblies are built around their real pin centers and move as rigid bodies.
func _build_piston_rod(bank: Node3D, bore: float, steel: Material, index: int) -> void:
	_pistons.append(ReciprocatingParts.piston(bank, _spec, PISTON_CROWN * bore, PISTON_SKIRT * bore, steel))
	var rod := Node3D.new()
	rod.name = "ConnectingRod"
	bank.add_child(rod)
	_rods.append(rod)
	var pin_width := EngineSpec.CRANK_PIN_WIDTH * Units.M_TO_SCENE
	var big_width := pin_width * 0.87
	var boxer := _spec.layout == "boxer"
	var mate := index ^ 1
	if boxer:
		mate = [3, 4, 5, 0, 1, 2][index] if index < 6 else (index ^ 1)
		big_width = pin_width
	elif _spec.layout == "V" and _spec.shared_v_crankpins and mate < _pin_x.size():
		var separation := absf(_pin_x[index] - _pin_x[mate])
		big_width = maxf(pin_width * 0.03, minf(separation, pin_width * 0.93 - separation) - 0.002)
	var parts := ReciprocatingParts.rod(rod, _spec, _rod_len, big_width, steel)
	_rod_smalls.append(parts[0])
	_rod_bigs.append(parts[1])


static func _add_rod_eye(parent: Node3D, outer: float, inner: float, width: float, material: Material, start_angle := 0.0, sweep := TAU) -> MeshInstance3D:
	var eye := MeshInstance3D.new()
	eye.mesh = Revolved.ring(outer, inner, width, start_angle, sweep)
	eye.material_override = material
	parent.add_child(eye)
	return eye


func _build_barrel_fins(bank: Node3D, x: float, bore: float, bottom: float, deck: float, material: Material) -> void:
	var tall := deck - bottom
	var count := clampi(roundi(tall / 0.065), 4, 12)
	# The bore stays open. Width fits between neighbouring cylinders, while
	# the fin grows farther fore/aft to expose more surface to airflow.
	var wide := bore * (0.77 if _spec.cylinders == 1 else _spec.cylinder_pitch_factor * 0.49)
	var thickness := minf(0.022, tall / count * 0.36)
	var fin_material := material.duplicate() as StandardMaterial3D
	fin_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in count:
		var fraction := float(i + 1) / float(count + 1)
		var fin := _add_rod_eye(bank, wide, bore * 0.51, thickness, fin_material)
		fin.name = "CoolingFin%d" % i
		fin.position = Vector3(x, lerpf(bottom, deck, fraction), 0.0)
		fin.scale.z = 1.16
		_covers.append(fin)


# Two-stroke cylinder: barrel, head with its plug, transfer windows, exhaust port, reed block, piston and rod. No valves,
# cams or intake runner. The expansion chamber is drawn with the exhaust pipes (ExpansionChamber), from the same layout the solver uses.
func _build_two_stroke_cylinder(spec: EngineSpec, x: float, bore: float, s: float, _alu: Material, steel: Material, index: int, bank: Node3D, xf: Transform3D) -> void:
	var barrel_mat := _mat(Color(0.6, 0.6, 0.63), 0.35, 0.35)
	var black := _mat(Color(0.05, 0.05, 0.05), 0.6)
	var bottom := -(PISTON_SKIRT + 0.03) * bore
	var deck := s + PISTON_CROWN * bore + s / (spec.compression_ratio - 1.0)
	var head_h := HEAD_HEIGHT * bore
	var cylinder := TwoStrokeCylinder.new()
	cylinder.setup(spec)
	# shortcut: solver uses a different rod ratio, reconcile after its idle regression is fixed.
	cylinder.rod_ratio = spec.rod_over_crank_radius()
	var exhaust_roof := s + PISTON_CROWN * bore - (cylinder.volume(spec.exhaust_port_open_deg) - cylinder.clearance) / cylinder.piston_area * Units.M_TO_SCENE
	var transfer_roof := s + PISTON_CROWN * bore - (cylinder.volume(spec.transfer_port_open_deg) - cylinder.clearance) / cylinder.piston_area * Units.M_TO_SCENE
	var port_floor := PISTON_CROWN * bore
	var barrel := _make_two_stroke_barrel(bank, x, bore, bottom, deck, port_floor, exhaust_roof, transfer_roof, spec, barrel_mat)
	barrel.name = "TwoStrokeBarrel%d" % index
	_two_stroke_exterior.append(barrel)
	_two_stroke_exterior.append(_add_cyl(bank, bore * HEAD_RADIUS, head_h, Vector3(x, deck + head_h * 0.5, 0), barrel_mat))
	_high_points.append(xf * Vector3(x, IgnitionHardware.plug(self, bank, xf, index, x, bore, deck, head_h), 0.0))
	# The expansion chamber starts at the barrel's exhaust window when its dimensions are supplied.
	var exhaust_y := (exhaust_roof + port_floor) * 0.5 if spec.exhaust_port_area_mm2 > 0.0 and exhaust_roof > port_floor else deck + head_h * 0.5
	var exhaust := Vector3(x, exhaust_y, bore * 0.5 + BARREL_WALL)
	_ports.append(xf * exhaust)
	_port_directions.append(xf.basis * Vector3.FORWARD * -1.0)
	# reed block on the back of the crankcase, where the intake charge comes in
	var inlet := bottom + spec.reed_rise_mm * Units.MM_TO_SCENE
	IntakeModel.build_reed_block(self, bank, x, bore, inlet)
	if spec.induction == "carburettor":
		IntakeModel.build_carburettor(self, bank, x, bore, inlet, xf, index)
	_build_piston_rod(bank, bore, steel, index)
	_add_combustion(bank, x, bore, deck)


func _make_two_stroke_barrel(bank: Node3D, x: float, bore: float, bottom: float, deck: float, floor_y: float, exhaust_roof: float, transfer_roof: float, spec: EngineSpec, material: Material) -> CSGCombiner3D:
	var barrel := CSGCombiner3D.new()
	barrel.position = Vector3(x, (deck + bottom) * 0.5, 0)
	barrel.set_meta("barrel_envelope", true)
	bank.add_child(barrel)
	var casting := CSGCylinder3D.new()
	casting.name = "Casting"
	casting.radius = bore * 0.5 + BARREL_WALL
	casting.height = deck - bottom
	casting.sides = 32
	casting.material = material
	barrel.add_child(casting)
	var hole := CSGCylinder3D.new()
	hole.name = "CylinderBore"
	hole.operation = CSGShape3D.OPERATION_SUBTRACTION
	hole.sides = 32
	hole.radius = bore * 0.5 / cos(PI / float(hole.sides))
	hole.height = casting.height + 0.04
	barrel.add_child(hole)
	# shortcut: rectangular symmetric ports, sized from total area and opening timing; actual port contours are not known.
	for port in [["ExhaustPortCut", exhaust_roof, spec.exhaust_port_area_mm2, 0], ["TransferPortLeft", transfer_roof, spec.transfer_port_area_mm2 * 0.5, -1], ["TransferPortRight", transfer_roof, spec.transfer_port_area_mm2 * 0.5, 1]]:
		var height: float = float(port[1]) - floor_y
		if height <= 0.0 or float(port[2]) <= 0.0:
			continue
		var width := minf(float(port[2]) * MM * MM / height, bore)
		var cut := CSGBox3D.new()
		cut.name = port[0]
		cut.operation = CSGShape3D.OPERATION_SUBTRACTION
		var side: int = port[3]
		cut.size = Vector3(width, height, casting.radius + 0.04) if side == 0 else Vector3(casting.radius + 0.04, height, width)
		cut.position = Vector3(0.0 if side == 0 else side * casting.radius * 0.5, (float(port[1]) + floor_y) * 0.5 - barrel.position.y, casting.radius * 0.5 if side == 0 else 0.0)
		barrel.add_child(cut)
	return barrel


# Valves per cylinder come from EngineSpec.valves_per_cylinder (ceil half intake toward the valley,
# floor half exhaust outboard, spaced 1.2 heads apart along the shaft). The lobe is always the convex
# envelope of the lift program; the drawing rides that envelope, so every follower - bucket or finger -
# stays tangent to the lobe all cycle: no float-off, no interference. Followers are sized from the
# measured contact footprint, and every valve is drawn as a complete seated set: face, seat ring,
# tulip, stem, guide, collet, retainer, spring, spring seat. Camshafts turn once per two crank turns.
# A bank's camshaft is one piece: where its cylinders stand further apart than a segment is long (V and W banks), fill the
# run between them, so the drive at the bank's end turns every lobe.
func _join_camshafts(alpha: Array, pitch: float) -> void:
	if _side_pushrods() or _ohv():
		return
	var runs := {}
	for c in _cams:
		if not (_sohc() and not c.intake):
			var key := [alpha[c.cyl], c.intake]
			runs[key] = runs.get(key, []) + [c.node]
	for run: Array in runs.values():
		run.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.position.x < b.position.x)
		for i in run.size() - 1:
			var a: Node3D = run[i]
			var gap: float = run[i + 1].position.x - a.position.x - pitch
			if gap > 0.001:
				var link := _add_cyl(a, 0.06, gap, Vector3((pitch + gap) * 0.5, 0.0, 0.0), (a.get_child(0) as MeshInstance3D).material_override)
				link.rotation.z = PI * 0.5
				link.name = "CamshaftLink"


func _build_valves(x: float, bore: float, deck: float, head_h: float, pitch: float, index: int, mat: Material, bank: Node3D, outboard := 1.0) -> void:
	var vpc := _drawn_valves()
	var n_in := int(ceilf(vpc * 0.5))
	if _sohc():
		# the cam sits on the bank centreline: the cam-to-pivot length is the valve's own offset plus the pivot-to-valve length
		_sohc_hw = {"archetype": "finger", "pivot_valve": SOHC_PIVOT_VALVE, "pivot_cam": SOHC_PIVOT_VALVE + bore * 0.22 * absf(outboard)}
	var hw: Dictionary = _hw()
	var base := _cam_base()
	var lobe_w := _lobe_width()
	for intake in [true, false]:
		var d := minf(_valve_head(intake), bore * 0.44)
		var z := (-1.0 if intake else 1.0) * bore * 0.22 * outboard # intake inboard, exhaust outboard
		var seat_offsets: Array = hw.get("intake_seat", [0.0, 0.0])
		var seat := Vector2(seat_offsets[0], seat_offsets[1]) if intake else Vector2.ZERO # across and behind the bore axis
		if seat != Vector2.ZERO:
			z = -seat.y * outboard
		var inclination := _valve_inclination(z, head_h, intake)
		var axis := Basis(Vector3.RIGHT, inclination) * Vector3.UP
		var seat_y := deck + d * 0.5 * absf(sin(inclination))
		var stem_r := clampf(d * 0.09, 0.02, 0.03) # spec-derived stem, brief 2.2/4.2: 4.0-5.0 mm class
		var guide_r := stem_r * 1.45
		var finger_side := signf(z) if _finger_followers() else 0.0
		if intake and hw.get("intake_pivot_inboard", false):
			finger_side = -finger_side
		var cam := Node3D.new() # the camshaft's turn for this cylinder, axis along x above the valve stems
		cam.position = Vector3(x, seat_y, z) + axis * (head_h * 1.1 + base)
		if finger_side != 0.0 and _lever_finger():
			# the sourced two-lever law stands the cam axis (b - a) off the valve axis,
			# between the valve tip and the rocker shaft: [centreline | valve | cam | pivot]
			cam.position += Basis(Vector3.RIGHT, inclination) * Vector3(0.0, 0.0, finger_side * _cam_lateral())
		var cam_dir := _rotation_direction
		if _side_pushrods():
			var slot := _ohv_cam_slot(bank, z)
			cam.position = bank.transform.affine_inverse() * slot.position
			cam_dir = slot.direction
		elif _ohv():
			# the cam is low in the block, beside the barrel on its valve group's side; the valve hardware stays in the head
			cam.position = Vector3(x, deck * OHV_CAM_DROP, signf(z) * (bore * 0.5 + OHV_CAM_SIDE))
		if _sohc():
			cam.position.z = 0.0 # one shaft on the bank centreline serves both valve groups
			if not intake:
				cam.position.y = (_cams[_cams.size() - 1].node as Node3D).position.y # level with the intake lobes
		bank.add_child(cam)
		cam.name = "Camshaft%d%s" % [index, "Intake" if intake else "Exhaust"]
		# SOHC: the intake cam node draws the one shared shaft, bearing and support; the exhaust cam node only carries its lobes
		if not (_sohc() and not intake):
			var shaft := _add_cyl(cam, OHV_SHAFT_R if _side_pushrods() else float(hw.get("shaft_r", 0.06)), 0.20 if _side_pushrods() else pitch, Vector3.ZERO, mat)
			shaft.rotation.z = PI / 2.0
			if _sohc():
				shaft.name = "SharedCamshaft%d" % index
			elif _ohv():
				shaft.name = "BlockCamshaft%d%s" % [index, "Intake" if intake else "Exhaust"]
			var journal := "%d%s" % [index, "Intake" if intake else "Exhaust"]
			if _side_pushrods():
				_add_cam_journal(bank, journal, cam.position + Vector3.RIGHT * 0.075, OHV_SHAFT_R, INF, mat)
			elif HeadR1M.fits(self): # on the cylinder's centreline, in the head's own cap
				_add_cam_journal(bank, journal, cam.position, float(hw.shaft_r), INF, mat)
			else: # a block cam sits in the crankcase, there is no post up to the head
				_add_cam_journal(bank, journal, Vector3(x + pitch * 0.45, cam.position.y, cam.position.z), float(hw.get("shaft_r", 0.06)), INF if _ohv() else deck + head_h * 0.70, mat)
		_cams.append({"node": cam, "intake": intake, "cyl": index, "dir": cam_dir})
		# The envelope and its ride come first: the follower sizes below follow the measured footprint.
		var profile_key := Vector2(int(intake), 2.0 * cam_dir if _side_pushrods() else finger_side)
		if not _cam_profiles.has(profile_key):
			var profile: Dictionary
			if _ohv():
				profile = _ohv_profile(intake, base, cam_dir) # a flat lifter in the block: lift is the valve lift over the rocker ratio
			elif finger_side != 0.0 and _lever_finger():
				# the opt-in sourced two-lever law (cam_profile.gd owns the kinematics)
				profile = CamProfile.from_spec(_spec, intake, base, _rotation_direction, finger_side, float(hw.pivot_cam), float(hw.pivot_valve))
				profile["pivot_cam"] = float(hw.pivot_cam)
				profile["pivot_valve"] = float(hw.pivot_valve)
			else:
				profile = CamProfile.from_spec(_spec, intake, base, _rotation_direction, finger_side)
			# Spec-driven validity: the convex envelope reconstructs within tolerance, the
			# pressure angle is bounded, and contact lies inside the DERIVED follower face
			# (face_min/max from measured travel). Undercut is a reported spec diagnostic,
			# not a construction failure -- a flat face cannot deliver non-convex lift.
			var contact_min: float = profile.face_min
			var contact_max: float = profile.face_max
			profile["dir"] = cam_dir
			profile["valid"] = profile.gap <= CamProfile.CONTACT_TOL and profile.pressure_angle_deg <= CamProfile.PA_LIMIT and profile.min_contact >= contact_min and profile.max_contact <= contact_max
			if not profile.valid:
				push_warning("%s %s cam remains schematic: envelope gap %.3f mm; contact [%.2f, %.2f] mm, face [%.2f, %.2f] mm" % [_preset_id, "intake" if intake else "exhaust", profile.gap / MM, profile.min_contact / MM, profile.max_contact / MM, contact_min / MM, contact_max / MM])
			_cam_profiles[profile_key] = profile
		var cam_profile: Dictionary = _cam_profiles[profile_key]
		var offsets: Array = _valve_offsets(n_in if intake else vpc - n_in, d) if seat == Vector2.ZERO else [-seat.x, seat.x]
		var lift := (_spec.intake_lift_mm if intake else _spec.exhaust_lift_mm) * MM
		# MC51-family lifter crown: Ø ~20 mm absolute (brief 5), not bore-relative.
		var nominal_radius := float(hw.bucket_radius) if hw.has("bucket_radius") else d * 0.40
		var bucket_radius := maxf(nominal_radius, (float(cam_profile.bucket_lat) if cam_profile.has("bucket_lat") else 0.0) + 0.02)
		var retainer_height := minf(head_h * 0.10, 0.025)
		# The stem's top stands under the bucket's crown, under the finger's pad, or meets the rocker.
		var contact_y := head_h * 1.1 - (CamProfile.PAD_THICKNESS if _finger_followers() else 0.0)
		var stem_length := contact_y - (BUCKET_CROWN if not _finger_followers() and not _ohv() else 0.0)
		# A lever presses the bare tip, so the tip stands proud of the collets. The desmo keeps its cap flush with the tip.
		var retainer_touch := stem_length - (STEM_PROUD if (_finger_followers() and not _desmodromic()) or _ohv() else 0.0)
		var retainer_offset := retainer_touch - retainer_height
		var spring_seat_h: float = head_h * float(hw.get("spring_seat", SPRING_SEAT))
		# The guide runs from the port roof up inside the spring and stops short of the retainer at full lift.
		var guide_bottom := head_h * 0.30
		var guide_top := minf(spring_seat_h + 0.09, retainer_offset - RETAINER_BOSS - lift - 0.03)
		for j in offsets.size():
			var offs: float = offsets[j]
			var valve := Node3D.new()
			valve.name = "Valve%d%s%d" % [index, "Intake" if intake else "Exhaust", j]
			valve.position = Vector3(x + offs, seat_y, z)
			valve.rotation.x = inclination
			bank.add_child(valve)
			_add_part(valve, ValvetrainParts.valve(d, stem_r, stem_length), _valve_steel(), "Poppet") # its face is seated at the deck when closed
			var follower: Dictionary = {}
			if _finger_followers():
				follower = _build_follower(bank, valve.position, axis, head_h * 1.1, inclination, finger_side, mat, cam_profile, cam.position, d, "%d%s%d" % [index, "Intake" if intake else "Exhaust", j])
			elif not _ohv(): # an OHV valve stem is pressed by a rocker, not a bucket
				var bucket := _add_cyl(valve, bucket_radius, BUCKET_CROWN, Vector3(0.0, contact_y - BUCKET_CROWN * 0.5, 0.0), mat)
				bucket.name = "ValveTappet"
			var retainer_r := maxf(d * 0.34, guide_r * 1.3)
			var retainer := _add_cyl(valve, retainer_r, retainer_height, Vector3(0.0, retainer_touch - retainer_height * 0.5, 0.0), mat)
			retainer.name = "ValveSpringRetainer"
			if _desmodromic():
				_add_cyl(valve, stem_r * 1.9, 0.006, Vector3(0.0, retainer_offset - 0.003, 0.0), mat).name = "ValveCollet"
			else:
				var boss := _add_cyl(valve, d * 0.15, RETAINER_BOSS, Vector3(0.0, retainer_offset - RETAINER_BOSS * 0.5, 0.0), mat)
				(boss.mesh as CylinderMesh).bottom_radius = stem_r * 1.5
				boss.name = "RetainerBoss"
				var proud := maxf(stem_length - retainer_touch, 0.0)
				_add_cyl(valve, stem_r * 1.5, 0.008, Vector3(0.0, retainer_touch + minf(proud, 0.004) - 0.004, 0.0), _dark_steel()).name = "ValveCollet"
			var tag := "%d%s%d" % [index, "Intake" if intake else "Exhaust", j]
			var guide := _add_cyl(bank, guide_r, guide_top - guide_bottom, valve.position + axis * ((guide_top + guide_bottom) * 0.5), _guide_bronze())
			guide.rotation.x = inclination
			guide.name = "ValveGuide" + tag
			var seal := _add_cyl(bank, guide_r + 0.007, 0.022, valve.position + axis * (guide_top - 0.008), _dark_steel())
			seal.rotation.x = inclination
			seal.name = "ValveStemSeal" + tag
			var ring := _add_part(bank, ValvetrainParts.seat_insert(d), _guide_bronze(), "ValveSeatRing" + tag) # pressed into the head around the port
			ring.position = valve.position
			ring.rotation.x = inclination
			var spring: MeshInstance3D = null
			var springs: Array = []
			var spring_base := seat_y + spring_seat_h
			var spring_top := seat_y + retainer_offset
			if _desmodromic():
				pass # a desmo valve has no coil closing spring [13][14]; the hairpin assist lives on its closing lever
			else:
				var spring_seat := _add_cyl(bank, d * 0.37, 0.012, valve.position + axis * (spring_seat_h - 0.006), mat)
				spring_seat.name = "ValveSpringSeat"
				spring_seat.rotation.x = inclination
				# the cup round the lower spring stops under the retainer at full lift; its holes are not drawn
				var cup_h: float = retainer_offset - lift - 0.006 - spring_seat_h
				if hw.get("spring_cup", false) and cup_h > 0.02:
					var cup := _add_rod_eye(bank, d * 0.335 + 0.016, d * 0.335 + 0.004, cup_h, _dark_steel())
					cup.name = "ValveSpringCup" + tag
					cup.position = valve.position + axis * (spring_seat_h + cup_h * 0.5)
					cup.rotation.x = inclination
					_add_cyl(valve, stem_r * 1.7, 0.003, Vector3(0.0, stem_length - 0.0015, 0.0), mat).name = "TappetPad"
				spring = _add_valve_spring(valve, axis, inclination, seat_y, spring_base, spring_top, Vector2(d * 0.30, d * 0.035), lift, "ValveSpring" + tag)
				springs.append({"node": spring, "base": spring_base, "top_bias": 0.0})
				if hw.get("dual_springs", false):
					# RR-R runs an inner spring beside every outer one (OEM 14752/14762-MKR-D11)
					var inner_base := spring_base + 0.012
					var inner := _add_valve_spring(valve, axis, inclination, seat_y, inner_base, spring_top - 0.004, Vector2(d * 0.205, d * 0.025), lift, "ValveSpringInner" + tag)
					springs.append({"node": inner, "base": inner_base, "top_bias": -0.004})
			_valves.append({"node": valve, "seat": seat_y, "intake": intake, "cyl": index, "spring": spring, "springs": springs, "spring_base": spring_base, "retainer_offset": retainer_offset, "retainer_r": retainer_r, "axis": axis, "rest": valve.position, "follower": follower, "closer": {}, "stem_length": contact_y, "profile": profile_key, "pitch": offsets[1] - offsets[0] if offsets.size() > 1 else INF})
			if _ohv():
				_build_ohv_hardware(bank, _valves[_valves.size() - 1], cam, base, head_h, mat, tag, x - bore * 0.5 - 0.2)
			var lobe := CSGPolygon3D.new()
			lobe.set_meta("contact_validated", cam_profile.valid)
			lobe.polygon = cam_profile.polygon # always the true convex envelope; no schematic fallback
			lobe.mode = CSGPolygon3D.MODE_DEPTH
			lobe.depth = lobe_w
			lobe.material = mat
			lobe.basis = Basis(Vector3.RIGHT, inclination) * Basis(Vector3.UP, PI / 2.0) # extrude along x
			if _ohv():
				lobe.basis = Basis(Vector3.UP, PI / 2.0) # the lifter stands upright above the block cam, not along the inclined valve
			# CSG extrusion runs toward negative X, so offset its plane to center it over the valve.
			lobe.position = Vector3(offs + lobe_w * 0.5, 0.0, 0.0)
			if _sohc():
				# intake and exhaust lobes share one shaft, so they sit side by side along it instead of on top of each other
				lobe.position.x += (-1.0 if intake else 1.0) * lobe_w * 0.65
			cam.add_child(lobe)


# coil: mean radius and wire radius
func _add_valve_spring(valve: Node3D, axis: Vector3, inclination: float, seat_y: float, base: float, top: float, coil: Vector2, lift: float, spring_name: String) -> MeshInstance3D:
	var key := Vector4(coil.x, coil.y, top - base, lift)
	if not _valve_spring_meshes.has(key):
		# an inner spring is wound the other way, so the two coils cannot lock into each other
		_valve_spring_meshes[key] = ValvetrainParts.coil(coil.x, coil.y, ValvetrainParts.coil_turns(top - base, lift, coil.y), top - base, -1.0 if spring_name.contains("Inner") else 1.0)
	var spring := _add_part(valve.get_parent(), _valve_spring_meshes[key], _spring_steel(), spring_name)
	spring.basis = Basis(Vector3.RIGHT, inclination) * Basis(Vector3.BACK, PI * 0.5)
	spring.position = valve.position + axis * ((base + top) * 0.5 - seat_y)
	spring.scale = Vector3((top - base) / 0.1, 1.0, 1.0)
	return spring


static func _add_part(parent: Node3D, mesh: Mesh, mat: Material, part_name: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = mat
	parent.add_child(part)
	part.name = part_name
	return part


func _valve_steel() -> Material: return _metal_surface(Color(0.66, 0.65, 0.63), 0.28)
func _spring_steel() -> Material: return _metal_surface(Color(0.36, 0.42, 0.52), 0.32)
func _dark_steel() -> Material: return _metal_surface(Color(0.17, 0.18, 0.2), 0.35)
func _guide_bronze() -> Material: return _metal_surface(Color(0.64, 0.47, 0.27), 0.4)


# One plain bearing: a ring round the shaft, a cap with two bolts, and a pedestal down to the head (none when foot is INF).
func _add_cam_journal(bank: Node3D, tag: String, at: Vector3, shaft_r: float, foot: float, mat: Material) -> void:
	var bearing := _add_part(bank, Revolved.ring(shaft_r + 0.034, shaft_r + 0.001, 0.07), mat, "CamBearing" + tag)
	bearing.rotation.z = PI * 0.5
	bearing.position = at
	if is_inf(foot):
		return
	var alloy := _metal_surface(Color(0.5, 0.52, 0.55), 0.45)
	for side in [-1.0, 1.0]:
		# the bearing's own axis is local Y, so model up is local X
		var ear := _add_box(bearing, Vector3(0.06, 0.066, 0.055), Vector3(0.0, 0.0, side * (shaft_r + 0.05)), alloy)
		ear.name = "JournalEar"
		var bolt := _add_cyl(bearing, 0.017, 0.022, Vector3(0.041, 0.0, side * (shaft_r + 0.05)), _dark_steel())
		bolt.name = "JournalBolt"
		(bolt.mesh as CylinderMesh).radial_segments = 6
		bolt.rotation.z = PI * 0.5
	var height := at.y - shaft_r - 0.02 - foot
	_add_box(bank, Vector3(0.066, height, 0.13), Vector3(at.x, foot + height * 0.5, at.z), alloy).name = "CamBearingSupport" + tag


static func _valve_offsets(count: int, d: float) -> Array:
	return ValvetrainHardware.valve_offsets(count, d)


func _bake_valvetrain_ride() -> void:
	# After the build: sample the drawn lobe at every crank degree and store, per profile, where the
	# follower ACTUALLY sits (its tangent-plane ride), plus the contact footprint that sizes the face.
	if _valves.is_empty() or _cam_profiles.is_empty():
		return
	var n := CamProfile.SAMPLES
	var reps := {}
	for v in _valves:
		if not reps.has(v.profile):
			reps[v.profile] = v
	for k in reps:
		var v = reps[k]
		var cam: Node3D = _cams[int(v.cyl) * 2 + int(not v.intake)].node
		var lobe: CSGPolygon3D = null
		for c in cam.get_children():
			if c is CSGPolygon3D and not c.get_meta("desmo_closing", false):
				lobe = c
		var prof: Dictionary = _cam_profiles[k]
		var base: float = prof.base_radius
		var side := 0.0 if v.follower.is_empty() else float(v.follower.side)
		var inc: float = v.follower.inclination if not v.follower.is_empty() else float(_valve_inclination(Vector3(0, 0, 1).dot(v.axis), 1.0)) # not used for bucket frames
		# plane coords = the bank's (Y,Z): the lobe basis keeps every point's X at 0.
		var plane_pts := PackedVector2Array()
		for p in lobe.polygon:
			var q: Vector3 = lobe.basis * Vector3(p.x, p.y, 0.0)
			plane_pts.append(Vector2(q.y, q.z))
		var ride_lift := PackedFloat64Array()
		var ride_turn := PackedFloat64Array()
		ride_lift.resize(n + 1)
		ride_turn.resize(n + 1)
		var m0: Vector2
		var p0: Vector2
		if side != 0.0:
			inc = v.follower.inclination
			var pivot3: Vector3 = v.follower.node.position - cam.position # bank frame; both are bank children
			p0 = Vector2(pivot3.y, pivot3.z)
		else:
			var axisv: Vector3 = v.axis
			if _ohv():
				axisv = Vector3.UP # the lifter is upright above the block cam, whatever the valve inclination is
			m0 = Vector2(-axisv.y, -axisv.z).normalized() # from cam axis toward the crown
		var bucket_lat := 0.0
		var pad_lo := INF
		var pad_hi := -INF
		for i in n:
			var phi := 720.0 * float(i) / float(n)
			var cam_rot := deg_to_rad(float(prof.dir) * phi * 0.5)
			var w := PackedVector2Array()
			for p in plane_pts:
				w.append(p.rotated(cam_rot))
			var theta := 0.0
			if side != 0.0:
				var f := func(follower_angle: float) -> float:
					var normal := -Vector2(1.0, 0.0).rotated(inc + follower_angle)
					var reach := -INF
					for q in w:
						reach = maxf(reach, normal.dot(q))
					return reach - normal.dot(p0)
				var req: float = Cylinder.valve_lift(_spec, bool(int(k.x)), phi) * Units.M_TO_SCENE
				var a := CamProfile.finger_turn(req, side) - 0.5
				var b := CamProfile.finger_turn(req, side) + 0.5
				var fa: float = f.call(a)
				var fb: float = f.call(b)
				if fa * fb > 0.0:
					theta = a if absf(fa) < absf(fb) else b
				else:
					for step in 24:
						var mid := (a + b) * 0.5
						if f.call(mid) * fa <= 0.0:
							b = mid
						else:
							a = mid
					theta = (a + b) * 0.5
				# contact point, then the pad-frame footprint
				var m2 := -Vector2(1.0, 0.0).rotated(inc + theta)
				var best := -INF
				var hit2 := Vector2.ZERO
				for q in w:
					var d := m2.dot(q)
					if d > best:
						best = d
						hit2 = q
				var local := (hit2 - p0).rotated(-(inc + theta))
				pad_lo = minf(pad_lo, local.y)
				pad_hi = maxf(pad_hi, local.y)
				var t := CamProfile.PAD_THICKNESS
				var lever_b: float = float(prof.get("pivot_valve", 0.0))
				if lever_b > 0.0:
					# inverse of CamProfile.finger_turn_lever, exact at theta = 0
					ride_lift[i] = maxf((t - side * lever_b * sin(theta)) / cos(theta) - t, 0.0)
				else:
					ride_lift[i] = maxf(t * (1.0 - cos(theta)) / cos(theta) - side * CamProfile.FINGER_LENGTH * tan(theta), 0.0)
			else:
				var reach := -INF
				var hit := Vector2.ZERO
				for q in w:
					var d2 := m0.dot(q)
					if d2 > reach:
						reach = d2
						hit = q
				ride_lift[i] = maxf(reach - base, 0.0)
				var av := Vector2(-m0.y, m0.x) # the axis line in plane coords
				bucket_lat = maxf(bucket_lat, absf(av.dot(hit)))
			ride_turn[i] = theta
		ride_lift[n] = ride_lift[0]
		ride_turn[n] = ride_turn[0]
		prof["ride_lift"] = ride_lift
		prof["ride_turn"] = ride_turn
		if side == 0.0:
			prof["bucket_lat"] = bucket_lat
			# widen every bucket crown so the measured contact stays on the face all cycle
			for vv in _valves:
				if vv.profile != k or not vv.follower.is_empty():
					continue
				# 2 mm of margin past the contact, or as much as the next follower leaves
				var want := maxf(bucket_lat, minf(bucket_lat + 0.02, float(vv.pitch) * 0.5 - 0.002))
				if _ohv():
					# no bucket on an OHV valve: the lifter's foot is what has to cover the measured contact
					var lifter_mesh := (vv.ohv.lifter as MeshInstance3D).mesh as CylinderMesh
					if want > lifter_mesh.top_radius:
						lifter_mesh.top_radius = want
						lifter_mesh.bottom_radius = want
					continue
				var bnode := vv.node.get_node("ValveTappet") as MeshInstance3D
				var bm := bnode.mesh as CylinderMesh
				if want > bm.top_radius:
					bm.top_radius = want
					bm.bottom_radius = want
				var skirt := _add_part(bnode, ValvetrainParts.bucket_skirt(bm.top_radius, 0.009, BUCKET_SKIRT), bnode.material_override, "BucketSkirt")
				skirt.position.y = -(BUCKET_CROWN + BUCKET_SKIRT) * 0.5
		else:
			prof["pad_lo"] = pad_lo
			prof["pad_hi"] = pad_hi
			var half := maxf((pad_hi - pad_lo) * 0.5 + 0.02, 0.06)
			var centre := (pad_lo + pad_hi) * 0.5
			for vv in _valves:
				if vv.profile != k or vv.follower.is_empty():
					continue
				var pad = vv.follower.node.find_child("TipPad", true, false) as MeshInstance3D
				(pad.mesh as BoxMesh).size.z = 2.0 * half
				pad.position.z = centre
				var arm = vv.follower.node.find_child("Arm", true, false) as MeshInstance3D
				var reach := maxf(-side * (centre - half), -side * (centre + half))
				arm.mesh = ValvetrainParts.finger(vv.follower.length, side, maxf(reach, vv.follower.length + 0.03), vv.follower.eye_r, vv.retainer_r, CamProfile.PAD_THICKNESS, FINGER_WIDTH, 0.0 if _desmodromic() else 0.018)
	_build_desmo_closers()
	# the first pose must come from the baked ride, not the program
	update_crank(_timing_last_angle)


static func _support(pts: PackedVector2Array, n: Vector2, hint: Array) -> Array:
	return ValvetrainHardware.support(pts, n, hint)


static func _ride_at(arr: PackedFloat64Array, phi: float) -> float:
	return ValvetrainHardware.ride_at(arr, phi)


func _build_desmo_closers() -> void:
	# Desmodromic closing hardware, sourced architecture (v4_desmo_rrr_geometry_note.md
	# 1.1 A2/A4/A5/A6, [14][C1][C2]): on the SAME camshaft as its opening lobe sits a
	# complementary closing lobe, bearing on the pad of an L-shaped closing lever whose
	# FORKED end carries a hardened bearing pin that bears against the UNDERSIDE of a
	# collar fitted to the valve stem [C1][C2] - so when the closing cam pulls the pad
	# down the flank, the fork rises and pulls the valve shut (positive closure).
	# A hairpin torsion spring assists the fork. Every dimension here is ESTIMATE:
	# lever/pin/span sizes are CONFIRMED UNOBTAINABLE from free sources (note 1.3).
	# The lever angle is solved so the pin CENTRE holds its distance to the collar
	# underside plane measured along the valve axis (the plane normal) at every crank
	# angle - a round pin against a flat shoulder is then tangent by construction,
	# zero gap and zero penetration across the sweep; the closing lobe is drawn as the
	# pad-contact locus of that same law, and the thinned section [14] arises during
	# the opening phase automatically.
	if not _desmodromic():
		return
	var hw: Dictionary = _hw()
	var base_c := float(hw.closer_base)
	var pad_lat := float(hw.closer_pad_lat)
	var hook := float(hw.closer_hook)
	var piv_lat := float(hw.closer_pivot)
	var roller_r := float(hw.closer_roller)
	var collar_ratio := float(hw.closer_collar_ratio)
	var collar_h := float(hw.closer_collar_h)
	var arm_drop := float(hw.closer_arm_drop)
	var lobe_w := _lobe_width()
	for v in _valves:
		if v.follower.is_empty():
			continue
		var bank: Node3D = v.node.get_parent()
		var cam: Node3D = _cams[int(v.cyl) * 2 + int(not v.intake)].node
		var incl := float(v.follower.inclination)
		var side := float(v.follower.side)
		var opener_lobe: CSGPolygon3D = null
		for c in cam.get_children():
			if c is CSGPolygon3D and not c.get_meta("desmo_closing", false):
				opener_lobe = c
		var frame := Basis(Vector3.RIGHT, incl)
		# the collar: a distinct fitting on the stem, under the collet, NOT the spring
		# retainer (the retainer stays up top, seated on the stem as before).
		# ESTIMATE size (R4, t_77ec4bec): sized just under THIS PORT'S retainer disc, because the
		# bearing pin's lateral swing at the sourced lift is a kinematic floor and the two port rows
		# have different retainers (Ø23 mm intake / Ø18.7 mm exhaust here). One absolute collar
		# cannot clear the intake swing and stay under the exhaust retainer at the same time.
		var collar_r: float = collar_ratio * float(v.retainer_r)
		var under_y: float = float(v.retainer_offset) - 0.008 - collar_h # valve-local axis height of the bearing shoulder
		var collar := _add_cyl(v.node, collar_r, collar_h, Vector3(0.0, under_y + collar_h * 0.5, 0.0), _metal_surface(Color(0.6, 0.6, 0.64), 0.4))
		collar.name = "DesmoCloserCollar"
		var pad_h: float = -sqrt(maxf(base_c * base_c - pad_lat * pad_lat, 0.0))
		var pad_rest: Vector3 = cam.position + frame * Vector3(0.0, pad_h, side * pad_lat) # on the lobe's down-outboard flank
		var anchor: Vector3 = v.rest + v.axis * under_y # a point IN the collar underside plane, on the stem axis
		var pivot: Vector3 = anchor + frame * Vector3(0.0, 0.0, side * piv_lat) # pin between the fork line and the pad line
		var roller_rest: Vector3 = anchor + frame * Vector3(0.0, -roller_r, side * hook) # pin centre: roller_r under the shoulder
		var offs: float = v.rest.x - cam.position.x
		var closer_local_x: float = offs + (1.0 if offs >= 0.0 else -1.0) * (lobe_w + 0.02) # its own plane beside the opening lobe
		pivot.x = cam.position.x + closer_local_x
		var closer := Node3D.new()
		closer.name = "ClosingLever%s" % v.node.name
		closer.position = pivot
		bank.add_child(closer)
		var clip: Vector3 = roller_rest - pivot
		# the axis-normal tracking constants: (R(t)clip).n = clip.n - lift, n = valve axis.
		# expanding R_x(t) against n = (cos i, sin i): v.n = P cos t + Q sin t with
		# P = clip.n and Q = clip.y*n.z - clip.z*n.y.
		var p_n: float = clip.y * v.axis.y + clip.z * v.axis.z
		var p_q: float = clip.y * v.axis.z - clip.z * v.axis.y
		var arm: float = Vector2(clip.y, clip.z).length()
		var psi: float = atan2(p_q, p_n)
		var pad_dy: float = pad_rest.y - pivot.y
		var pad_dz: float = pad_rest.z - pivot.z
		var lever_mat := _metal_surface(Color(0.52, 0.54, 0.58), 0.45)
		# ESTIMATE layout (closer_arm_drop): the ARM BODY stops short of the bearing pin, at
		# clip + (0, -closer_arm_drop, 0). The pin stays exactly on the tracking law (roller at
		# clip, its top tangent to the collar underside); only the arm cylinder is re-terminated,
		# so its 1.1 mm radius no longer sweeps through the collar rim band. At the R4 drop
		# (3.2 mm) the arm passes the clevis box (which spans 1.2-2.0 mm below the pin) and ends
		# ~1.2 mm under it - a short nose, deliberate: the tines and clevis that carry the pin
		# are unchanged, and so is the pin's tracking law.
		var arm_end: Vector3 = clip + Vector3(0.0, -arm_drop, 0.0)
		_add_arm(closer, Vector3.ZERO, arm_end, 0.011, lever_mat).name = "CloserForkArm"
		_add_box(closer, Vector3(0.075, 0.008, 0.026), clip + Vector3(0.0, -0.016, 0.0), lever_mat).name = "CloserClevis"
		# the forged body round the rods: a hub on the pin, a web to the pad and a beam to the fork, below the collar's rim
		_add_part(closer, Revolved.ring(0.034, 0.018, 0.06), lever_mat, "CloserHub").rotation.z = PI * 0.5
		_add_part(closer, ValvetrainParts.beam(Vector3.ZERO, Vector3(0.0, pad_dy, pad_dz), Vector2(0.05, 0.06), Vector2(0.07, 0.026)), lever_mat, "CloserPadBody")
		var sink := Vector3(0.0, -0.012, 0.0)
		_add_part(closer, ValvetrainParts.beam(sink, arm_end + sink, Vector2(0.05, 0.04), Vector2(0.07, 0.018)), lever_mat, "CloserForkBody")
		for tine_x in [-0.033, 0.033]:
			_add_arm(closer, Vector3(tine_x, -0.016, 0.0), Vector3(tine_x, -0.006, 0.0), 0.004, lever_mat).name = "CloserTine"
		var roller := _add_cyl(closer, roller_r, 0.05, clip, _metal_surface(Color(0.72, 0.72, 0.76), 0.3))
		roller.rotation.z = PI * 0.5 # the bearing pin, axis along x, top face tangent to the collar underside
		roller.name = "CloserBearingRoller"
		_add_arm(closer, Vector3.ZERO, Vector3(0.0, pad_dy, pad_dz), 0.012, lever_mat).name = "CloserPadArm"
		var pad := _add_box(closer, Vector3(lobe_w + 0.02, 0.014, 0.03), Vector3(0.0, pad_dy, pad_dz), lever_mat)
		pad.rotation.x = incl - side * atan2(pad_lat, -pad_h) # pad face square to the lobe flank it rides
		pad.name = "CloserPad"
		var hairpin := Node3D.new()
		hairpin.name = "DesmoAssistSpring"
		closer.add_child(hairpin)
		var coil := _add_cyl(hairpin, 0.02, 0.05, Vector3.ZERO, lever_mat) # wound on the pivot pin, axis along x
		coil.rotation.z = PI * 0.5
		_add_arm(hairpin, Vector3(0.0, 0.0, -0.02), Vector3(0.0, pad_dy, pad_dz) * 0.6, 0.004, lever_mat)
		_add_arm(hairpin, Vector3(0.0, 0.0, 0.02), clip * 0.45, 0.004, lever_mat)
		var pivot_pin := _add_cyl(bank, 0.018, lobe_w + 0.12, pivot, lever_mat) # the cambox pin the closing lever rocks on [A9]
		pivot_pin.rotation.z = PI * 0.5
		pivot_pin.name = "RockerPivotPinCloser"
		var prof: Dictionary = _cam_profiles[v.profile]
		var n := CamProfile.SAMPLES
		var poly := PackedVector2Array()
		var ci := cos(incl)
		var si := sin(incl)
		for i in n:
			var phi_deg := 720.0 * float(i) / float(n)
			var lift := _ride_at(prof.ride_lift, phi_deg)
			# the same closed-form law the crank update uses: pin distance to the shoulder stays roller_r
			var turn: float = psi - signf(psi) * acos(clampf((p_n - lift) / arm, -1.0, 1.0))
			var py: float = pad_dy * cos(turn) - pad_dz * sin(turn)
			var pz: float = pad_dy * sin(turn) + pad_dz * cos(turn)
			var qy: float = pivot.y + py - cam.position.y
			var qz: float = pivot.z + pz - cam.position.z
			var ang := deg_to_rad(_rotation_direction * phi_deg * 0.5)
			var ly: float = qy * cos(ang) + qz * sin(ang)
			var lz: float = -qy * sin(ang) + qz * cos(ang)
			poly.append(Vector2(si * ly - ci * lz, ci * ly + si * lz))
		var lobe := CSGPolygon3D.new()
		lobe.polygon = poly
		lobe.mode = CSGPolygon3D.MODE_DEPTH
		lobe.depth = lobe_w
		lobe.material = opener_lobe.material
		lobe.basis = opener_lobe.basis
		# CSG extrusion runs toward negative X, so offset its plane to centre it in its own slot.
		lobe.position = Vector3(closer_local_x + lobe_w * 0.5, 0.0, 0.0)
		lobe.set_meta("desmo_closing", true)
		lobe.set_meta("contact_validated", false)
		cam.add_child(lobe)
		v.closer = {"node": closer, "cam": cam, "roller_local": Vector3(0.0, pad_dy, pad_dz), "clip_local": clip, "roller_base": _radial(pad_rest, cam).length(), "p_n": p_n, "p_q": p_q, "arm": arm, "psi": psi, "under_y": under_y, "pin_r": roller_r, "collar_r": collar_r}


static func _radial(p: Vector3, cam: Node3D) -> Vector3:
	return ValvetrainHardware.radial(p, cam)


static func _add_arm(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var m := _add_cyl(parent, maxf(radius, 0.001), a.distance_to(b), (a + b) * 0.5, mat)
	if b != a:
		m.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	return m


# The architecture gate: sourced per preset (VALVETRAIN_HARDWARE). RR-R and the V4's
# opener are finger followers; the V4 additionally gets its closing levers in the bake.
func _finger_followers() -> bool:
	return ValvetrainHardware.finger_followers(self)


func _desmodromic() -> bool:
	return ValvetrainHardware.desmodromic(self)


func _sohc() -> bool:
	return ValvetrainHardware.sohc(self)


func _ohv() -> bool:
	return ValvetrainHardware.ohv(self)


func _side_pushrods() -> bool:
	return ValvetrainHardware.side_pushrods(self)


func _drawn_valves() -> int:
	return ValvetrainHardware.drawn_valves(self)


func _valve_head(intake: bool) -> float:
	return ValvetrainHardware.valve_head(self, intake)


func _ohv_profile(intake: bool, base: float, direction: float) -> Dictionary:
	return ValvetrainHardware.ohv_profile(self, intake, base, direction)


func _hw() -> Dictionary:
	return ValvetrainHardware.hw(self)


func _archetype() -> String:
	return ValvetrainHardware.archetype(self)


func _cam_base() -> float:
	return ValvetrainHardware.cam_base(self)


func _lobe_width() -> float:
	return ValvetrainHardware.lobe_width(self)


func _lever_finger() -> bool:
	return ValvetrainHardware.lever_finger(self)


func _cam_lateral() -> float:
	return ValvetrainHardware.cam_lateral(self)


# OHV valve gear for one valve: a lifter on the lobe, a pushrod up the side of the barrel, and a rocker pivoting between the
# pushrod end and the valve tip. The valve arm is OHV_RATIO times the pushrod arm, so the valve moves OHV_RATIO times as far
# as the lifter. Stored on the valve's record (`ohv`, `ratio`) so update_crank poses it from the same baked lift table.
func _build_ohv_hardware(bank: Node3D, v: Dictionary, cam: Node3D, base: float, head_h: float, mat: Material, tag: String, pushrod_x: float) -> void:
	if _side_pushrods():
		_build_side_rocker(bank, v, cam, base, head_h, mat, tag, pushrod_x)
		return
	var tip: Vector3 = v.rest + v.axis * (head_h * 1.1) # the stem top, where the rocker presses
	var s := signf(cam.position.z - tip.z) # which way the pushrod line lies from the valve
	var span := absf(cam.position.z - tip.z)
	var a := span / (1.0 + OHV_RATIO) # pivot to pushrod end, the short arm
	var b := a * OHV_RATIO # pivot to valve tip
	var pivot := Vector3(tip.x, tip.y + 0.05, tip.z + s * b)
	var rocker := Node3D.new()
	rocker.name = "OhvRocker" + tag
	rocker.position = pivot
	bank.add_child(rocker)
	_add_box(rocker, Vector3(0.07, 0.05, a + b), Vector3(0.0, 0.0, s * (a - b) * 0.5), mat).name = "Arm"
	var pin := _add_cyl(bank, 0.03, 0.12, pivot, mat)
	pin.name = "OhvPivotPin" + tag
	pin.rotation.z = PI * 0.5
	var lifter_h := 0.14
	var lifter_y := cam.position.y + base + lifter_h * 0.5 # the lifter's foot rests on the base circle
	var lifter := _add_cyl(bank, 0.07, lifter_h, Vector3(tip.x, lifter_y, cam.position.z), mat)
	lifter.name = "OhvLifter" + tag
	var rod_bottom := lifter_y + lifter_h * 0.5
	var rod_len := maxf((pivot.y - 0.025) - rod_bottom, 0.05)
	var rod_y := rod_bottom + rod_len * 0.5
	var pushrod := _add_cyl(bank, 0.02, rod_len, Vector3(tip.x, rod_y, cam.position.z), mat)
	pushrod.name = "OhvPushrod" + tag
	v["ohv"] = {"rocker": rocker, "lifter": lifter, "pushrod": pushrod, "lifter_y": lifter_y, "rod_y": rod_y, "a": a, "side": s}
	v["ratio"] = OHV_RATIO


# Where one valve group's cam sits in the case, model space, and which way it turns. The cams stand in a row above the crank on
# the rider's right, in valve order from rear to front. Neighbours mesh, so they turn opposite ways.
func _ohv_cam_slot(bank: Node3D, z: float) -> Dictionary:
	var lean := bank.transform.basis.y.z
	var row := (signf(lean) if absf(lean) > 0.05 else 0.0) * OHV_CAM_SPACING + signf(z) * OHV_CAM_SPACING * 0.5
	var step := roundi(row / OHV_CAM_SPACING + 0.5) # 0 is the driven cam, just behind the crank
	return {"position": Vector3(primary_gear_x() + 0.145, _crank_y + OHV_CAM_RISE, row), "direction": -_rotation_direction if step % 2 == 0 else _rotation_direction, "step": step}


# Rocker across the head: pushrod at the rider's right, valve in the middle, pivoting on a fore-and-aft shaft square to the stem.
func _build_side_rocker(bank: Node3D, v: Dictionary, cam: Node3D, base: float, head_h: float, mat: Material, tag: String, pushrod_x: float) -> void:
	var tip: Vector3 = v.rest + v.axis * (head_h * 1.1)
	var span := tip.x - pushrod_x
	var a := span / (1.0 + OHV_RATIO)
	var b := a * OHV_RATIO
	var frame := Basis(v.axis.cross(Vector3.LEFT), v.axis, Vector3.LEFT) # local z runs to the pushrod, x along the shaft
	var pivot := tip + frame * Vector3(0.0, ROCKER_DROP, b)
	var rocker := Node3D.new()
	rocker.name = "OhvRocker" + tag
	rocker.transform = Transform3D(frame, pivot)
	bank.add_child(rocker)
	_add_part(rocker, ValvetrainParts.rocker(a, b, ROCKER_DROP, ROCKER_DROP, 0.058, 0.075), mat, "Arm")
	var shaft := _add_cyl(bank, 0.036, 0.21, pivot, _valve_steel())
	shaft.name = "OhvPivotPin" + tag
	shaft.basis = frame * Basis(Vector3.BACK, PI * 0.5)
	for side in [-1.0, 1.0]:
		var post := _add_box(rocker.get_parent(), Vector3(0.035, 0.19, 0.09), pivot + frame * Vector3(side * 0.075, -0.055, 0.0), _mat(Color(0.5, 0.52, 0.55), 0.45))
		post.name = "OhvShaftPost%s%s" % [tag, "A" if side < 0.0 else "B"]
		post.basis = frame
	var lifter_h := 0.15
	var lifter_y := cam.position.y + base + lifter_h * 0.5
	var lifter := _add_cyl(bank, 0.07, lifter_h, Vector3(cam.position.x, lifter_y, cam.position.z), mat)
	lifter.name = "OhvLifter" + tag
	var pushrod := _add_cyl(bank, 0.02, 1.0, Vector3.ZERO, _valve_steel()) # unit length: the pose stretches it between its two ends
	pushrod.name = "OhvPushrod" + tag
	var ends := {"foot": Vector3(cam.position.x, lifter_y + lifter_h * 0.5, cam.position.z), "cup": Vector3(0.0, -ROCKER_DROP, a)}
	var top: Vector3 = rocker.transform * ends.cup
	var tube := _add_cyl(bank, 0.045, 1.0, Vector3.ZERO, _mat(Color(0.74, 0.76, 0.78), 0.12))
	tube.name = "PushrodTube" + tag
	_covers.append(tube)
	_stretch(tube, ends.foot, ends.foot.lerp(top, 0.975))
	v["ohv"] = {"rocker": rocker, "lifter": lifter, "pushrod": pushrod, "lifter_y": lifter_y, "a": a, "b": b, "frame": frame, "ends": ends}
	v["ratio"] = OHV_RATIO


static func _stretch(rod: Node3D, from: Vector3, to: Vector3) -> void:
	rod.transform = Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())) * Basis.from_scale(Vector3(1.0, from.distance_to(to), 1.0)), (from + to) * 0.5)


# The crank pinion drives one large gear at half speed; equal gears pass that on along the row of cams.
func _build_ohv_gears(mat: Material) -> void:
	var row: Array[Dictionary] = []
	for c in _cams:
		var bank: Node3D = c.node.get_parent()
		var at: Vector3 = bank.transform * c.node.position
		row.append({"cam": c.node, "at": Vector2(at.y, at.z), "lean": bank.rotation.x + c.node.rotation.x, "step": roundi(at.z / OHV_CAM_SPACING + 0.5)})
	row.sort_custom(func(p, q): return p.step < q.step)
	var centre := Vector2(_crank_y, 0.0)
	var driven: Dictionary = row.filter(func(r): return r.step == 0)[0]
	var x := primary_gear_x() + 0.145
	var gear_module := centre.distance_to(driven.at) / (1.5 * OHV_GEAR_TEETH)
	var pinion := _spur(_crank_node, OHV_GEAR_TEETH, gear_module, Vector3(x - 0.09, 0.0, 0.0), 0.0, mat)
	pinion.name = "TimingCrankPulley0"
	var big_turn := _mesh_turn(centre, _crank_node.rotation.x, OHV_GEAR_TEETH, driven.at, OHV_GEAR_TEETH * 2)
	_spur(driven.cam, OHV_GEAR_TEETH * 2, gear_module, Vector3(-0.09, 0.0, 0.0), big_turn - driven.lean, mat).name = "TimingCamPulley"
	var nose := _add_cyl(driven.cam, OHV_SHAFT_R, 0.03, Vector3(-0.115, 0.0, 0.0), mat)
	nose.name = "TimingCamExtension"
	nose.rotation.z = PI * 0.5
	driven["turn"] = driven.lean
	for direction in [-1, 1]:
		var from := driven
		for r in row if direction > 0 else row.slice(0).filter(func(q): return q.step < 0):
			if direction > 0 and r.step <= 0:
				continue
			r["turn"] = _mesh_turn(from.at, from.turn, OHV_GEAR_TEETH, r.at, OHV_GEAR_TEETH)
			from = r
	for r in row:
		_spur(r.cam, OHV_GEAR_TEETH, OHV_CAM_SPACING / OHV_GEAR_TEETH, Vector3(-0.055, 0.0, 0.0), r.turn - r.lean, mat).name = "OhvCamGear"
	# The gearcase that encloses the row, standing on the crankcase between the cam lobes and the primary gear.
	var outline := PackedVector2Array()
	for r in row:
		var radius: float = (gear_module * (OHV_GEAR_TEETH + 1.0) if r.step == 0 else OHV_CAM_SPACING * 0.55) + 0.03
		for i in 32:
			outline.append(Vector2(r.at.y, r.at.x) + Vector2.from_angle(TAU * i / 32.0) * radius)
	var hull := Geometry2D.convex_hull(outline)
	hull.remove_at(hull.size() - 1) # it repeats the first point
	var inner := x + 0.06
	var outer := primary_gear_x() + 0.021 # just proud of the crankcase wall, just inside the primary gear
	var case_cover := _add_part(self, ValvetrainParts.forging(hull, inner - outer), _metal_surface(Color(0.62, 0.64, 0.67), 0.3), "CamGearcase")
	case_cover.position.x = (inner + outer) * 0.5
	_covers.append(case_cover)


# Rotation about x that puts gear b's gaps on gear a's teeth. Centres are (y, z); both gears carry a tooth on +y at zero turn.
static func _mesh_turn(a: Vector2, turn_a: float, teeth_a: int, b: Vector2, teeth_b: int) -> float:
	var line := (b - a).angle()
	var fraction := fposmod((line - turn_a) * teeth_a / TAU, 1.0)
	return line + PI - (0.5 - fraction) * TAU / teeth_b


static func _spur(parent: Node3D, teeth: int, gear_module: float, at: Vector3, turn: float, mat: Material) -> Node3D:
	var gear := CSGPolygon3D.new()
	gear.polygon = GearboxModel.gear_outline(teeth, gear_module)
	gear.depth = 0.026
	gear.material = mat
	gear.basis = Basis(Vector3.RIGHT, turn) * Basis(Vector3.UP, PI * 0.5)
	gear.position = at + Vector3.RIGHT * gear.depth * 0.5
	parent.add_child(gear)
	return gear


func _build_follower(bank: Node3D, rest: Vector3, axis: Vector3, stem: float, inclination: float, side: float, mat: Material, cam_profile: Dictionary, cam_at: Vector3, d: float, tag: String) -> Dictionary:
	# shaft-pivoted finger follower with a sliding tip pad; lever arms from the sourced
	# two-lever law when the profile carries them (RR-R, V4 opener), else the illustrative default
	var length := float(cam_profile.pivot_valve) if float(cam_profile.get("pivot_valve", 0.0)) > 0.0 else CamProfile.FINGER_LENGTH
	var frame := Basis(Vector3.RIGHT, inclination)
	var pivot := rest + axis * stem + frame * Vector3(0, 0, side * length)
	var follower := Node3D.new()
	follower.name = "FingerFollower" + tag
	follower.position = pivot
	follower.rotation.x = inclination
	bank.add_child(follower)
	# The pad face spans the contact footprint the ride measured; the arm reaches from the pivot to it.
	var pad_lo := float(cam_profile.pad_lo) if not cam_profile.is_empty() and cam_profile.has("pad_lo") else -side * length - 0.06
	var pad_hi := float(cam_profile.pad_hi) if not cam_profile.is_empty() and cam_profile.has("pad_hi") else -side * length + 0.06
	var centre := (pad_lo + pad_hi) * 0.5
	var half := maxf((pad_hi - pad_lo) * 0.5 + 0.02, 0.06)
	# The eye sits beside the turning cam, so the nose sets how large it may be.
	var nose := 0.0
	for p: Vector2 in cam_profile.polygon:
		nose = maxf(nose, p.length())
	var eye_r := clampf(minf(d * 0.19, Vector2(pivot.y - cam_at.y, pivot.z - cam_at.z).length() - nose - 0.004), 0.024, 0.06)
	_add_part(follower, null, mat, "Arm") # its mesh is cut once the ride has measured the pad
	_add_box(follower, Vector3(FINGER_WIDTH + 0.006, 0.008, 2.0 * half), Vector3(0, -0.004, centre), _dark_steel()).name = "TipPad"
	# Each finger rocks on a pin between two posts of the cam carrier.
	var reach := FINGER_WIDTH * 0.5 + 0.03
	var pin := _add_cyl(bank, eye_r * 0.62, 2.0 * reach, pivot, _valve_steel())
	pin.name = "RockerPivotPin" + tag
	pin.rotation.z = PI * 0.5
	for side_x in ([] if _hw().get("rocker_shaft", false) else [-1.0, 1.0]): # one shaft through all of them needs no posts
		var post := _add_box(bank, Vector3(0.024, 0.13, 2.0 * eye_r), pivot + Vector3.RIGHT * side_x * (reach - 0.012) - axis * (0.065 - eye_r), _mat(Color(0.5, 0.52, 0.55), 0.45))
		post.name = "RockerPivotSupport%s%s" % [tag, "A" if side_x < 0.0 else "B"]
		post.rotation.x = inclination
	return {"node": follower, "length": length, "side": side, "inclination": inclination, "eye_r": eye_r}


# One hollow shaft per side through every rocker's pivot, located by a bolt at one end.
func _build_rocker_shafts() -> void:
	for side in ["Intake", "Exhaust"]:
		var pins: Array = _banks[0].find_children("RockerPivotPin*%s*" % side, "MeshInstance3D", false, false)
		for bank in _banks.slice(1):
			pins.append_array(bank.find_children("RockerPivotPin*%s*" % side, "MeshInstance3D", false, false))
		if pins.is_empty():
			continue
		var low := INF
		var high := -INF
		for pin: MeshInstance3D in pins:
			low = minf(low, pin.position.x)
			high = maxf(high, pin.position.x)
		var radius: float = (pins[0].mesh as CylinderMesh).top_radius + 0.006
		var at: Vector3 = pins[0].position
		var shaft := _add_rod_eye(_banks[0], radius, radius * 0.5, high - low + 0.14, _valve_steel())
		shaft.name = "RockerShaft" + side
		shaft.position = Vector3((low + high) * 0.5, at.y, at.z)
		shaft.rotation.z = PI * 0.5
		var bolt := _add_cyl(_banks[0], radius * 1.25, 0.02, Vector3(low - 0.08, at.y, at.z), _dark_steel())
		bolt.name = "RockerShaftBolt" + side
		bolt.rotation.z = PI * 0.5


func _build_balance_drive(steel: Material, iron: Material) -> void:
	# Equal gears implement the model's 1:1 counter-rotation. The tooth count
	# is illustrative, with the module derived from the shaft centre distance.
	# Two idlers keep the gears inside the weight envelope while retaining
	# three meshes and equal, opposite terminal speeds.
	var half := _shaft_len * 0.5
	var plane := half + 0.055
	var shaft := _add_cyl(_balancer, 0.08, _shaft_len + 0.08, Vector3(0.04, 0, 0), steel)
	shaft.name = "BalancerJournal"
	shaft.rotation.z = PI * 0.5
	var offset := balance_offset(_spec)
	var line := atan2(offset.y, -offset.z)
	var tooth_module := offset.length() / (BALANCE_TEETH + 2.0 * IDLER_TEETH)
	var outline := GearboxModel.gear_outline(BALANCE_TEETH, tooth_module)
	for driven in [false, true]:
		var gear := CSGPolygon3D.new()
		gear.name = "BalancerDriven" if driven else "BalancerDrive"
		gear.polygon = outline
		gear.depth = 0.04
		gear.position.x = plane + gear.depth * 0.5
		var phase := line + (PI / BALANCE_TEETH if driven else 0.0)
		gear.basis = Basis(Vector3.RIGHT, phase) * Basis(Vector3.UP, PI * 0.5)
		gear.material = steel
		var parent: Node3D = _balancer if driven else _crank_node
		parent.add_child(gear)
	var face := half + _spec.bore_mm * MM * 0.25
	for i in 2:
		var distance := tooth_module * (0.5 * (BALANCE_TEETH + IDLER_TEETH) + i * IDLER_TEETH)
		var at := Vector3(plane, _crank_y, 0) + offset.normalized() * distance
		var pin := _add_cyl(self, 0.034, face - plane + 0.024, at + Vector3.RIGHT * ((face - plane - 0.024) * 0.5), steel)
		pin.name = "IdlerPost%d" % i
		pin.rotation.z = PI * 0.5
		var pivot := Node3D.new()
		pivot.position = at
		pivot.name = "BalanceIdler%d" % i
		add_child(pivot)
		_balance_idlers.append(pivot)
		var gear := CSGPolygon3D.new()
		gear.polygon = GearboxModel.gear_outline(IDLER_TEETH, tooth_module)
		gear.depth = 0.04
		gear.position.x = gear.depth * 0.5
		gear.basis = Basis(Vector3.RIGHT, line + (PI / IDLER_TEETH if i == 0 else 0.0)) * Basis(Vector3.UP, PI * 0.5)
		gear.material = steel
		pivot.add_child(gear)
		var hole := CSGCylinder3D.new()
		hole.operation = CSGShape3D.OPERATION_SUBTRACTION
		hole.radius = 0.035
		hole.height = gear.depth + 0.01
		hole.rotation.x = PI * 0.5
		hole.position.z = -gear.depth * 0.5
		gear.add_child(hole)
	for side in [-1.0, 1.0]:
		var at: Vector3 = _balancer.position + Vector3.RIGHT * (side * (half - 0.045))
		var race := _add_rod_eye(self, 0.126, 0.081, 0.074, iron)
		race.name = "BalancerBearing" + ("L" if side < 0 else "R")
		race.rotation.z = PI * 0.5
		race.position = at
		# Anchor on the rim beyond the rotating pinion, never across its teeth.
		var radial := offset.normalized()
		var foot := at + radial * (BALANCER_WEIGHT_RADIUS + EngineSpec.BALANCER_RADIUS * Units.M_TO_SCENE + 0.033)
		BikeChassis.add_member(self, race.name + "Support", at + radial * 0.105, foot, 0.035, iron, 0.045)


func _build_stator(radius: float, width: float, steel: Material) -> void:
	# Stationary poles fit inside the rotor cup and mount to the cover end wall.
	# Illustrative winding count. Use the same rim and hub limits as Crankshaft.
	var stator := Node3D.new()
	stator.name = "AlternatorStator"
	stator.position = Vector3(_flywheel.position.x, _crank_y, 0)
	add_child(stator)
	var outside := radius * (0.96 - clampf(_spec.flywheel_rim_percent, 5.0, 20.0) / 100.0)
	var inside := radius * 0.34
	var face := width * 0.5 + 0.072
	var core := _add_rod_eye(stator, inside + radius * 0.10, inside, face + width * 0.12, steel)
	core.name = "StatorCore"
	core.rotation.z = PI * 0.5
	core.position.x = (face - width * 0.12) * 0.5
	var copper := _metal_surface(Color(0.84, 0.32, 0.095), 0.32)
	copper.metallic = 0.72
	var root_r := inside + radius * 0.10
	var height := outside - root_r
	var turns := SurfaceTool.new()
	turns.begin(Mesh.PRIMITIVE_TRIANGLES)
	var end_turn := BoxMesh.new()
	end_turn.size = Vector3(width * 0.07, height * 0.13, radius * 0.205)
	var flank := BoxMesh.new()
	flank.size = Vector3(width * 0.42, height * 0.13, radius * 0.0375)
	for i in 12:
		var frame := Basis(Vector3.RIGHT, i * TAU / 12.0)
		var at := Vector3(width * 0.2, 0, 0)
		var pole := _add_box(stator, Vector3(width * 0.42, height, radius * 0.13),
			at + frame.y * (root_r + height * 0.5), steel)
		pole.name = "StatorPole%d" % i
		pole.basis = frame
		for j in 6:
			var centre := at + frame.y * (root_r + height * (0.14 + 0.14 * j))
			for side in [-1.0, 1.0]:
				turns.append_from(end_turn, 0, Transform3D(frame, centre + frame.x * (side * width * 0.245)))
				turns.append_from(flank, 0, Transform3D(frame, centre + frame.z * (side * radius * 0.08375)))
	var coils := MeshInstance3D.new()
	coils.name = "CopperWindings"
	coils.mesh = turns.commit()
	coils.material_override = copper
	stator.add_child(coils)


func _build_timing_drive(bank: Node3D, cylinder_x: float, bore: float, bank_end: float, bank_index: int, material: Material) -> void:
	if _side_pushrods():
		return # driven by gears in the case, built once every cam has its pose
	# Estimated common DOHC drive; dimensions are visual placeholders until a preset supplies measured hardware.
	var side := -1.0 if _chain_on_right() else 1.0
	var x := primary_gear_x() - 0.12 if side < 0.0 else _shaft_len * 0.5 + bore * 0.25 + (bank_index + 0.5) * TIMING_LANE
	var first_cam: Node3D = _cams[_cams.size() - 2].node
	var second_cam: Node3D = _cams[_cams.size() - 1].node
	var cam_y := first_cam.position.y
	var crank_r := _timing_crank_radius(bore)
	var cam_r := crank_r * 2.0
	var centres := [Vector2(_crank_y, 0.0), Vector2(first_cam.position.y, first_cam.position.z), Vector2(second_cam.position.y, second_cam.position.z)]
	var points := PackedVector2Array()
	for i in centres.size():
		var radius := crank_r if i == 0 else cam_r
		for j in 32:
			points.append(centres[i] + Vector2.from_angle(TAU * j / 32.0) * radius)
	var path := Geometry2D.convex_hull(points)
	var crank_pulley: Node3D
	if _spec.cam_drive_style == "belt":
		crank_pulley = _add_cyl(_crank_node, crank_r, 0.10, Vector3(x, 0, 0), material)
		crank_pulley.rotation.z = PI * 0.5
	else:
		crank_pulley = _timing_sprocket(_crank_node, crank_r, 12, Vector3(x, 0, 0), material)
	crank_pulley.name = "TimingCrankPulley%d" % bank_index
	var shaft_radius := EngineSpec.MAIN_JOURNAL_RADIUS * Units.M_TO_SCENE
	if crank_r > shaft_radius:
		# shortcut: illustrative keyed mounting boss, replace with the preset's measured crank-end hardware.
		var hub := _add_cyl(_crank_node, minf(crank_r * 0.86, shaft_radius * 1.06), 0.12, Vector3(x, 0, 0), material)
		hub.name = "TimingCrankHub%d" % bank_index
		hub.rotation.z = PI * 0.5
	for i in (1 if _sohc() else 2): # SOHC: the two cam nodes share one shaft, so one pulley
		var cam: Node3D = _cams[_cams.size() - 2 + i].node
		var shaft_end := bank_end + side * bore * _spec.cylinder_pitch_factor * 0.5
		if side * (x - shaft_end) > 0.0:
			var extension := _add_cyl(cam, float(_hw().get("shaft_r", 0.06)), absf(x - shaft_end) + 0.10, Vector3((shaft_end + x) * 0.5 - cylinder_x, 0.0, 0.0), material)
			extension.name = "TimingCamExtension"
			extension.rotation.z = PI * 0.5
		var pulley: Node3D
		if _spec.cam_drive_style == "belt":
			pulley = _add_cyl(cam, cam_r, 0.10, Vector3(x - cylinder_x, 0, 0), material)
			pulley.rotation.z = PI * 0.5
		else:
			pulley = _timing_sprocket(cam, cam_r, 24, Vector3(x - cylinder_x, 0, 0), material)
		pulley.name = "TimingCamPulley"
		var retainer := _add_cyl(cam, minf(0.074, cam_r * 0.58), 0.024, Vector3(x - cylinder_x + side * 0.052, 0, 0), material)
		retainer.name = "CamRetainer"
		retainer.rotation.z = PI * 0.5
	if _spec.cam_drive_style == "belt":
		var belt := BeltVisual.build(path, 0.10, Materials.tyre())
		belt.name = "TimingBelt"
		belt.position.x = x
		bank.add_child(belt)
	else:
		var length := Drivetrain.path_length(path)
		var count := maxi(2, roundi(length / (2.0 * crank_r * sin(PI / 12.0))))
		var pitch := length / count
		var tensioner_added := false
		var obstacles := []
		var enclosed := _enclosed_timing()
		for i in path.size() - 1:
			var segment := path[i + 1] - path[i]
			if absf(segment.x) < (cam_y - _crank_y) * 0.45:
				continue
			var mid := (path[i] + path[i + 1]) * 0.5
			var normal := segment.normalized().orthogonal()
			if normal.y * mid.y < 0.0:
				normal = -normal
			mid += normal * (pitch * 0.30 + 0.025)
			var shoe := _mat(Color(0.48, 0.32, 0.13), 0.65)
			var guide: MeshInstance3D
			if _hw().get("curved_guides", false):
				guide = _curved_guide(bank, x, mid, segment * 0.42, normal, shoe)
			else:
				guide = _add_box(bank, Vector3(0.12, segment.length() * 0.84, 0.045), Vector3(x, mid.x, mid.y), shoe)
				guide.rotation.x = atan2(segment.y, segment.x)
			guide.name = "TimingChainGuide%d" % i
			obstacles.append(guide)
			var mount_x := bank_end + side * bore * 0.36
			var stud_end := x + side * 0.075
			if enclosed:
				mount_x = x - side * (TIMING_LANE * 0.5 - GearboxModel.CASE_WALL)
				stud_end = x + side * (TIMING_LANE * 0.5 - GearboxModel.CASE_WALL)
			# Keep the upper pin below the flange fasteners on either bank.
			for fraction in [-0.22, 0.22]:
				var at := mid + segment * float(fraction)
				var stud := _add_cyl(bank, 0.020, absf(stud_end - mount_x), Vector3((mount_x + stud_end) * 0.5, at.x, at.y), material)
				stud.name = "GuideStud%d%s" % [i, "A" if fraction < 0 else "B"]
				stud.rotation.z = PI * 0.5
			if not tensioner_added:
				var seat := mid + normal * 0.0825
				var tensioner := _add_cyl(bank, 0.055, 0.12, Vector3(x, seat.x, seat.y), material)
				tensioner.name = "TimingChainTensioner"
				tensioner.rotation.x = atan2(normal.y, normal.x)
				if _hw().get("curved_guides", false):
					# the body's flange and its two bolts
					var flange := _add_box(tensioner, Vector3(0.17, 0.025, 0.11), Vector3(0, 0.0725, 0), material)
					flange.name = "TensionerFlange"
					for end in [-1.0, 1.0]:
						_add_cyl(flange, 0.016, 0.03, Vector3(end * 0.065, 0.025, 0), _dark_steel()).name = "TensionerBolt"
				var anchor := mid + normal * 0.12
				var support := _add_cyl(bank, 0.036, absf(x - mount_x), Vector3((mount_x + x) * 0.5, anchor.x, anchor.y), material)
				support.name = "TensionerMount"
				support.rotation.z = PI * 0.5
				obstacles.append(tensioner)
				obstacles.append(support)
				tensioner_added = true
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = count
		mm.mesh = _timing_chain_link_mesh(pitch)
		var chain := MultiMeshInstance3D.new()
		chain.name = "TimingChain"
		chain.multimesh = mm
		chain.material_override = material
		bank.add_child(chain)
		var cumulative := PackedFloat32Array([0.0])
		for i in range(1, path.size()):
			cumulative.append(cumulative[i - 1] + path[i].distance_to(path[i - 1]))
		var drive := {"mesh": mm, "path": path, "cumulative": cumulative, "length": length, "x": x, "radius": crank_r, "last": NAN}
		_timing_chains.append(drive)
		_update_timing_chain(drive, 0.0)
		if enclosed and HeadR1M.fits(self):
			var outline := EngineR1M.block_end(self)
			for p in path:
				for j in 12:
					outline.append(p + Vector2.from_angle(TAU * j / 12.0) * pitch * 0.31)
			for part: MeshInstance3D in obstacles:
				for point in part.mesh.get_faces():
					var corner := part.transform * point
					outline.append(Vector2(corner.y, corner.z))
			HeadR1M.tunnel(self, bank, outline, _spec.stroke_mm * MM + PISTON_CROWN * bore + _spec.stroke_mm * MM / (_spec.compression_ratio - 1.0), _crank_y + EngineR1M.TUNNEL_FOOT * MM, x)
		elif enclosed:
			var shell := MeshInstance3D.new()
			shell.name = "TimingTunnel"
			var holes := [Vector3(_crank_y, 0, shaft_radius + 0.02)]
			for centre: Vector2 in centres.slice(1):
				holes.append(Vector3(centre.x, centre.y, 0.06 + GearboxModel.CASE_WALL))
			var casting := preload("res://scripts/model/engine/transmission_casting.gd").new()
			# straight walls from the deck up, as wide as the cam cover: the end of the block and head, not a separate case
			var stroke := _spec.stroke_mm * MM
			var deck := stroke + PISTON_CROWN * bore + stroke / (_spec.compression_ratio - 1.0)
			var wide := 0.0
			var top := -INF
			for centre: Vector2 in centres.slice(1):
				wide = maxf(wide, absf(centre.y))
				top = maxf(top, centre.x + cam_r)
			wide += cam_r + 0.08 - GearboxModel.CASE_GAP - GearboxModel.CASE_WALL
			var walls := PackedVector2Array([Vector2(deck, -wide), Vector2(deck, wide), Vector2(top, -wide), Vector2(top, wide)])
			# one casting with the block and head: the walls start at their end face, not out beside the chain
			var face := absf(bank_end) + bore * 0.62 - 0.01
			var outer := absf(x) + TIMING_LANE * 0.5
			var floor_y := -INF
			if side < 0.0: # stands on the primary drive's cover, so the crank does not pass through it
				holes.remove_at(0)
				walls.append_array(EngineR1M.block_end(self))
				floor_y = _crank_y + EngineR1M.TUNNEL_FOOT * MM
				shell.scale.x = -1.0
			shell.mesh = casting.timing_shell(path, obstacles, holes, (face + outer) * 0.5, (outer - face) * 0.5, pitch * 0.30, walls, floor_y)
			shell.material_override = _metal_surface(Color(0.48, 0.5, 0.53), 0.48)
			bank.add_child(shell)
			_covers.append(shell)


# A guide blade: flat where the chain slides on it, bowed at the back, with the boss of its pivot at the crank end.
func _curved_guide(bank: Node3D, x: float, mid: Vector2, half: Vector2, normal: Vector2, mat: Material) -> MeshInstance3D:
	# outline in (z, y) about the blade's middle
	var outline := PackedVector2Array()
	for i in 13:
		var t := i / 6.0 - 1.0
		var back := half * t + normal * (0.025 + 0.055 * (1.0 - t * t))
		outline.append(Vector2(back.y, back.x))
	for end: float in [1.0, -1.0]:
		var edge: Vector2 = half * float(end) - normal * 0.022
		outline.append(Vector2(edge.y, edge.x))
	var blade := _add_part(bank, ValvetrainParts.forging(outline, 0.12), mat, "Blade")
	blade.position = Vector3(x, mid.x, mid.y)
	var low := -half if half.x > 0.0 else half
	var boss := _add_cyl(blade, 0.038, 0.13, Vector3(0, low.x, low.y), mat)
	boss.name = "GuideBoss"
	boss.rotation.z = PI * 0.5
	return blade


static func _timing_sprocket(parent: Node3D, radius: float, teeth: int, at: Vector3, material: Material) -> Node3D:
	# shortcut: timing tooth counts are illustrative until the preset supplies measured values.
	var sprocket := Sprocket.build(teeth, 0.08, material, false)
	# CSG polygon extrusion ends at its origin; centre it on the chain plane.
	var plate := sprocket.get_node("Teeth") as CSGPolygon3D
	plate.position.x = 0.04
	if teeth == 24:
		# Leave a continuous tooth rim and a web between the shaft boss and each window.
		for i in 6:
			var hole := CSGCylinder3D.new()
			hole.name = "WebWindow%d" % i
			hole.operation = CSGShape3D.OPERATION_SUBTRACTION
			hole.radius = Sprocket.pitch_radius(teeth) * 0.15
			hole.height = plate.depth + 0.02
			hole.sides = 12
			hole.rotation.x = PI * 0.5
			var at2 := Vector2.from_angle(i * TAU / 6.0) * Sprocket.pitch_radius(teeth) * 0.63
			hole.position = Vector3(at2.x, at2.y, -plate.depth * 0.5)
			plate.add_child(hole)
	var radial_scale := radius / Sprocket.pitch_radius(teeth)
	sprocket.scale = Vector3(1.0, radial_scale, radial_scale)
	sprocket.position = at
	parent.add_child(sprocket)
	return sprocket


static func _timing_chain_link_mesh(pitch: float) -> ArrayMesh:
	# shortcut: roller-chain proportions are illustrative until timing-chain dimensions are sourced.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plate := ChainLink.plate_mesh(pitch, 0.012, pitch * 0.30)
	for side in [-1.0, 1.0]:
		surface.append_from(plate, 0, Transform3D(Basis.IDENTITY, Vector3(side * 0.048, 0, 0)))
	var roller := CylinderMesh.new()
	roller.top_radius = pitch * 0.22
	roller.bottom_radius = pitch * 0.22
	roller.height = 0.084
	roller.radial_segments = 12
	surface.append_from(roller, 0, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, 0, -pitch * 0.5)))
	roller.top_radius = pitch * 0.125
	roller.bottom_radius = pitch * 0.125
	roller.height = 0.116
	surface.append_from(roller, 0, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, 0, -pitch * 0.5)))
	return surface.commit()


func _update_timing_chain(drive: Dictionary, crank_deg: float, capture: Array = []) -> void:
	if is_equal_approx(drive.last, crank_deg) and capture.is_empty():
		return
	drive.last = crank_deg
	var path: PackedVector2Array = drive.path
	var cumulative: PackedFloat32Array = drive.cumulative
	var mm: MultiMesh = drive.mesh
	var pitch: float = drive.length / mm.instance_count
	var joints := PackedVector2Array()
	joints.resize(mm.instance_count)
	for i in mm.instance_count:
		var distance := fposmod((i - crank_deg / 30.0) * pitch, drive.length)
		var low := 0
		var high := path.size() - 1
		while low + 1 < high:
			var mid := (low + high) >> 1
			if cumulative[mid] <= distance:
				low = mid
			else:
				high = mid
		var segment := path[low + 1] - path[low]
		var length := cumulative[low + 1] - cumulative[low]
		joints[i] = path[low] + segment * ((distance - cumulative[low]) / maxf(length, 0.000001))
	# Adjacent plates share a pin, including the closing link around the crank.
	for i in joints.size():
		var span := joints[(i + 1) % joints.size()] - joints[i]
		var point := joints[i] + span * 0.5
		var link_basis := Basis(Vector3.RIGHT, atan2(-span.x, span.y)).scaled_local(Vector3(1, 1, span.length() / pitch))
		var placement := Transform3D(link_basis, Vector3(drive.x, point.x, point.y))
		mm.set_instance_transform(i, placement)
		if not capture.is_empty():
			capture[i] = placement


# Flat translating follower; callers needing finite-face validation use the cached build result.
static func _lobe_outline(intake: bool, spec: EngineSpec, direction := -1.0) -> PackedVector2Array:
	return ValvetrainHardware.lobe_outline(intake, spec, direction)


# How far valve i (intake pair first, then exhaust pair, cylinder by cylinder) is open, scene units.
func valve_lift(i: int) -> float:
	return (_valves[i].rest - _valves[i].node.position).dot(_valves[i].axis)


# opening 0 = closed (plate lies across the flow), 1 = wide open (plate parallel to it).
func set_throttle(opening: float) -> void:
	for plate in _plates:
		plate.rotation.z = opening * PI / 2.0


# Injector nozzle in world space, so the fuel line can reach it.
func injector_position() -> Vector3:
	return transform * _injector_local


# Centre of the first throttle body in world space.
func throttle_position() -> Vector3:
	return transform * _throttle_local


func throttle_cable_position() -> Vector3:
	return to_global(_throttle_cable_local) if _throttle_cable_local.is_finite() else Vector3.INF


# Height of the highest engine part in world space (a plug or a throttle body), for the tank to sit above.
func highest_y() -> float:
	var top := -INF
	for p in _high_points:
		top = maxf(top, (transform * p).y)
	# The runners can rise well above the throttle bodies, particularly on leaned
	# engines. Include their mouths and a radius allowance when placing the tank.
	var mouth_clearance := maxf(0.25, _spec.throttle_bore_mm * MM * 0.5 * IntakeModel.STACK_FLARE)
	for p in _intake_mouths:
		top = maxf(top, (transform * p).y + mouth_clearance)
	return top


# Bounding box of the engine's fixed exterior in the parent's coordinates. Excludes
# moving internals and intake/exhaust accessories; valid in either inspection view.
# The transmission remains level under a leaned cylinder bank. Transforming
# its local bounding box twice would move the pivot into the rear headers.
static func casting_bounds(mesh: Mesh, xf: Transform3D) -> AABB:
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var result := AABB(xf * vertices[0], Vector3.ZERO)
	for vertex in vertices:
		result = result.expand(xf * vertex)
	return result


# The air cleaner with the ECU on it, in the parent's space; empty when none is drawn.
func intake_envelope() -> AABB:
	return transform * _airbox_bounds if _airbox_bounds.size != Vector3.ZERO else AABB()


func chassis_envelope() -> AABB:
	var parts: Array[Node3D] = []
	parts.append_array(_covers)
	parts.append_array(_two_stroke_exterior)
	var bounds := AABB()
	var first := true
	for part in parts:
		if part.has_meta("traced"): # hangs below or stands beside the crankcase that the chassis is fitted to
			continue
		var box_node: Node3D = part.get_node_or_null("Casting") if part.has_meta("barrel_envelope") else part
		if not (box_node is MeshInstance3D or box_node is CSGBox3D or box_node is CSGCylinder3D):
			continue
		var size: Vector3 = box_node.size if box_node is CSGBox3D else Vector3(box_node.radius * 2.0, box_node.height, box_node.radius * 2.0) if box_node is CSGCylinder3D else Vector3.ZERO
		var local_box: AABB = box_node.get_aabb() if box_node is MeshInstance3D else AABB(-size * 0.5, size)
		var xf := Transform3D.IDENTITY
		var node: Node3D = box_node
		while node != self:
			xf = node.transform * xf
			node = node.get_parent() as Node3D
		var box: AABB = (transform * xf) * local_box
		if part == _covers[0] and part is MeshInstance3D:
			box = casting_bounds(part.mesh, transform * xf)
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds


# Exhaust ports in the parent's space (the engine leans about the crank), one per cylinder.
func exhaust_ports() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p in _ports:
		out.append(transform * p)
	return out


func exhaust_port_directions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for direction in _port_directions:
		out.append((transform.basis * direction).normalized())
	return out


func crank_position() -> Vector3:
	return transform * _crank_node.position if _crank_node != null else Vector3.ZERO


# crank_deg is the 0..720 cycle angle. Each piston follows its own crank pin.
func update_crank(crank_deg: float) -> void:
	if _crank_node == null:
		return
	# engine-sim turns the crank the other way round from the simulation's cycle angle, so the drawing spins that way too
	_crank_node.rotation.x = deg_to_rad(_rotation_direction * crank_deg)
	if boost_model != null and boost_model.has_node("crank_gear"): # a geared blower's whole drive
		BoostHardware.pose_blower(boost_model, deg_to_rad(_rotation_direction * crank_deg))
	if _oil_pump_rotor != null:
		# meshed with the crank's gear, so opposite to the crank; the housing's local y is the model's -x, hence the plus
		_oil_pump_rotor.rotation.y = deg_to_rad(_rotation_direction * crank_deg * 21.0 / 43.0)
	for wheel in _oil_drive: # chained to the mainshaft, which turns against the crank at the primary ratio
		wheel.rotation.x = deg_to_rad(-_rotation_direction * crank_deg / maxf(_spec.primary_ratio, 1.0))
	if _balancer != null:
		_balancer.rotation.x = deg_to_rad(-_rotation_direction * crank_deg)
		for i in _balance_idlers.size():
			_balance_idlers[i].rotation.x = _balancer.rotation.x * (float(BALANCE_TEETH) / IDLER_TEETH) * (1.0 if i == 0 else -1.0)
	for i in _rods.size():
		_update_rod(i, deg_to_rad(_rotation_direction * (crank_deg + _pin_phase[i])))
	for v in _valves:
		# the cycle angle of Cylinder: 0 is firing top dead centre, which is where this cylinder's piston is at the top with its pin phase
		var phi := fposmod(crank_deg + _pin_phase[v.cyl], 720.0)
		# the drawing rides the convex envelope: the follower sits on the lobe's tangent plane, never on air
		var prof: Dictionary = _cam_profiles[v.profile]
		var lift_scene: float = _ride_at(prof.ride_lift, phi)
		var valve_scene: float = lift_scene * float(v.get("ratio", 1.0)) # OHV: the valve moves OHV_RATIO times as far as the lifter
		v.node.position = v.rest - v.axis * valve_scene
		var ohv: Dictionary = v.get("ohv", {})
		if not ohv.is_empty():
			ohv.lifter.position.y = float(ohv.lifter_y) + lift_scene
			if ohv.has("frame"):
				# the tip pad is an arc centred level with the shaft, so its lowest point drops by exactly b sin(turn)
				ohv.rocker.basis = ohv.frame * Basis(Vector3.RIGHT, -asin(clampf(valve_scene / float(ohv.b), 0.0, 1.0)))
				_stretch(ohv.pushrod, ohv.ends.foot + Vector3.UP * lift_scene, ohv.rocker.transform * ohv.ends.cup)
			else:
				ohv.pushrod.position.y = float(ohv.rod_y) + lift_scene
				ohv.rocker.rotation.x = -float(ohv.side) * asin(clampf(lift_scene / float(ohv.a), 0.0, 1.0))
		if not v.follower.is_empty():
			var f: Dictionary = v.follower
			f.node.rotation.x = f.inclination + _ride_at(prof.ride_turn, phi)
		for sp in v.springs:
			var sp_top: float = float(v.seat) - valve_scene + float(v.retainer_offset) + float(sp.top_bias)
			sp.node.position = v.rest + v.axis * ((float(sp.base) + sp_top) * 0.5 - float(v.seat))
			sp.node.scale.x = maxf(sp_top - float(sp.base), 0.001) / 0.1
		if not v.closer.is_empty():
			# the closing lever is pinned to the same authoritative lift the valve rides:
			# the bearing pin keeps its distance to the collar underside plane measured
			# ALONG THE VALVE AXIS (the plane normal): P cos t + Q sin t = P - lift.
			var f_c: Dictionary = v.closer
			var turn_c := float(f_c.psi) - signf(float(f_c.psi)) * acos(clampf((float(f_c.p_n) - valve_scene) / float(f_c.arm), -1.0, 1.0))
			f_c.node.rotation.x = turn_c
	for c in _cams:
		c.node.rotation.x = deg_to_rad(float(c.dir) * fposmod(crank_deg + _pin_phase[c.cyl], 720.0) * 0.5)
	_timing_crank_travel += fposmod(crank_deg - _timing_last_angle + 360.0, 720.0) - 360.0
	_timing_last_angle = crank_deg
	for drive in _timing_chains:
		_update_timing_chain(drive, -_rotation_direction * _timing_crank_travel)


# Real slider-crank geometry: the rod links the piston pin to its crank pin.
func _update_rod(i: int, theta: float) -> void:
	var r := _stroke * 0.5
	var x := _pin_x[i]
	var pin := Vector3(x, _crank_y + r * cos(theta), r * sin(theta))
	var wrist := Vector3(x, pin.y + sqrt(_rod_len * _rod_len - pow(r * sin(theta), 2)), 0)
	_pistons[i].position = wrist
	var d := pin - wrist
	_rods[i].position = (pin + wrist) * 0.5
	_rods[i].basis = Basis(Vector3.RIGHT, atan2(d.z, d.y))


func _add_combustion(bank: Node3D, x: float, bore: float, deck: float) -> void: CombustionVisuals._add_combustion(self, bank, x, bore, deck)
func _add_flame(bank: Node3D, index: int, at: Vector3) -> MeshInstance3D: return CombustionVisuals._add_flame(bank, index, at)
func _add_spark(bank: Node3D, index: int, at: Vector3) -> MeshInstance3D: return CombustionVisuals._add_spark(bank, index, at)
func _add_combustion_light(bank: Node3D, index: int, at: Vector3, bore: float) -> OmniLight3D: return CombustionVisuals._add_combustion_light(bank, index, at, bore)
func _update_shadow_lod() -> void: CombustionVisuals._update_shadow_lod(self)
static func _set_shadow_off(node: Node) -> void: CombustionVisuals._set_shadow_off(node)
func _flame_material() -> ShaderMaterial: return CombustionVisuals._flame_material()
func update_combustion(cyls: Array, delta: float) -> void: CombustionVisuals.update_combustion(self, cyls, delta)
func flame_count() -> int: return CombustionVisuals.flame_count(self)
func flame_visible(i: int) -> bool: return CombustionVisuals.flame_visible(self, i)
func flame_radius(i: int) -> float: return CombustionVisuals.flame_radius(self, i)
func flame_position(i: int) -> Vector3: return CombustionVisuals.flame_position(self, i)
func chamber_local(i: int) -> Dictionary: return CombustionVisuals.chamber_local(self, i)
func flame_local(i: int) -> Dictionary: return CombustionVisuals.flame_local(self, i)
func chamber_plug(i: int) -> Vector3: return CombustionVisuals.chamber_plug(self, i)
func combustion_light_energy(i: int) -> float: return CombustionVisuals.combustion_light_energy(self, i)
func spark_visible(i: int) -> bool: return CombustionVisuals.spark_visible(self, i)


static func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _add_cyl(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 24
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _metal_surface(colour: Color, rough: float) -> StandardMaterial3D:
	var cast_finish := rough >= 0.42
	var m := Materials.custom(colour,rough,0.72 if cast_finish else 0.88)
	preload("res://scripts/model/wear.gd").apply(m, "cast" if cast_finish else "steel")
	return m


static func _mat(c: Color, rough: float, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, alpha)
	m.roughness = rough
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func iron_material() -> StandardMaterial3D:
	return _mat(Color(0.2, 0.21, 0.23), 0.48)
