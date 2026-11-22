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
const PISTON_CROWN := 0.30 # crown height above the piston pin, in bores, estimate
const PISTON_SKIRT := 0.32 # skirt depth below the pin, in bores, estimate
const HEAD_HEIGHT := 0.45 # in bores, estimate
const HEAD_RADIUS := 0.62 # in bores, estimate
const BARREL_WALL := 0.06 # scene units, 6 mm
const STEEL_DENSITY := 7800.0 # kg/m³
const STUB := 0.45 # scene units, crank shaft past the outer cylinder's throw on each side, holds the flywheel and the primary gear
const CAM_BASE := 0.12 # scene units, cam base circle radius, 12 mm, estimate
const LOBE_WIDTH := 0.08 # scene units, estimate
# SOHC (cam_layout "sohc"): one camshaft per bank on the bank centreline, a finger follower per valve pivoting OUTBOARD of the
# valve, so the lever is [pivot | valve | cam]. ESTIMATE: no source gives these dimensions; the pivot-to-valve length reuses the
# illustrative finger length, and the cam-to-pivot length follows from putting the cam on the centreline. Timing and lift are untouched.
const SOHC_PIVOT_VALVE := 0.24 # scene units, pivot to valve tip (CamProfile.FINGER_LENGTH)
# OHV (cam_layout "ohv"): a camshaft per valve group low in the block beside the barrel, a flat lifter on each lobe, a pushrod up the
# side of the barrel and a rocker over each valve. ESTIMATE: no source gives these dimensions or the rocker ratio. The lobe lift is
# the valve lift divided by the rocker ratio; the valve itself still follows the preset's lift, so timing and lift are untouched.
const OHV_RATIO := 1.5 # rocker ratio, valve arm / pushrod arm
const OHV_CAM_DROP := 0.40 # cam axis height as a fraction of the deck height
const OHV_CAM_SIDE := 0.42 # scene units, the lifter and pushrod line stands this far outside the bore wall
const CamProfile = preload("res://scripts/model/engine/cam_profile.gd")
const SideCover = preload("res://scripts/model/engine/side_cover.gd")
var _cam_profiles: Dictionary = {}
const DRY_SUMP_PRESETS := ["bugatti_centodieci"] # no pan under the case: the oil is in a separate tank
const CBR250RR_PRESETS := ["honda_cbr250rr", "honda_cbr250rr_2020", "honda_cbr250rr_sp_qs"]

# Valvetrain accuracy hardware per preset (kanban t_14391e12), from
# research_notes/valvetrain_geometry_brief.md (t_45c3de4e) and
# research_notes/v4_desmo_rrr_geometry_note.md (t_2745327e). Labels are honest:
# the RR-R lever arms and every V4 desmo dimension are CONFIRMED UNOBTAINABLE from
# free sources, so they stay ESTIMATE; only the desmo ARCHITECTURE (finger opener +
# L-lever closer on the SAME camshaft, hairpin assist, no coil spring), the V4
# 12/13.5 deg per-side angles and the RR-R 9 deg intake angle are sourced.
# Preset lift/timing VALUES are unchanged (held for Yves's ruling).
# Engines not listed keep the illustrative class defaults CAM_BASE / LOBE_WIDTH.
const VALVETRAIN_HARDWARE := {
	"honda_cbr1000rrr_sp": {
		"archetype": "finger",
		"cam_base": 0.16, # ESTIMATE, brief 2.2 (15-17 mm mid): CAM_BASE 0.12 rejected
		"lobe_width": 0.12, # ESTIMATE, brief 2.2 (10-14 mm mid)
		"pivot_cam": 0.20, # ESTIMATE a, brief 2.2; t_2745327e could not upgrade it
		"pivot_valve": 0.34, # ESTIMATE b, same status; ratio 1.70 COMPUTED
		"dual_springs": true, # OEM parts catalogue: outer+inner 14751/2 + 14761/2-MKR-D11
		"intake_angle_deg": 9.0, # OEM, per-side from the cylinder axis (brief 2.1)
		"exhaust_angle_deg": 10.5, # ESTIMATE 10-11 (brief 2.2): only IN side announced
	},
	"ducati_panigale_v4": {
		"archetype": "desmo",
		"cam_base": 0.16, # ESTIMATE; opener ratio ~1 (note 1.2) so lobe lift ~ valve lift
		"lobe_width": 0.10, # ESTIMATE narrow: two lobes per valve on one shaft (brief 5)
		"pivot_cam": 0.20, # ESTIMATE: "almost directly above the valve stem" [C1]
		"pivot_valve": 0.22, # b/a = 1.1, upper end of the sourced qualitative range
		"closer_base": 0.26, # ESTIMATE: "large-diameter closing cam lobes" [14]
		"closer_pad_lat": 0.24, # ESTIMATE (R4 re-estimate, t_77ec4bec): pad contact 24 mm outboard of the cam
		# axis on the SAME 0.26 base circle (pad depth 10 mm below the axis instead of 16.6 - further around
		# the lobe's outboard flank, nothing grows: the drawn closing locus keeps its 26 mm max radius).
		# Why it had to move: the closing lever is a class-1 lever, so its pad arm is (pad line - pivot).
		# Buying REACH needs the pivot outboard (see closer_pivot), which eats that arm - and with the arm
		# eaten, the drawn closing lobe stops thinning at full lift, i.e. it fails [14][A5] and the permanent
		# accuracy assertion on it (r4_class1_grid2.gd: every pivot that clears reach >= 13.6 mm leaves the
		# locus range at 3.4-4.3 mm against a 5.246 mm floor). r4_padline_grid.gd prices the pad line back
		# to 24 mm: locus 9.81 mm, reach 14.35 mm, annulus margins +1.23/+0.34 mm, all four loads green.
		"closer_hook": 0.045, # ESTIMATE: bearing point 4.5 mm outboard of the stem axis, under the collar [C1][C2]
		"closer_pivot": 0.200, # ESTIMATE (R4 re-estimate, t_77ec4bec): lever pin between the fork line
		# (4.5) and the pad line (26 = cam-axis offset 2 + closer_pad_lat 24), pad side. The rigid class-1
		# arc can only track lift up to arm - pin_r with arm = sqrt((pivot - hook)^2 + pin_r^2): at 18 mm
		# that law SATURATES at 12.35 mm, short of the sourced 12.4 mm intake peak, and its lateral swing
		# reaches 11.15 mm off the stem axis. 20 mm gives arm 15.546 -> track_max 14.35 mm of lift AND
		# shortens the swing to 9.75 mm IN / 8.54 mm EX - both halves of the same re-estimate.
		"closer_roller": 0.012, # ESTIMATE: hardened pin in the fork, its top tangent to the collar underside
		"closer_collar_ratio": 0.95, # ESTIMATE (R4 re-estimate): the closing collar is sized just under THAT
		# PORT'S retainer disc - Ø ~23 mm intake, Ø ~17.8 mm exhaust on this preset - replacing the flat Ø16
		# estimate, which was fitted when the preset still carried the placeholder 6.0/5.0 mm lift and cannot
		# keep the bearing pin under its rim at the sourced 12.4/10.8 mm. Per-port sizing is not decoration:
		# the exhaust row's retainer is only Ø18.7 mm, so no single absolute collar is both big enough for the
		# 12.4 mm intake swing and still the smaller fitting the accuracy test requires. r4_collar_reestimate_probe.gd.
		"closer_collar_h": 0.020, # ESTIMATE: 2 mm collar - the shoulder the fork pulls under [C1][C2]
		"closer_arm_drop": 0.032, # ESTIMATE layout (R4 re-sweep, t_77ec4bec): the fork ARM is terminated
		# 3.2 mm below the bearing-pin CENTRE, so its 1.1 mm body never reaches the collar rim band.
		# Re-swept because OPTION A widened the collar, and a wider rim band is a wider arm target:
		# r4_collar_reestimate_probe.gd section D, all 16 valves 0-720 deg, exact arm-axis SDF -
		# drop 1.6 mm -0.8844 (the old value now interpenetrates), 2.4 -0.2982, 2.8 -0.0027,
		# 3.2 +0.2929 mm clearance with zero inside samples - the first value with real margin.
		# Pure layout: the pin, its tracking law and therefore the R2 bearing tangency cannot move.
		"intake_angle_deg": 12.0, # MEASURED [14]: 25.5 deg included = 12 + 13.5
		"exhaust_angle_deg": 13.5, # MEASURED [14]
	},
	"honda_cbr250rr": {"bucket_radius": 0.10}, # Ø ~20 mm ESTIMATE (brief 5, MC22 analogy)
	"honda_cbr250rr_2020": {"bucket_radius": 0.10},
	"honda_cbr250rr_sp_qs": {"bucket_radius": 0.10},
}
# Combustion, drawn from the simulation's own burn state: the charge lights at the plug, the flame front fills the
# chamber as burn_energy_left falls, and the colour follows the gas temperature. The flame is a glow, not a combustion
# model - its SIZE is chosen to read on a 5 cm bore, its TIMING and heat are the simulation's. The spark is a flash plus
# a light, so it still shows with the covers on: the covers hide the flame, they cannot hide the light through them.
const FLAME_COOL_K := 1500.0 # K, a rich flame just after the spark: deep orange
const FLAME_HOT_K := 2500.0 # K, a fully burned charge at its peak: yellow-white
const FLAME_MIN_SCALE := 0.18 # bore radii: the kernel at the plug
const FLAME_MAX_SCALE := 0.49 # bore radii: the front reaching the barrel wall, never through it
const FLAME_FADE := 0.05 # s the glow takes to die once the burn is over
const SPARK_FLASH_TIME := 0.06 # s, long enough to read at 60 fps instead of flickering on a frame boundary
const SPARK_LIGHT_ENERGY := 4.0 # the flash's light, bright enough to light the head from inside

var _pistons: Array[Node3D] = []
var _rods: Array[Node3D] = [] # rod groups, one per cylinder
var _rod_shafts: Array[MeshInstance3D] = []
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
var _sohc_hw := {} # the SOHC lever geometry for the cylinder being built; empty for any other layout
var _timing_chains: Array[Dictionary] = []
var _timing_last_angle := 0.0
var _timing_crank_travel := 0.0
var _spec: EngineSpec # the spec the drawing was built from: its cam timing and lift drive the valves
var _valves: Array[Dictionary] = [] # each: node, seat height, intake flag, cylinder index; intake first within a cylinder
var _valve_spring_mesh: ArrayMesh
var _banks: Array[Node3D] = [] # one per cylinder: the bank's own turned frame, so a test can ask which way it faces
var _throttle_bodies: Array[Node3D] = [] # one per cylinder: the drawn throttle body, carrying its length and bore
var _high_points: Array[Vector3] = [] # highest parts (plugs, throttle bodies), model space, so the tank can sit above them
var _injector_local := Vector3.ZERO # nozzle on the first throttle body, model space
var _throttle_local := Vector3.ZERO # centre of the first throttle body, model space
var _intake_mouths: Array[Vector3] = [] # where each cylinder breathes in, model space: a velocity stack or a carburettor mouth
var _airbox_gap := 0.0 # scene units between the mouths and the airbox front wall: the rubber boot on a carburettor
var _airbox_dir := Vector3(0.0, 0.0, -1.0) # the way the airbox lies from its mouths, model space
var _injector_points: Array[Vector3] = [] # every nozzle, model space: one per cylinder with an injector or a carburettor jet
var _carb_feed_points: Array[Vector3] = [] # external fuel inlets on carburettor float bowls
var _stroke := 0.0
var _rod_len := 0.0
var _crank_node: Node3D
var _crank_y := 0.0 # crank centre height, set so the piston pin bottoms out at y = 0
var _balancer: Node3D # counter-balancer shaft, turns opposite the crank
var _oil_pump_rotor: Node3D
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
var _boost: Node3D # drawn turbo or blower, null when the engine has neither


# Height of the crank above the ground: the exhaust runs under the engine at the ground clearance, so the engine sits on it.
static func crank_world_y() -> float:
	return Ground.Y + ExhaustLayout.GROUND_CLEARANCE + ExhaustLayout.CAT_R + ExhaustLayout.COLLECTOR_R + ENGINE_LOW + 0.05


# True during the loading screen's staged start: a frame passes after each cylinder, so a big engine does not hold the screen still. Off, a build is
# one straight run, as it always was (nothing awaits).
var build_yield := false


func build(spec: EngineSpec, preset_id := "") -> void:
	_spec = spec
	_preset_id = preset_id
	_rotation_direction = 1.0 if preset_id in ["kawasaki_zx25r", "kawasaki_zx25r_se"] and spec.layout == "inline" else -1.0
	if build_yield: # an `await` that does not need to wait still costs a frame, so the plain path never executes one
		await _build_engine(spec)
	else:
		_build_engine(spec)
	_bake_valvetrain_ride() # measure the drawn lobes and store the follower ride before the first pose
	_attach_boost_hardware(spec)
	# lean the whole engine about the crankshaft, which sits at its real height above the ground
	var rot := Basis(Vector3.RIGHT, deg_to_rad(spec.slant_deg))
	var c := _crank_node.position if _crank_node != null else Vector3.ZERO
	transform = Transform3D(rot, Vector3(0.0, crank_world_y(), 0.0) - rot * c)


# Forced-induction hardware beside the engine (BoostHardware), drawn only for engines that have a compressor. WHAT IS DRAWN IS A STAND-IN
# for the turbo: only the catalogue Garrett GTX3076R's wheel sizes exist (assets/turbo_parts), so every turbo engine shows that shape,
# marked with the meta "visual_placeholder"; it is not any car's own turbo. A blower is drawn only for the H2R, whose 69 mm impeller is
# sourced; its position, and the turbo's, are visual guesses and the exhaust pipes are not routed through them.
func _attach_boost_hardware(spec: EngineSpec) -> void:
	_boost = null
	if spec.electric_compressor or spec.max_boost_ratio <= 1.0 or _ports.is_empty():
		return
	# group the exhaust ports by the way they face: one group per bank
	var groups: Array[Dictionary] = []
	for i in _ports.size():
		var d := _port_directions[i].normalized()
		var hit := false
		for g in groups:
			if (g.dir as Vector3).dot(d) > 0.99:
				g.centre += _ports[i]
				g.n += 1
				hit = true
				break
		if not hit:
			groups.append({"dir": d, "centre": _ports[i], "n": 1})
	var bore := spec.bore_mm * MM
	if spec.mechanical_blower:
		if _preset_id != "kawasaki_h2r":
			return
		var g0: Dictionary = groups[0]
		_boost = BoostHardware.make_centrifugal_blower(69.0)
		_boost.position = g0.centre / g0.n - g0.dir * (bore * 2.2) + Vector3(0.0, bore * 0.6, 0.0)
		_boost.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		add_child(_boost)
		return
	# a multi-bank engine gets one turbo per bank (a twin-turbo V6, the quad-turbo W16); a single-bank or single-turbo one gets one
	_boost = Node3D.new()
	_boost.name = "TurboSet"
	var count: int = 1 if spec.header == "turbo" else mini(groups.size(), 4)
	for k in count:
		var g: Dictionary = groups[k]
		var t := BoostHardware.make_turbo(BoostHardware.load_part())
		t.set_meta("visual_placeholder", "catalogue GTX3076R shape; not this car's turbo")
		t.position = g.centre / g.n + g.dir * (bore * 1.5 + 0.6)
		t.rotation_degrees = Vector3(0.0, 90.0, 0.0) # shaft across the engine, not along the crank
		_boost.add_child(t)
	add_child(_boost)

# Seats each drawn turbo on the exhaust: its turbine inlet at the start of a secondary (a twin-turbo's bank merge) or of the collector,
# and the gas leaving the turbine along that pipe. The pipes already exist and are not changed: the pipe's first stretch overlaps the
# turbine outlet, and the sim's exhaust model still has no turbine in the path. The compressor side is not connected to any intake pipe.
# layout is an ExhaustLayout in this model's parent space.
func place_boost_on_exhaust(layout: ExhaustLayout) -> void:
	if _boost == null or _boost.name != "TurboSet":
		return
	var starts: Array[ExhaustLayout.Pipe] = []
	for pipe in layout.pipes:
		if pipe.kind == "secondary":
			starts.append(pipe)
	if starts.is_empty():
		for pipe in layout.pipes:
			if pipe.kind == "collector":
				starts.append(pipe)
	if starts.is_empty():
		return
	var inverse := transform.affine_inverse()
	for k in _boost.get_child_count():
		var turbo := _boost.get_child(k) as Node3D
		var pipe: ExhaustLayout.Pipe = starts[mini(k, starts.size() - 1)]
		var flow := (pipe.pts[1] - pipe.pts[0]).normalized()
		var x_axis := -flow # the turbine's exit end is its -X side
		var y_axis := Vector3.UP - x_axis * Vector3.UP.dot(x_axis)
		if y_axis.length() < 0.01:
			y_axis = Vector3(0.0, 0.0, 1.0) - x_axis * x_axis.z
		y_axis = y_axis.normalized()
		var basis := Basis(x_axis, y_axis, x_axis.cross(y_axis))
		var inlet: Vector3 = turbo.get_meta("turbine_inlet")
		var world := Transform3D(basis, pipe.pts[0] - basis * inlet)
		turbo.transform = inverse * world
	_build_charge_loop()


# The compressed-air side: a pipe from each compressor outlet to the intercooler (only when the spec has one), and from there to the throttle
# body; without a cooler the pipe runs straight from the outlet to the throttle. Placement is a guess: the cooler hangs above the engine, in
# front of the throttle. Straight tubes, no bends. The drawn path matches the sim's: compressor -> cooler -> throttle -> manifold.
func _build_charge_loop() -> void:
	var old := get_node_or_null("ChargeLoop")
	if old != null:
		old.free()
	if _boost == null or _boost.name != "TurboSet" or _boost.get_child_count() == 0:
		return
	var loop := Node3D.new()
	loop.name = "ChargeLoop"
	add_child(loop)
	var pipe_mat := BoostHardware._material(Color(0.6, 0.62, 0.66), 0.8, 0.35)
	var throttle := _throttle_local
	var cooler_in := Vector3.ZERO
	var cooler_out := throttle
	if _spec != null and _spec.intercooler_effectiveness > 0.0:
		var cooler := BoostHardware.make_intercooler(3.0, 1.3, 0.6)
		cooler.position = throttle + Vector3(0.0, 1.8, 1.4)
		loop.add_child(cooler)
		cooler_in = cooler.position + (cooler.get_meta("inlet") as Vector3)
		cooler_out = cooler.position + (cooler.get_meta("outlet") as Vector3)
	for k in _boost.get_child_count():
		var turbo := _boost.get_child(k) as Node3D
		var outlet: Vector3 = turbo.transform * (turbo.get_meta("compressor_outlet") as Vector3)
		var target := cooler_in if _spec.intercooler_effectiveness > 0.0 else throttle
		_charge_pipe(loop, "ToCooler%d" % k if _spec.intercooler_effectiveness > 0.0 else "ToThrottle%d" % k, outlet, target, 0.2, pipe_mat)
	if _spec.intercooler_effectiveness > 0.0:
		_charge_pipe(loop, "CoolerToThrottle", cooler_out, throttle, 0.2, pipe_mat)


func _charge_pipe(parent: Node3D, pipe_name: String, a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	var length := a.distance_to(b)
	if length < 0.01:
		return
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = length
	cm.radial_segments = 20
	var mi := MeshInstance3D.new()
	mi.name = pipe_name
	mi.mesh = cm
	mi.material_override = mat
	var y := (b - a).normalized()
	var x := y.cross(Vector3.UP if absf(y.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	parent.add_child(mi)


# Turns the drawn wheels. A turbo follows the sim's shaft speed (zero for engines without a shaft model: their wheels stand still,
# because no spin model exists to show). A blower turns at its sourced 9.2 x crank speed. Cosmetic cap: a wheel at 100,000 rpm
# would only strobe at 60 fps, so the drawn speed is limited to 900 rpm; the rpm is not otherwise changed.
const BLOWER_RATIO := 9.2 # Kawasaki: 1.15 step gear x 8 planetary
const DRAWN_RPM_CAP := 900.0

func update_boost(shaft_rpm: float, crank_rpm: float, dt: float) -> void:
	if _boost == null:
		return
	var blower := _boost.name == "CentrifugalBlower"
	var rpm := minf(crank_rpm * BLOWER_RATIO if blower else shaft_rpm, DRAWN_RPM_CAP)
	if blower:
		BoostHardware.spin(_boost, rpm, dt)
	else:
		for t in _boost.get_children():
			BoostHardware.spin(t, rpm, dt)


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


# Where the primary drive gear sits along the crank, on the left stub (the flywheel is on the right), so the gearbox and clutch can line up.
# The cover's end plate stands bore/4 beyond the shaft's half length, so the gear sits that far out plus 0.03 of clearance.
func primary_gear_x() -> float:
	var bore := _spec.bore_mm * MM if _spec != null else 0.0
	return -(_shaft_len * 0.5 + maxf(0.2, bore * 0.25 + 0.03))


func _build_engine(spec: EngineSpec) -> void:
	for c in get_children():
		c.queue_free()
	_pistons.clear()
	_rods.clear()
	_rod_shafts.clear()
	_rod_smalls.clear()
	_rod_bigs.clear()
	_pin_x.clear()
	_pin_phase.clear()
	_plates.clear()
	_ports.clear()
	_port_directions.clear()
	_valves.clear()
	_valve_spring_mesh = null
	_cams.clear()
	_cam_profiles.clear()
	_timing_chains.clear()
	_timing_last_angle = 0.0
	_timing_crank_travel = 0.0
	_high_points.clear()
	_injector_points.clear()
	_carb_feed_points.clear()
	_intake_mouths.clear()
	_banks.clear()
	_throttle_bodies.clear()
	_covers.clear()
	_inspection_shells.clear()
	_oil_pump_rotor = null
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
	var pitch := bore * PITCH_FACTOR
	_span = (n - 1) * pitch
	var fire := FiringOrders.for_spec(spec)
	# Each cylinder's bank angle and its crank-pin angle. As engine-sim's panigale_v4.mr places them, wires 1 and 3 (cylinders 1 and 3)
	# are on the -45 degree bank and wires 2 and 4 on the +45 degree bank. A pin angle is bank angle + fire angle, so the
	# cylinders on one pin share it: a V takes two pins, 120 degrees apart, as the wiring implies.
	var alpha: Array[float] = []
	var pin_deg: Array[float] = []
	var is_v := spec.layout == "V"
	var is_w := spec.layout == "W"
	var shared_pairs := is_v and spec.shared_v_crankpins
	for i in n:
		var a := (spec.bank_angle * 0.5 if i % 2 == 1 else -spec.bank_angle * 0.5) if is_v else 0.0
		if spec.v3r_style and is_v and n == 3:
			a = -a # two cylinders lean towards the front of the motorcycle
		if is_w:
			var outer := spec.bank_angle * 0.5
			var inner := 7.5
			a = [-outer - inner, -outer + inner, outer - inner, outer + inner][i % 4]
		alpha.append(a)
		pin_deg.append(fposmod(a - _rotation_direction * fire[i], 360.0))
	# pins: one per unique pin angle (V), so cylinders that share a pin share its x position; one per cylinder inline
	var pins: Array[float] = []
	var pin_of: Array[int] = []
	for i in n:
		if is_w:
			pins.append(pin_deg[i])
			pin_of.append(int(i / 4.0))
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
	_shaft_len = _span + EngineSpec.SHAFT_LENGTH * Units.M_TO_SCENE

	var steel := _mat(Color(0.45, 0.45, 0.48), 0.4)
	var iron := _mat(Color(0.2, 0.2, 0.22), 0.5)
	var alu := _mat(Color(0.6, 0.6, 0.63), 0.35)
	# shortcut: estimated casting contour and shaft openings; replace with measured factory geometry.
	var case_inner_radius := crankcase_inner_radius(spec)
	var case_wall := bore * 0.04
	var case_radius := crankcase_radius(spec)
	var case := MeshInstance3D.new()
	case.mesh = _make_case_shell(_shaft_len + bore * 0.5, case_radius, case_wall, EngineSpec.MAIN_JOURNAL_RADIUS * Units.M_TO_SCENE + 0.02, _gearbox_circles(spec, _preset_id))
	var case_material := (alu if _preset_id in CBR250RR_PRESETS else iron).duplicate() as StandardMaterial3D
	case_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	case.material_override = case_material
	case.position = Vector3(0, _crank_y, 0)
	add_child(case)
	case.name = "CrankcaseCover"
	_covers.append(case)
	if _preset_id in CBR250RR_PRESETS and spec.layout == "inline" and n == 2 and spec.stroke_type != "two_stroke":
		# shortcut: raised cast bosses suggest the MC51 exterior; replace with measured profiles.
		for side in [-1.0, 1.0]:
			for end in [-1.0, 1.0]:
				var boss := _add_cyl(case, case_radius * 0.34, bore * 0.05, Vector3(end * _shaft_len * 0.23, -case_radius * 0.12, side * case_radius), alu)
				boss.name = "CaseBoss%d_%d" % [int(end), int(side)]
				boss.rotation.x = PI * 0.5
				_covers.append(boss)
	# Casting seam and bolt heads are visual estimates, not measured hardware.
	var fastener := _mat(Color(0.7, 0.7, 0.72), 0.38)
	for side in [-1.0, 1.0]:
		for end in [-1.0, 1.0]:
			var bolt := _add_cyl(case, bore * 0.035, bore * 0.025, Vector3(end * (_shaft_len * 0.5), side * case_radius * 0.7, case_radius), fastener)
			bolt.rotation.x = PI / 2.0

	# crank: nose pulley, main journals, counterweights, crank pins and the flywheel flange, built by Crankshaft from
	# EngineSpec's own sizes, so the drawing and crank_mass_kg()/crank_inertia() describe the same hardware
	var m := Units.M_TO_SCENE
	var crank_layout: Array = []
	for k in pins.size():
		var x := -(stations - 1) * pitch * 0.5 + (pin_of[k] if is_w else k) * pitch
		crank_layout.append({"deg": pins[k], "x": x})
	var crank := Crankshaft.new()
	crank.build(spec, crank_layout, pitch, _shaft_len * 0.5 + STUB)
	_crank_node = crank
	_crank_node.position = Vector3(0, _crank_y, 0)
	add_child(_crank_node)
	_flywheel = crank.flywheel
	# the alternator cover: closes over the flywheel and stator on the +X side, from the case end face outward
	# shortcut: round shell sized to the flywheel with 10 mm margin; replace with the measured stator cover.
	var fw_t := clampf(spec.flywheel_width_mm, 5.0, 120.0) * Units.MM_TO_SCENE
	var fw_r := maxf(spec.rotor_radius_m() * Units.M_TO_SCENE, 0.05)
	var alternator_cover := SideCover.build(Vector2(_crank_y, 0.0), fw_r, Vector2(_crank_y, 0.0), fw_r, _shaft_len * 0.5 + bore * 0.25, _flywheel.position.x + fw_t * 0.5 + 0.06, 0.1, 0.03, case_material)
	alternator_cover.name = "AlternatorCover"
	add_child(alternator_cover)
	_covers.append(alternator_cover)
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
	if spec.stroke_type != "two_stroke" and not _preset_id in DRY_SUMP_PRESETS:
		_build_oil_pan(bore, case_radius, alu)
	if _preset_id in CBR250RR_PRESETS and spec.layout == "inline" and n == 2 and spec.stroke_type != "two_stroke":
		_build_cbr250rr_oil_parts(bore, case_radius, alu, steel)

	for i in n:
		var x := -(stations - 1) * pitch * 0.5 + pin_of[i] * pitch
		if shared_pairs and (i % 2 == 1 or i + 1 < n):
			x += (-1.0 if i % 2 == 0 else 1.0) * bore * 0.075
		_pin_x.append(x)
		_pin_phase.append(-fire[i]) # crank - fire, as the simulator's cylinder phase

	# balancer shaft below and ahead of the crank, its weight of balancer_kg at BALANCER_RADIUS, turning opposite the crank
	_balancer = Node3D.new()
	_balancer.position = Vector3(0.0, _crank_y - 0.5, 0.35)
	add_child(_balancer)
	var bal_r := 0.12
	var bal_len := spec.balancer_kg / STEEL_DENSITY / (PI * pow(bal_r / m, 2.0)) * m
	var bal_shaft := _add_cyl(_balancer, 0.08, _shaft_len, Vector3.ZERO, steel)
	bal_shaft.rotation.z = PI / 2.0
	if bal_len > 0.0:
		var bal_weight := _add_cyl(_balancer, bal_r, bal_len, Vector3(0.0, -EngineSpec.BALANCER_RADIUS * m, 0.0), iron)
		bal_weight.rotation.z = PI / 2.0

	# each cylinder sits in its own bank, turned by its bank angle about the crank centre; inline banks are not turned
	var centre := Vector3(0.0, _crank_y, 0.0)
	var timing_banks: Array[float] = []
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
		_build_cylinder(spec, _pin_x[i], bore, s, alu, steel, i, bank, xf, outboard)
		if build_yield:
			await get_tree().process_frame
		if spec.stroke_type != "two_stroke" and not timing_banks.has(alpha[i]):
			_build_timing_drive(bank, _pin_x[i], bore, s, timing_banks.size(), steel)
			timing_banks.append(alpha[i])
	var shared_inline := (_preset_id in ["kawasaki_zx25r", "kawasaki_zx25r_se"] and n == 4) or (_preset_id in CBR250RR_PRESETS and n == 2)
	if shared_inline and spec.layout == "inline" and spec.stroke_type != "two_stroke":
		_build_shared_inline_castings(bore, s, steel)
		if _preset_id in CBR250RR_PRESETS:
			_build_cbr250rr_coolant_paths(bore, s)
	if spec.induction == "injection" and _injector_points.size() > 1:
		IntakeModel.build_fuel_rail(self, steel)
	# fuel-injected four-strokes breathe straight from their velocity stacks for now; only carburettors get the airbox
	if spec.induction == "carburettor" and not _intake_mouths.is_empty():
		IntakeModel.build_airbox(self, spec, steel)
	_update_shadow_lod()
	set_assembled_view(_assembled)


# shortcut: rounded lower casting with a flat open cylinder deck; use measured OEM contours when available.
# Circles (Y, Z, radius) about the crank centre that the unified case has to wrap behind the crank: the mainshaft and countershaft gear stacks and the
# selector drum below them. Empty when the gearbox is not drawn in a case of its own (cars, and the presets in GearboxModel.CASE_CONFLICTS), so
# the crankcase keeps its plain outline there. shortcut: wall and gap are the gearbox's own estimates.
static func _gearbox_circles(spec: EngineSpec, preset_id: String) -> Array:
	if spec.vehicle_type == "car" or spec.gear_ratios.is_empty() or GearboxModel.CASE_CONFLICTS.has(preset_id):
		return []
	var tip := GearboxModel.main_tip_radius(spec) + GearboxModel.CASE_GAP + GearboxModel.CASE_WALL
	var main_z := -GearboxModel.primary_distance(spec)
	var counter_z := main_z - GearboxModel.SHAFT_GAP
	var counter_tip := GearboxModel.counter_tip_radius(spec) + GearboxModel.CASE_GAP + GearboxModel.CASE_WALL
	return [Vector3(0.0, main_z, tip), Vector3(0.0, counter_z, counter_tip),
		Vector3(-GearboxModel.DRUM_RISE, (main_z + counter_z) * 0.5, GearboxModel.DRUM_RADIUS + 0.03 + GearboxModel.CASE_GAP * 0.5 + GearboxModel.CASE_WALL)]


# Point of the case outline in direction `direction` (Y, Z about the crank centre): the hull of the crankcase's own rounded-box outline and the gearbox
# circles. Support-function sampling, so a direction picks the extreme point of whichever shape reaches furthest that way. `shrink` moves the outline in.
static func _hull_profile(direction: Vector2, radius: float, shrink: float, circles: Array) -> Vector2:
	var corner := radius * 0.4
	var shapes: Array = [Vector3(radius, radius, 0.0), Vector3(radius, -radius, 0.0),
		Vector3(-radius + corner, radius - corner, corner), Vector3(-radius + corner, -(radius - corner), corner)]
	shapes.append_array(circles)
	var best := Vector2.ZERO
	var best_value := -INF
	for item in shapes:
		var shape: Vector3 = item
		var shape_radius := maxf(shape.z - (shrink if shape.z > 0.0 else 0.0), 0.0)
		var value := direction.x * shape.x + direction.y * shape.y + shape_radius
		if value > best_value:
			best_value = value
			best = Vector2(shape.x, shape.y) + direction * shape_radius
	return best


static func _make_case_shell(length: float, radius: float, wall: float, shaft_hole: float, circles: Array = []) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 64
	var hole_radius := shaft_hole / cos(PI / float(count))
	for i in count:
		var a := Vector2.from_angle(TAU * float(i) / count)
		var b := Vector2.from_angle(TAU * float(i + 1) / count)
		var oa := _case_profile(a, radius) if circles.is_empty() else _hull_profile(a, radius, 0.0, circles)
		var ob := _case_profile(b, radius) if circles.is_empty() else _hull_profile(b, radius, 0.0, circles)
		var ca := _case_profile(a, radius - wall) if circles.is_empty() else _hull_profile(a, radius, wall, circles)
		var cb := _case_profile(b, radius - wall) if circles.is_empty() else _hull_profile(b, radius, wall, circles)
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
	return surface.commit()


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


# The oil pan every wet-sump four-stroke carries under its crankcase, with cooling ribs. A two-stroke has no sump (its crankcase is the charge pump) and the
# Bugatti W16 is dry-sump, so neither gets one. shortcut: box pan sized from the bore and case; replace with measured casting dimensions.
func _build_oil_pan(bore: float, case_radius: float, aluminium: Material) -> void:
	var pan_height := bore * 0.18
	var pan_top := _crank_y - case_radius
	var pan := _add_box(self, Vector3(_shaft_len * 0.7, pan_height, case_radius * 1.4), Vector3(0, pan_top - pan_height * 0.5, 0), aluminium)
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
	var pan_top := _crank_y - case_radius
	var pump := _add_cyl(self, bore * 0.14, bore * 0.12, Vector3(-_shaft_len * 0.18, pan_top + bore * 0.1, -case_radius * 0.5), steel)
	pump.name = "OilPumpHousing"
	pump.rotation.z = PI / 2.0
	_inspection_shells.append(pump)
	_oil_pump_rotor = Node3D.new()
	_oil_pump_rotor.name = "OilPumpRotor"
	pump.add_child(_oil_pump_rotor)
	var rotor := _add_cyl(_oil_pump_rotor, bore * 0.07, bore * 0.14, Vector3.ZERO, aluminium)
	rotor.name = "RotorShaft"
	_add_box(_oil_pump_rotor, Vector3(bore * 0.04, bore * 0.02, bore * 0.04), Vector3(bore * 0.045, bore * 0.075, 0), aluminium).name = "RotationMark"
	var strainer := _add_box(self, Vector3(bore * 0.3, pan_height * 0.25, bore * 0.25), Vector3(-_shaft_len * 0.18, pan_top - pan_height * 0.7, -case_radius * 0.25), steel)
	strainer.name = "OilPickupStrainer"
	_inspection_shells.append(strainer)
	# shortcut: schematic oil connections, replace with the engine's measured passage routing.
	var oil_mat := _mat(Color(0.72, 0.49, 0.14), 0.5)
	var oil_radius := bore * 0.015
	_add_schematic_connection("OilSchematicPickup", strainer.position, pump.position, oil_radius, oil_mat)
	var header_z := -case_radius + oil_radius
	var pump_header := Vector3(pump.position.x, _crank_y, header_z)
	_add_schematic_connection("OilSchematicPumpFeed", pump.position, pump_header, oil_radius, oil_mat)
	var journals := (_crank_node as Crankshaft).journals
	var left := pump_header.x
	var right := pump_header.x
	for journal in journals:
		left = minf(left, journal.position.x)
		right = maxf(right, journal.position.x)
	_add_schematic_connection("OilSchematicMainGallery", Vector3(left, _crank_y, header_z), Vector3(right, _crank_y, header_z), oil_radius, oil_mat)
	for i in journals.size():
		var journal := journals[i]
		var bearing_radius := (journal.mesh as CylinderMesh).top_radius * 1.45
		_add_schematic_connection("OilSchematicBearing%d" % i, Vector3(journal.position.x, _crank_y, header_z), Vector3(journal.position.x, _crank_y, -bearing_radius), oil_radius, oil_mat)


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


func _build_shared_inline_castings(bore: float, stroke: float, steel: Material) -> void:
	# The exterior is a continuous casting; its exact dimensions are not yet measured.
	for i in _banks.size():
		for prefix in ["CylinderCover", "HeadCover", "HeadGasket", "RockerCover"]:
			var part := _banks[i].get_node_or_null(prefix + str(i))
			if part != null:
				_covers.erase(part)
				part.free()
	var bank := _banks[0]
	var deck := stroke + PISTON_CROWN * bore + stroke / (_spec.compression_ratio - 1.0)
	var bottom := -(PISTON_SKIRT + 0.03) * bore
	var head_h := _head_height(bore)
	var exterior := _mat(Color(0.48, 0.5, 0.53), 0.48)
	var barrel := _make_barrel(bank, Vector3(_span + bore * 1.18, deck - bottom, bore * 1.18), Vector3(0, (deck + bottom) * 0.5, 0), bore, _pin_x, exterior)
	barrel.name = "InlineCylinderCasting"
	_covers.append(barrel)
	# The applicable manufacturer catalogues list a separate cylinder and base gasket.
	var base_gasket := _make_barrel(bank, Vector3(_span + bore * 1.18, bore * 0.018, bore * 1.18), Vector3(0, bottom, 0), bore, _pin_x, iron_material())
	base_gasket.name = "InlineCylinderBaseGasket"
	_covers.append(base_gasket)
	var head := _make_head(bank, Vector3(_span + bore * 1.24, head_h, bore * 1.24), Vector3(0, deck + head_h * 0.5, 0), bore, _pin_x)
	head.name = "InlineCylinderHead"
	_covers.append(head)
	var gasket := _make_barrel(bank, Vector3(_span + bore * 1.25, bore * 0.035, bore * 1.25), Vector3(0, deck, 0), bore, _pin_x, iron_material())
	gasket.name = "InlineHeadGasket"
	_covers.append(gasket)
	var cover := _make_cam_cover(bank, 0.0, _span + bore * PITCH_FACTOR, bore, deck, head_h, _pin_x)
	cover.name = "InlineCamCover"
	_covers.append(cover)
	for x in _pin_x:
		for side in [-1.0, 1.0]:
			for end in [-1.0, 1.0]:
				_add_cyl(head, bore * 0.055, bore * 0.04, Vector3(x + end * bore * 0.49, head_h * 0.5, side * bore * 0.49), steel)


func _make_cam_cover(bank: Node3D, x: float, width: float, bore: float, deck: float, head_h: float, centres: Array) -> CSGCombiner3D:
	# shortcut: contours and fasteners are illustrative; replace with measured castings when available.
	var bottom := deck + head_h
	var lift := maxf(_spec.intake_lift_mm, _spec.exhaust_lift_mm) * MM
	var top := deck + head_h * 1.1 + 2.0 * _cam_base() + lift + 0.05
	var size := Vector3(width + 0.08, top - bottom, maxf(bore * 1.24, (0.78 if _inclined_head() else bore * 0.44) + 2.0 * (_cam_base() + lift + _cam_lateral()) + 0.08))
	var cover := CSGCombiner3D.new()
	cover.position = Vector3(x, (top + bottom) * 0.5, 0)
	bank.add_child(cover)
	var casting := CSGBox3D.new()
	casting.name = "Casting"
	casting.size = size
	casting.material = _mat(Color(0.22, 0.24, 0.26), 0.42)
	cover.add_child(casting)
	_bevel_casting(cover, size, 0.018)
	var cavity := CSGBox3D.new()
	cavity.name = "CamCavity"
	cavity.operation = CSGShape3D.OPERATION_SUBTRACTION
	cavity.size = size - Vector3(0.04, 0.01, 0.04)
	cavity.position.y = -0.025
	cover.add_child(cavity)
	for cx in centres:
		var well := CSGCylinder3D.new()
		well.name = "PlugWell%d" % cover.get_child_count()
		well.operation = CSGShape3D.OPERATION_SUBTRACTION
		well.radius = 0.115
		well.height = size.y + 0.1
		well.sides = 24
		well.position.x = float(cx) - x
		cover.add_child(well)
		for side in [-1.0, 1.0]:
			var bolt := _add_cyl(cover, 0.035, 0.025, Vector3(float(cx) - x, size.y * 0.5 + 0.0125, side * size.z * 0.39), _mat(Color(0.62, 0.65, 0.68), 0.25))
			bolt.name = "CoverBolt%d" % cover.get_child_count()
			(bolt.mesh as CylinderMesh).radial_segments = 6
	return cover


static func _bevel_casting(parent: CSGCombiner3D, size: Vector3, bevel: float) -> void:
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
	var edge := minf(bevel, size.y * 0.2)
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
	return maxf(0.65 if _inclined_head() else HEAD_HEIGHT * bore, 2.0 * maxf(intake_r, exhaust_r) + 0.06)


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
	_bevel_casting(barrel, size, bore * 0.14)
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


func _make_head(bank: Node3D, size: Vector3, at: Vector3, bore: float, cylinders: Array, outboard := 1.0) -> CSGCombiner3D:
	var head := CSGCombiner3D.new()
	head.position = at
	bank.add_child(head)
	if _inclined_head():
		size.z = maxf(size.z, 1.0)
	var casting := CSGBox3D.new()
	casting.name = "Casting"
	casting.size = size
	casting.material = _mat(Color(0.48, 0.5, 0.53), 0.48)
	head.add_child(casting)
	_bevel_casting(head, size, bore * 0.14)
	for cylinder in cylinders:
		var cx: float = float(cylinder) - at.x
		_cut_head_hole(head, "SparkPlugBore", Vector3(cx, 0, 0), 0.075, size.y * 1.2, false)
		var n_in := int(ceilf(maxi(2, _spec.valves_per_cylinder) * 0.5))
		for intake in [true, false]:
			var diameter: float = (_spec.intake_valve_mm if intake else _spec.exhaust_valve_mm) * MM
			var z := (-1.0 if intake else 1.0) * bore * 0.22 * outboard
			for offs in _valve_offsets(n_in if intake else maxi(2, _spec.valves_per_cylinder) - n_in, minf(diameter, bore * 0.44)):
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
func _build_cylinder(spec: EngineSpec, x: float, bore: float, s: float, alu: Material, steel: Material, index: int, bank: Node3D, xf: Transform3D, outboard := 1.0) -> void:
	if spec.stroke_type == "two_stroke":
		_build_two_stroke_cylinder(spec, x, bore, s, alu, steel, index, bank, xf)
		return
	var bottom := -(PISTON_SKIRT + 0.03) * bore # barrel bottom, below the skirt at the bottom of the stroke
	# the deck sits where the piston crown reaches at the top, plus the clearance height that gives the compression ratio
	var deck := s + PISTON_CROWN * bore + s / (spec.compression_ratio - 1.0)
	var head_h := _head_height(bore)

	var barrel_pos := Vector3(x, (deck + bottom) * 0.5, 0)
	var head_pos := Vector3(x, deck + head_h * 0.5, 0)
	var exterior := _mat(Color(0.48, 0.5, 0.53), 0.48)
	# Estimated liquid-cooled castings: the bore stays round inside the rectangular outer jackets.
	var barrel_cover := _make_barrel(bank, Vector3(bore * 1.18, deck - bottom, bore * 1.18), barrel_pos, bore, [x], exterior)
	barrel_cover.name = "CylinderCover%d" % index
	_covers.append(barrel_cover)
	# shortcut: generic bore surface, replace with sourced liner construction when available.
	var bore_mat := _mat(Color(0.55, 0.58, 0.60), 0.4, 0.16)
	bore_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bore_surface := _add_rod_eye(bank, bore * 0.505, bore * 0.5, deck - bottom, bore_mat)
	bore_surface.name = "BoreSurface%d" % index
	bore_surface.position = barrel_pos
	_inspection_shells.append(bore_surface)
	if _preset_id in CBR250RR_PRESETS and spec.layout == "inline" and spec.cylinders == 2:
		# shortcut: schematic coolant jacket, replace with measured jacket geometry.
		var coolant_mat := _mat(Color(0.12, 0.48, 0.78), 0.3, 0.15)
		coolant_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var jacket := _add_rod_eye(bank, bore * 0.57, bore * 0.53, deck - bottom, coolant_mat, PI, PI)
		jacket.name = "CoolingSchematicJacket%d" % index
		jacket.position = barrel_pos
		_inspection_shells.append(jacket)
	var head_cover := _make_head(bank, Vector3(bore * 1.24, head_h, bore * 1.24), head_pos, bore, [x], outboard)
	head_cover.name = "HeadCover%d" % index
	_covers.append(head_cover)
	var gasket := _make_barrel(bank, Vector3(bore * 1.25, bore * 0.035, bore * 1.25), Vector3(x, deck, 0.0), bore, [x], iron_material())
	gasket.name = "HeadGasket%d" % index
	_covers.append(gasket)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var bolt := _add_cyl(head_cover, bore * 0.055, bore * 0.04, Vector3(sx * bore * 0.49, head_h * 0.5, sz * bore * 0.49), steel)
			bolt.name = "HeadBolt%d_%d" % [int(sx), int(sz)]
	# Estimated rocker cover bridges the two camshafts on this cylinder.
	var rocker := _make_cam_cover(bank, x, bore * PITCH_FACTOR, bore, deck, head_h, [x])
	rocker.name = "RockerCover%d" % index
	_covers.append(rocker)
	_build_valves(x, bore, deck, head_h, bore * PITCH_FACTOR, index, steel, bank, outboard)
	var plug_top := deck + head_h + 0.5
	var plug := Node3D.new()
	plug.name = "SparkPlug%d" % index
	plug.position = Vector3(x, deck, 0)
	bank.add_child(plug)
	_add_cyl(plug, 0.055, head_h + 0.12, Vector3(0, (head_h + 0.12) * 0.5, 0), steel).name = "MetalBody"
	var hex := _add_cyl(plug, 0.105, 0.09, Vector3(0, head_h + 0.035, 0), steel)
	(hex.mesh as CylinderMesh).radial_segments = 6
	hex.name = "Hex"
	_add_cyl(plug, 0.06, 0.31, Vector3(0, head_h + 0.25, 0), _mat(Color(0.9, 0.9, 0.86), 0.35)).name = "CeramicInsulator"
	_add_cyl(plug, 0.022, 0.08, Vector3(0, -0.04, 0), steel).name = "Electrode"
	_high_points.append(xf * Vector3(x, plug_top, 0.0))
	# exhaust port on the outside of the head: the front on an upright cylinder, the outboard face of a V bank
	_ports.append(xf * Vector3(x, deck + head_h * 0.5, outboard * head_half_depth(bore)))
	_port_directions.append(xf.basis * Vector3(0, 0, outboard))

	IntakeModel.build_runner(self, bank, x, bore, deck, head_h, index, xf, alu, steel, -outboard)

	_build_piston_rod(bank, bore, steel)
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
	var rail_offset := Vector3(0, 0.12, 0) if _spec.induction == "injection" and _injector_points.size() > 1 else Vector3.ZERO
	for point in _injector_points:
		out.append(transform * (point + rail_offset))
	return out


# Piston and connecting rod, the same on both strokes: the piston follows the crank pin through _update_rod.
func _build_piston_rod(bank: Node3D, bore: float, steel: Material) -> void:
	# piston: a cylinder of the bore with its pin across it; the pin sits at the node origin, which the rod drives
	var piston := Node3D.new()
	bank.add_child(piston)
	var piston_radius := bore * 0.5 - 0.01
	var piston_material := _mat(Color(0.72, 0.74, 0.75), 0.3)
	var skirt := MeshInstance3D.new()
	skirt.name = "PistonBody"
	skirt.mesh = _turned_profile(PackedVector2Array([
		Vector2(0.0, (PISTON_CROWN - 0.12) * bore), Vector2(piston_radius * 0.82, (PISTON_CROWN - 0.12) * bore),
		Vector2(piston_radius * 0.82, -PISTON_SKIRT * bore), Vector2(piston_radius * 0.98, -PISTON_SKIRT * bore),
		Vector2(piston_radius, (PISTON_CROWN - 0.04) * bore), Vector2(piston_radius * 0.98, PISTON_CROWN * bore),
		Vector2(0.0, PISTON_CROWN * bore)]))
	skirt.material_override = piston_material
	piston.add_child(skirt)
	var ring_material := _mat(Color(0.17, 0.19, 0.2), 0.45)
	for ring_index in 3:
		var ring := _add_cyl(piston, piston_radius + 0.002, bore * 0.025, Vector3(0, bore * (0.25 - ring_index * 0.055), 0), ring_material)
		ring.name = "PistonRing%d" % ring_index
	var gudgeon := _add_cyl(piston, bore * 0.12, bore * 0.8, Vector3.ZERO, steel)
	gudgeon.name = "WristPin"
	gudgeon.rotation.z = PI / 2.0
	for side in [-1.0, 1.0]:
		var boss := _add_cyl(piston, bore * 0.17, bore * 0.24, Vector3(side * bore * 0.30, 0, 0), piston_material)
		boss.name = "WristPinBoss%s" % ("L" if side < 0.0 else "R")
		boss.rotation.z = PI / 2.0
	_pistons.append(piston)

	# connecting rod: I-beam shaft (thin across the swing plane, wide along the crank axis), small and big end rings
	var rod := Node3D.new()
	bank.add_child(rod)
	_rods.append(rod)
	var shaft := _add_box(rod, Vector3(bore * 0.07, _rod_len, bore * 0.16), Vector3.ZERO, steel)
	shaft.name = "RodWeb"
	_rod_shafts.append(shaft)
	for side in [-1.0, 1.0]:
		_add_box(shaft, Vector3(bore * 0.14, _rod_len, bore * 0.035), Vector3(0, 0, side * bore * 0.08), steel).name = "BeamFlange%s" % ("L" if side < 0.0 else "R")
	var small := _add_rod_eye(rod, bore * 0.16, bore * 0.12, bore * 0.12, steel)
	small.name = "SmallEnd"
	small.rotation.z = PI / 2.0
	_rod_smalls.append(small)
	var pin_radius := EngineSpec.CRANK_PIN_RADIUS * Units.M_TO_SCENE
	var big := _add_rod_eye(rod, maxf(bore * 0.22, pin_radius * 1.3), pin_radius, bore * 0.12, steel)
	big.name = "BigEnd"
	big.rotation.z = PI / 2.0
	_rod_bigs.append(big)
	for side in [-1.0, 1.0]:
		var bolt := _add_cyl(big, bore * 0.026, bore * 0.14, Vector3(side * maxf(bore * 0.22, pin_radius * 1.3) * 0.78, 0, 0), steel)
		bolt.name = "CapBolt%s" % ("L" if side < 0.0 else "R")


# Revolved section in (radius, height), used for the piston shell and bearing eyes.
static func _turned_profile(profile: PackedVector2Array, start_angle := 0.0, sweep := TAU) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in profile.size() - 1:
		for step in 32:
			var a := start_angle + sweep * float(step) / 32.0
			var b := start_angle + sweep * float(step + 1) / 32.0
			var p := profile[row]
			var q := profile[row + 1]
			var v0 := Vector3(p.x * cos(a), p.y, p.x * sin(a))
			var v1 := Vector3(p.x * cos(b), p.y, p.x * sin(b))
			var v2 := Vector3(q.x * cos(a), q.y, q.x * sin(a))
			var v3 := Vector3(q.x * cos(b), q.y, q.x * sin(b))
			for vertex in [v0, v1, v2, v1, v3, v2]:
				surface.add_vertex(vertex)
	surface.generate_normals()
	return surface.commit()


static func _add_rod_eye(parent: Node3D, outer: float, inner: float, width: float, material: Material, start_angle := 0.0, sweep := TAU) -> MeshInstance3D:
	var eye := MeshInstance3D.new()
	eye.mesh = _turned_profile(PackedVector2Array([Vector2(inner, -width * 0.5), Vector2(outer, -width * 0.5),
		Vector2(outer, width * 0.5), Vector2(inner, width * 0.5), Vector2(inner, -width * 0.5)]), start_angle, sweep)
	eye.material_override = material
	parent.add_child(eye)
	return eye


# Two-stroke cylinder: barrel, head with its plug, transfer windows, exhaust port, reed block, piston and rod. No valves,
# cams or intake runner. The expansion chamber is drawn with the exhaust pipes (ExpansionChamber), from the same layout the solver uses.
func _build_two_stroke_cylinder(spec: EngineSpec, x: float, bore: float, s: float, alu: Material, steel: Material, index: int, bank: Node3D, xf: Transform3D) -> void:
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
	var plug_top := deck + head_h + 0.5
	_add_cyl(bank, 0.07, 0.5, Vector3(x, deck + head_h + 0.25, 0), black)
	_high_points.append(xf * Vector3(x, plug_top, 0.0))
	# The expansion chamber starts at the barrel's exhaust window when its dimensions are supplied.
	var exhaust_y := (exhaust_roof + port_floor) * 0.5 if spec.exhaust_port_area_mm2 > 0.0 and exhaust_roof > port_floor else deck + head_h * 0.5
	var exhaust := Vector3(x, exhaust_y, bore * 0.5 + BARREL_WALL)
	_ports.append(xf * exhaust)
	_port_directions.append(xf.basis * Vector3.FORWARD * -1.0)
	# reed block on the back of the crankcase, where the intake charge comes in
	IntakeModel.build_reed_block(self, bank, x, bore, bottom)
	if spec.induction == "carburettor":
		IntakeModel.build_carburettor(self, bank, x, bore, bottom, xf, index)
	_build_piston_rod(bank, bore, steel)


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
		cut.position = Vector3(0 if side == 0 else side * casting.radius * 0.5, (float(port[1]) + floor_y) * 0.5 - barrel.position.y, casting.radius * 0.5 if side == 0 else 0)
		barrel.add_child(cut)
	return barrel
	_add_combustion(bank, x, bore, deck)


# Valves per cylinder come from EngineSpec.valves_per_cylinder (ceil half intake toward the valley,
# floor half exhaust outboard, spaced 1.2 heads apart along the shaft). The lobe is always the convex
# envelope of the lift program; the drawing rides that envelope, so every follower - bucket or finger -
# stays tangent to the lobe all cycle: no float-off, no interference. Followers are sized from the
# measured contact footprint, and every valve is drawn as a complete seated set: face, seat ring,
# tulip, stem, guide, collet, retainer, spring, spring seat. Camshafts turn once per two crank turns.
func _build_valves(x: float, bore: float, deck: float, head_h: float, pitch: float, index: int, mat: Material, bank: Node3D, outboard := 1.0) -> void:
	var vpc := maxi(2, _spec.valves_per_cylinder)
	var n_in := int(ceilf(vpc * 0.5))
	if _sohc():
		# the cam sits on the bank centreline: the cam-to-pivot length is the valve's own offset plus the pivot-to-valve length
		_sohc_hw = {"archetype": "finger", "pivot_valve": SOHC_PIVOT_VALVE, "pivot_cam": SOHC_PIVOT_VALVE + bore * 0.22 * absf(outboard)}
	var hw: Dictionary = _hw()
	var base := _cam_base()
	var lobe_w := _lobe_width()
	for intake in [true, false]:
		var valve_mm: float = _spec.intake_valve_mm if intake else _spec.exhaust_valve_mm
		var d := minf(valve_mm * MM, bore * 0.44)
		var z := (-1.0 if intake else 1.0) * bore * 0.22 * outboard # intake inboard, exhaust outboard
		var inclination := _valve_inclination(z, head_h, intake)
		var axis := Basis(Vector3.RIGHT, inclination) * Vector3.UP
		var seat_y := deck + d * 0.5 * absf(sin(inclination))
		var stem_r := clampf(d * 0.09, 0.02, 0.03) # spec-derived stem, brief 2.2/4.2: 4.0-5.0 mm class
		var guide_r := stem_r * 1.45
		var finger_side := signf(z) if _finger_followers() else 0.0
		var cam := Node3D.new() # the camshaft's turn for this cylinder, axis along x above the valve stems
		cam.position = Vector3(x, seat_y, z) + axis * (head_h * 1.1 + base)
		if finger_side != 0.0 and _lever_finger():
			# the sourced two-lever law stands the cam axis (b - a) off the valve axis,
			# between the valve tip and the rocker shaft: [centreline | valve | cam | pivot]
			cam.position += Basis(Vector3.RIGHT, inclination) * Vector3(0.0, 0.0, finger_side * _cam_lateral())
		if _ohv():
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
			var shaft := _add_cyl(cam, 0.06, pitch, Vector3.ZERO, mat)
			shaft.rotation.z = PI / 2.0
			if _sohc():
				shaft.name = "SharedCamshaft%d" % index
			elif _ohv():
				shaft.name = "BlockCamshaft%d%s" % [index, "Intake" if intake else "Exhaust"]
			var bearing_x := x + pitch * 0.45
			var bearing := MeshInstance3D.new()
			bearing.name = "CamBearing%d%s" % [index, "Intake" if intake else "Exhaust"]
			var bearing_mesh := TorusMesh.new()
			bearing_mesh.inner_radius = 0.06
			bearing_mesh.outer_radius = 0.09
			bearing.mesh = bearing_mesh
			bearing.material_override = mat
			bearing.position = Vector3(bearing_x, cam.position.y, cam.position.z)
			bearing.rotation.z = PI * 0.5
			bank.add_child(bearing)
			if not _ohv(): # a block cam sits in the crankcase, there is no post up to the head
				BikeChassis.add_member(bank, "CamBearingSupport%d%s" % [index, "Intake" if intake else "Exhaust"], Vector3(bearing_x, deck + head_h * 0.70, cam.position.z), Vector3(bearing_x, cam.position.y - 0.07, cam.position.z), 0.045, mat)
		_cams.append({"node": cam, "intake": intake, "cyl": index})
		# The envelope and its ride come first: the follower sizes below follow the measured footprint.
		var profile_key := Vector2(int(intake), finger_side)
		if not _cam_profiles.has(profile_key):
			var profile: Dictionary
			if _ohv():
				profile = _ohv_profile(intake, base) # a flat lifter in the block: lift is the valve lift over the rocker ratio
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
			profile["valid"] = profile.gap <= CamProfile.CONTACT_TOL and profile.pressure_angle_deg <= CamProfile.PA_LIMIT and profile.min_contact >= contact_min and profile.max_contact <= contact_max
			if not profile.valid:
				push_warning("%s %s cam remains schematic: envelope gap %.3f mm; contact [%.2f, %.2f] mm, face [%.2f, %.2f] mm" % [_preset_id, "intake" if intake else "exhaust", profile.gap / MM, profile.min_contact / MM, profile.max_contact / MM, contact_min / MM, contact_max / MM])
			_cam_profiles[profile_key] = profile
		var cam_profile: Dictionary = _cam_profiles[profile_key]
		var offsets := _valve_offsets(n_in if intake else vpc - n_in, d)
		var bucket_height := minf(head_h * 0.25, 0.08)
		# MC51-family lifter crown: Ø ~20 mm absolute (brief 5), not bore-relative.
		var nominal_radius := float(hw.bucket_radius) if hw.has("bucket_radius") else d * 0.40
		var bucket_radius := maxf(nominal_radius, (float(cam_profile.bucket_lat) if cam_profile.has("bucket_lat") else 0.0) + 0.02)
		var retainer_height := minf(head_h * 0.10, 0.025)
		var stem_length := head_h * 1.1 - (0.02 if _finger_followers() else 0.0)
		var retainer_touch := head_h * 1.1 - (bucket_height if not _finger_followers() else CamProfile.PAD_THICKNESS)
		var retainer_offset := retainer_touch - retainer_height
		for j in offsets.size():
			var offs: float = offsets[j]
			var valve := Node3D.new()
			valve.name = "Valve%d%s%d" % [index, "Intake" if intake else "Exhaust", j]
			valve.position = Vector3(x + offs, seat_y, z)
			valve.rotation.x = inclination
			bank.add_child(valve)
			_add_cyl(valve, d * 0.5, 0.02, Vector3(0.0, 0.01, 0.0), mat) # the face, seated at the deck when closed
			_add_cyl(valve, stem_r, stem_length, Vector3(0.0, stem_length * 0.5, 0.0), mat) # the stem, up through the head
			var neck := _add_cyl(valve, stem_r, 0.05, Vector3(0,0.045,0),mat)
			neck.name = "ValveTulip"
			(neck.mesh as CylinderMesh).bottom_radius = d * 0.44
			var follower: Dictionary = {}
			if _finger_followers():
				follower = _build_follower(bank, valve.position, axis, head_h * 1.1, inclination, signf(z), mat, cam_profile)
			elif not _ohv(): # an OHV valve stem is pressed by a rocker, not a bucket
				var bucket := _add_cyl(valve, bucket_radius, bucket_height, Vector3(0.0, head_h * 1.1 - bucket_height * 0.5, 0.0), mat)
				bucket.name = "ValveTappet"
			var retainer_r := maxf(d * 0.34, guide_r * 1.3)
			var retainer := _add_cyl(valve, retainer_r, retainer_height, Vector3(0.0, retainer_touch - retainer_height * 0.5, 0.0), mat)
			retainer.name = "ValveSpringRetainer"
			var collet := _add_cyl(valve, stem_r * 1.9, 0.006, Vector3(0.0, retainer_offset - 0.003, 0.0), mat)
			collet.name = "ValveCollet"
			var guide := _add_cyl(bank, guide_r, head_h * 0.55, Vector3(x + offs, deck + head_h * 0.50, z), mat)
			guide.position = valve.position + axis * (head_h * 0.50)
			guide.rotation.x = inclination
			guide.name = "ValveGuide%d%s%d" % [index, "Intake" if intake else "Exhaust", j]
			# The seat the face closes onto: a angled band just outside the face rim, cast in the head.
			var ring := _add_cyl(bank, d * 0.5 + 0.008, 0.014, valve.position + axis * 0.007, mat)
			(ring.mesh as CylinderMesh).top_radius = d * 0.5 + 0.002
			ring.rotation.x = inclination
			ring.name = "ValveSeatRing%d%s%d" % [index, "Intake" if intake else "Exhaust", j]
			var spring: MeshInstance3D = null
			var springs: Array = []
			var spring_base := seat_y + head_h * 0.20
			var spring_top := seat_y + retainer_offset
			if _desmodromic():
				pass # a desmo valve has no coil closing spring [13][14]; the hairpin assist lives on its closing lever
			else:
				var spring_seat := _add_cyl(bank,d * 0.34,0.012,valve.position + axis * (head_h * 0.20 - 0.006),mat)
				spring_seat.name = "ValveSpringSeat"
				spring_seat.rotation.x = inclination
				spring = _add_valve_spring(valve, axis, inclination, seat_y, spring_base, spring_top, d, "ValveSpring%d%s%d" % [index, "Intake" if intake else "Exhaust", j], mat)
				springs.append({"node": spring, "base": spring_base, "top_bias": 0.0})
				if hw.get("dual_springs", false):
					# RR-R runs an inner spring beside every outer one (OEM 14752/14762-MKR-D11)
					var inner_base := spring_base + 0.012
					var inner := _add_valve_spring(valve, axis, inclination, seat_y, inner_base, spring_top - 0.004, d * 0.6, "ValveSpringInner%d%s%d" % [index, "Intake" if intake else "Exhaust", j], mat)
					springs.append({"node": inner, "base": inner_base, "top_bias": -0.004})
			_valves.append({"node": valve, "seat": seat_y, "intake": intake, "cyl": index, "spring": spring, "springs": springs, "spring_base": spring_base, "retainer_offset": retainer_offset, "retainer_r": retainer_r, "axis": axis, "rest": valve.position, "follower": follower, "closer": {}, "stem_length": stem_length, "profile": profile_key})
			if _ohv():
				_build_ohv_hardware(bank, _valves[_valves.size() - 1], cam, base, head_h, mat, "%d%s%d" % [index, "Intake" if intake else "Exhaust", j])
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


func _add_valve_spring(valve: Node3D, axis: Vector3, inclination: float, seat_y: float, base: float, top: float, d: float, spring_name: String, mat: Material) -> MeshInstance3D:
	if _valve_spring_mesh == null:
		_valve_spring_mesh = _valve_coil_mesh()
	var spring := MeshInstance3D.new()
	spring.name = spring_name
	spring.mesh = _valve_spring_mesh
	spring.material_override = mat
	spring.basis = Basis(Vector3.RIGHT, inclination) * Basis(Vector3.BACK, PI * 0.5)
	spring.position = valve.position + axis * ((base + top) * 0.5 - seat_y)
	spring.scale = Vector3((top - base) / 0.1, d * 0.28 / 0.03, d * 0.28 / 0.03)
	valve.get_parent().add_child(spring)
	return spring


static func _valve_offsets(count: int, d: float) -> Array:
	# Valves of one port, spaced along the shaft: 2 gives the historical +/-0.6-heads pair.
	var out: Array = []
	for j in count:
		out.append((j - (count - 1) * 0.5) * d * 1.2)
	return out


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
			var cam_rot := deg_to_rad(_rotation_direction * phi * 0.5)
			var w := PackedVector2Array()
			for p in plane_pts:
				w.append(p.rotated(cam_rot))
			var theta := 0.0
			if side != 0.0:
				var f := func(t: float) -> float:
					var m2 := -Vector2(1.0, 0.0).rotated(inc + t)
					var reach := -INF
					for q in w:
						reach = maxf(reach, m2.dot(q))
					return reach - m2.dot(p0)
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
			var want := bucket_lat + 0.02
			for vv in _valves:
				if vv.profile != k or not vv.follower.is_empty():
					continue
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
				var lo = minf(0.0, centre - half)
				var hi = maxf(0.0, centre + half)
				(arm.mesh as BoxMesh).size.z = hi - lo
				arm.position.z = (lo + hi) * 0.5
	_build_desmo_closers()
	# the first pose must come from the baked ride, not the program
	update_crank(_timing_last_angle)


static func _support(pts: PackedVector2Array, n: Vector2, hint: Array) -> Array:
	# Support of the convex polygon along unit n, walked from the previous hit: the sample normals
	# advance steadily, so the pointer amortises to a full turn of steps over the whole cycle.
	# The vertices are float32: steps smaller than the dot noise must not stop the walk mid-slope.
	var m := pts.size()
	var idx: int = hint[0]
	var best := pts[idx].dot(n)
	var eps := 1e-10
	for guard in 2 * m:
		var nxt := pts[(idx + 1) % m].dot(n)
		var prv := pts[(idx - 1 + m) % m].dot(n)
		if nxt >= best - eps and nxt >= prv:
			idx = (idx + 1) % m
			best = nxt
			continue
		if prv > best + eps:
			idx = (idx - 1 + m) % m
			best = prv
			continue
		break
	hint[0] = idx
	return [best, pts[idx]]


static func _ride_at(arr: PackedFloat64Array, phi: float) -> float:
	# Sampled once per crank degree; linear between samples.
	var n := arr.size() - 1
	var i0 := int(phi) % n
	var frac: float = phi - floor(phi)
	return arr[i0] + (arr[(i0 + 1) % n] - arr[i0]) * frac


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
		var collar := _add_cyl(v.node, collar_r, collar_h, Vector3(0.0, under_y + collar_h * 0.5, 0.0), _mat(Color(0.6, 0.6, 0.64), 0.4))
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
		var lever_mat := _mat(Color(0.52, 0.54, 0.58), 0.45)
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
		for tine_x in [-0.033, 0.033]:
			_add_arm(closer, Vector3(tine_x, -0.016, 0.0), Vector3(tine_x, -0.006, 0.0), 0.004, lever_mat).name = "CloserTine"
		var roller := _add_cyl(closer, roller_r, 0.05, clip, _mat(Color(0.72, 0.72, 0.76), 0.3))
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
	# p measured from the cam axis LINE (the shaft's x is the lobe plane, not a distance)
	var to := p - cam.position
	return to - cam.global_transform.basis.x * to.dot(cam.global_transform.basis.x)


static func _add_arm(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var m := _add_cyl(parent, maxf(radius, 0.001), a.distance_to(b), (a + b) * 0.5, mat)
	if b != a:
		m.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	return m


# The architecture gate: sourced per preset (VALVETRAIN_HARDWARE). RR-R and the V4's
# opener are finger followers; the V4 additionally gets its closing levers in the bake.
func _finger_followers() -> bool:
	return _archetype() in ["finger", "desmo"]


func _desmodromic() -> bool:
	return _archetype() == "desmo"


func _sohc() -> bool:
	return _spec != null and _spec.cam_layout == "sohc"


func _ohv() -> bool:
	return _spec != null and _spec.cam_layout == "ohv"


# The lobe envelope for a flat lifter in the block: the preset's valve lift divided by the rocker ratio.
func _ohv_profile(intake: bool, base: float) -> Dictionary:
	var lifts := PackedFloat64Array()
	for i in CamProfile.SAMPLES:
		lifts.append(Cylinder.valve_lift(_spec, intake, 720.0 * i / CamProfile.SAMPLES) * Units.M_TO_SCENE / OHV_RATIO)
	return CamProfile.synthesize(lifts, base, _rotation_direction, 0.0)


# The hardware table that applies to THIS build. The per-preset table (sourced dimensions for a DOHC engine) applies only to the
# layout it was sourced for: a preset switched to SOHC must not inherit another layout's dimensions, so it gets the SOHC table
# (or the class defaults for any other layout) instead.
func _hw() -> Dictionary:
	if _sohc():
		return _sohc_hw
	if _spec != null and _spec.cam_layout != "dohc":
		return {}
	return VALVETRAIN_HARDWARE.get(_preset_id, {})


func _archetype() -> String:
	return String(_hw().get("archetype", "bucket"))


func _cam_base() -> float:
	return float(_hw().get("cam_base", CAM_BASE))


func _lobe_width() -> float:
	return float(_hw().get("lobe_width", LOBE_WIDTH))


func _lever_finger() -> bool:
	var hw: Dictionary = _hw()
	return hw.has("pivot_cam") and hw.has("pivot_valve")


func _cam_lateral() -> float:
	# the lever law's cam-axis offset from the valve axis, b - a, scene units. Signed: positive puts the cam outboard of the
	# valve ([valve | cam | pivot], the RR-R and V4 fingers), negative puts it inboard ([pivot | valve | cam], the SOHC rocker).
	if not _lever_finger():
		return 0.0
	var hw: Dictionary = _hw()
	return float(hw.pivot_valve) - float(hw.pivot_cam)


# OHV valve gear for one valve: a lifter on the lobe, a pushrod up the side of the barrel, and a rocker pivoting between the
# pushrod end and the valve tip. The valve arm is OHV_RATIO times the pushrod arm, so the valve moves OHV_RATIO times as far
# as the lifter. Stored on the valve's record (`ohv`, `ratio`) so update_crank poses it from the same baked lift table.
func _build_ohv_hardware(bank: Node3D, v: Dictionary, cam: Node3D, base: float, head_h: float, mat: Material, tag: String) -> void:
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


func _build_follower(bank: Node3D, rest: Vector3, axis: Vector3, stem: float, inclination: float, side: float, mat: Material, cam_profile: Dictionary = {}) -> Dictionary:
	# shaft-pivoted finger follower with a sliding tip pad; lever arms from the sourced
	# two-lever law when the profile carries them (RR-R, V4 opener), else the illustrative default
	var length := float(cam_profile.pivot_valve) if float(cam_profile.get("pivot_valve", 0.0)) > 0.0 else CamProfile.FINGER_LENGTH
	var frame := Basis(Vector3.RIGHT, inclination)
	var pivot := rest + axis * stem + frame * Vector3(0, 0, side * length)
	var follower := Node3D.new()
	follower.name = "FingerFollower"
	follower.position = pivot
	follower.rotation.x = inclination
	bank.add_child(follower)
	# The pad face spans the contact footprint the ride measured; the arm reaches from the pivot to it.
	var pad_lo := float(cam_profile.pad_lo) if not cam_profile.is_empty() and cam_profile.has("pad_lo") else -side * length - 0.06
	var pad_hi := float(cam_profile.pad_hi) if not cam_profile.is_empty() and cam_profile.has("pad_hi") else -side * length + 0.06
	var centre := (pad_lo + pad_hi) * 0.5
	var half := maxf((pad_hi - pad_lo) * 0.5 + 0.02, 0.06)
	var arm_lo := minf(0.0, centre - half)
	var arm_hi := maxf(0.0, centre + half)
	_add_box(follower, Vector3(0.065, 0.02, arm_hi - arm_lo), Vector3(0,-0.01,(arm_lo + arm_hi) * 0.5), mat).name = "Arm"
	_add_box(follower, Vector3(0.08,0.02,2.0 * half), Vector3(0,-0.01,centre), mat).name = "TipPad"
	var pin := _add_cyl(bank,0.025,0.10,pivot,mat)
	pin.name = "RockerPivotPin"
	pin.rotation.z = PI * 0.5
	var support := _add_box(bank,Vector3(0.12,0.06,0.08),pivot-axis * 0.055,mat)
	support.name = "RockerPivotSupport"
	support.rotation.x = inclination
	return {"node":follower,"length":length,"side":side,"inclination":inclination}


static func _valve_coil_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 120
	for i in segments:
		for j in 8:
			for pair in [Vector2i(i,j),Vector2i(i+1,j),Vector2i(i,j+1),Vector2i(i,j+1),Vector2i(i+1,j),Vector2i(i+1,j+1)]:
				var u := float(pair.x) / segments
				var phase := TAU * 6.0 * u
				var around: float = TAU * pair.y / 8.0
				# Ground end turns; only the central four turns advance axially.
				var axial := clampf((u - 1.0/6.0) * 1.5,0.0,1.0)
				var r := 0.03 + 0.004 * cos(around)
				surface.add_vertex(Vector3(-0.046 + 0.092 * axial + 0.004 * sin(around),r*cos(phase),r*sin(phase)))
	surface.generate_normals()
	return surface.commit()


func _build_timing_drive(bank: Node3D, cylinder_x: float, bore: float, _stroke: float, bank_index: int, material: Material) -> void:
	# Estimated common DOHC drive; dimensions are visual placeholders until a preset supplies measured hardware.
	var x := _shaft_len * 0.5 + 0.20 + bank_index * 0.20
	var first_cam: Node3D = _cams[_cams.size() - 2].node
	var second_cam: Node3D = _cams[_cams.size() - 1].node
	var cam_y := first_cam.position.y
	var crank_r := 0.175 if _inclined_head() else bore * 0.10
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
		var shaft_end := _span * 0.5 + bore * PITCH_FACTOR * 0.5
		if x > shaft_end:
			var extension := _add_cyl(cam, 0.06, x - shaft_end + 0.10, Vector3((shaft_end + x) * 0.5 - cylinder_x, 0.0, 0.0), material)
			extension.name = "TimingCamExtension"
			extension.rotation.z = PI * 0.5
		var pulley: Node3D
		if _spec.cam_drive_style == "belt":
			pulley = _add_cyl(cam, cam_r, 0.10, Vector3(x - cylinder_x, 0, 0), material)
			pulley.rotation.z = PI * 0.5
		else:
			pulley = _timing_sprocket(cam, cam_r, 24, Vector3(x - cylinder_x, 0, 0), material)
		pulley.name = "TimingCamPulley"
	if _spec.cam_drive_style == "belt":
		var belt := BeltVisual.build(path, 0.10, Materials.tyre())
		belt.name = "TimingBelt"
		belt.position.x = x
		bank.add_child(belt)
	else:
		# shortcut: straight illustrative guides follow the estimated chain path, not measured engine hardware.
		var tensioner_added := false
		for i in path.size() - 1:
			var segment := path[i + 1] - path[i]
			if absf(segment.x) < (cam_y - _crank_y) * 0.45:
				continue
			var mid := (path[i] + path[i + 1]) * 0.5
			var guide := _add_box(bank, Vector3(0.12, segment.length() * 0.84, 0.045), Vector3(x, mid.x, mid.y - signf(mid.y) * 0.04), _mat(Color(0.48, 0.32, 0.13), 0.65))
			guide.name = "TimingChainGuide%d" % i
			guide.rotation.x = atan2(segment.y, segment.x)
			if not tensioner_added:
				var tensioner := _add_cyl(bank, 0.075, 0.12, Vector3(x, mid.x, mid.y + signf(mid.y) * 0.10), material)
				tensioner.name = "TimingChainTensioner"
				tensioner.rotation.x = PI * 0.5
				tensioner_added = true
		var length := Drivetrain.path_length(path)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = maxi(2, roundi(length / (2.0 * crank_r * sin(PI / 12.0))))
		mm.mesh = _timing_chain_link_mesh(length / mm.instance_count)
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


static func _timing_sprocket(parent: Node3D, radius: float, teeth: int, at: Vector3, material: Material) -> Node3D:
	# shortcut: timing tooth counts are illustrative until the preset supplies measured values.
	var sprocket := Sprocket.build(teeth, 0.08, material, false)
	# CSG polygon extrusion ends at its origin; centre it on the chain plane.
	(sprocket.get_node("Teeth") as CSGPolygon3D).position.x = 0.04
	var scale := radius / Sprocket.pitch_radius(teeth)
	sprocket.scale = Vector3(1.0, scale, scale)
	sprocket.position = at
	parent.add_child(sprocket)
	return sprocket


static func _timing_chain_link_mesh(pitch: float) -> ArrayMesh:
	# shortcut: roller-chain proportions are illustrative until timing-chain dimensions are sourced.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plate := ChainLink.plate_mesh(pitch, 0.012, pitch * 0.30)
	for side in [-1.0, 1.0]:
		surface.append_from(plate, 0, Transform3D(Basis.IDENTITY, Vector3(side * 0.045, 0, 0)))
	var roller := CylinderMesh.new()
	roller.top_radius = pitch * 0.22
	roller.bottom_radius = pitch * 0.22
	roller.height = 0.10
	roller.radial_segments = 12
	surface.append_from(roller, 0, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, 0, -pitch * 0.5)))
	return surface.commit()


func _update_timing_chain(drive: Dictionary, crank_deg: float) -> void:
	if is_equal_approx(drive.last, crank_deg):
		return
	drive.last = crank_deg
	var path: PackedVector2Array = drive.path
	var cumulative: PackedFloat32Array = drive.cumulative
	var mm: MultiMesh = drive.mesh
	for i in mm.instance_count:
		var distance: float = fposmod(float(i) * drive.length / mm.instance_count - deg_to_rad(crank_deg) * drive.radius, drive.length)
		var low := 0
		var high := path.size() - 1
		while low + 1 < high:
			var mid := (low + high) / 2
			if cumulative[mid] <= distance:
				low = mid
			else:
				high = mid
		var segment := path[low + 1] - path[low]
		var length := cumulative[low + 1] - cumulative[low]
		if length > 0.0:
			var point := path[low] + segment * ((distance - cumulative[low]) / length)
			var basis := Basis(Vector3.RIGHT, atan2(-segment.x, segment.y))
			mm.set_instance_transform(i, Transform3D(basis, Vector3(drive.x, point.x, point.y)))


# Flat translating follower; callers needing finite-face validation use the cached build result.
static func _lobe_outline(intake: bool, spec: EngineSpec, direction := -1.0) -> PackedVector2Array:
	return CamProfile.from_spec(spec, intake, CAM_BASE, direction).polygon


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
func chassis_envelope() -> AABB:
	var parts: Array[Node3D] = []
	parts.append_array(_covers)
	parts.append_array(_two_stroke_exterior)
	var bounds := AABB()
	var first := true
	for part in parts:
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
	if _oil_pump_rotor != null:
		# shortcut: direct external 21T/43T mesh inferred from the catalogue; verify the drive layout.
		_oil_pump_rotor.rotation.y = deg_to_rad(-_rotation_direction * crank_deg * 21.0 / 43.0)
	if _balancer != null:
		_balancer.rotation.x = deg_to_rad(-_rotation_direction * crank_deg)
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
		c.node.rotation.x = deg_to_rad(_rotation_direction * fposmod(crank_deg + _pin_phase[c.cyl], 720.0) * 0.5)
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
	var length := d.length()
	_rods[i].position = (pin + wrist) * 0.5
	_rods[i].quaternion = Quaternion(Vector3.UP, d.normalized()) # local +Y points from the small end to the big end
	var box: BoxMesh = _rod_shafts[i].mesh
	var size := box.size
	var small_radius := _rod_smalls[i].mesh.get_aabb().size.x * 0.5
	var big_radius := _rod_bigs[i].mesh.get_aabb().size.x * 0.5
	size.y = maxf(length - small_radius - big_radius, 0.001)
	box.size = size
	_rod_shafts[i].position.y = (small_radius - big_radius) * 0.5
	for flange in _rod_shafts[i].get_children():
		var flange_mesh: BoxMesh = flange.mesh
		flange_mesh.size.y = size.y
	_rod_smalls[i].position = Vector3(0.0, -length * 0.5, 0.0)
	_rod_bigs[i].position = Vector3(0.0, length * 0.5, 0.0)


# The chamber's flame and spark, built inside the cylinder's own bank frame. The plug sits in the head, so its electrode
# is at the chamber roof: the flame is centred there and grows down into the bore.
func _add_combustion(bank: Node3D, x: float, bore: float, deck: float) -> void:
	var roof := deck - 0.01 # the head's underside, where the plug's electrode reaches into the charge
	var index := _flames.size()
	var piston: Node3D = _pistons.back() if not _pistons.is_empty() else null
	_flames.append(_add_flame(bank, index, Vector3(x, roof, 0.0)))
	_sparks.append(_add_spark(bank, index, Vector3(x, roof - 0.02, 0.0)))
	_spark_lights.append(_add_combustion_light(bank, index, Vector3(x, roof - 0.05, 0.0), bore))
	_spark_left.append(0.0)
	_burn_seen.append(0.0)
	_flame_level.append(0.0)
	_flame_front.append(0.0)
	_chambers.append({"bank": bank, "x": x, "roof": roof, "bore": bore, "piston": piston, "crown": PISTON_CROWN * bore})


# The flame is a disc of light the diameter of the bore and the height of the chamber, so it fills the chamber and no more
# of it: the top sits on the head, the bottom on the piston crown, and the sides just inside the barrel wall. A sphere
# sized for the look would have poked through the head and out of the barrel.
func _add_flame(bank: Node3D, index: int, at: Vector3) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 1.0
	mesh.height = 1.0
	mesh.radial_segments = 16
	var flame := MeshInstance3D.new()
	flame.name = "Flame%d" % index
	flame.mesh = mesh
	flame.material_override = _flame_material()
	flame.position = at
	flame.scale = Vector3.ONE * 0.001
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.visible = false
	bank.add_child(flame)
	return flame


func _add_spark(bank: Node3D, index: int, at: Vector3) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.035
	mesh.height = 0.07
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(0.85, 0.95, 1.0, 1.0)
	var spark := MeshInstance3D.new()
	spark.name = "Spark%d" % index
	spark.mesh = mesh
	spark.material_override = mat
	spark.position = at
	spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spark.visible = false
	bank.add_child(spark)
	return spark


func _add_combustion_light(bank: Node3D, index: int, at: Vector3, bore: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = "CombustionLight%d" % index
	light.position = at
	light.omni_range = bore * 2.6
	light.light_color = Color(1.0, 0.72, 0.4)
	light.light_energy = 0.0
	light.shadow_enabled = false # a flash this short is not worth a shadow map, and it would flicker
	light.visible = false
	bank.add_child(light)
	return light


func _update_shadow_lod() -> void:
	# Cull shadow casting from internal and inspection parts: shadows should only be cast by covers and exteriors.
	for shell in _inspection_shells:
		_set_shadow_off(shell)
	for piston in _pistons:
		_set_shadow_off(piston)
	for rod in _rods:
		_set_shadow_off(rod)
	for v in _valves:
		_set_shadow_off(v.node)
	for c in _cams:
		_set_shadow_off(c.node)
	if _crank_node != null:
		_set_shadow_off(_crank_node)


static func _set_shadow_off(node: Node) -> void:
	if node is GeometryInstance3D:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_set_shadow_off(child)


# One material per flame: the colour changes every frame with the gas temperature.
func _flame_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 0.5, 0.12, 0.0)
	mat.disable_receive_shadows = true
	return mat


# Fires the flame and the spark from the simulation's own numbers. cyls are the sim's cylinders (Cylinder or
# TwoStrokeCylinder: both carry burn_energy, burn_energy_left and temp). Call after update_crank, so the chamber is where
# the piston has just put it.
func update_combustion(cyls: Array, delta: float) -> void:
	if _flames.is_empty():
		return
	for i in mini(cyls.size(), _flames.size()):
		var c = cyls[i]
		var total: float = float(c.burn_energy)
		var left: float = float(c.burn_energy_left)
		var temp: float = float(c.temp)
		var bore: float = _chambers[i].bore
		var fraction := 0.0
		if total > 1e-9:
			fraction = clampf(1.0 - left / total, 0.0, 1.0)
		# the charge lights: burn_energy_left starts falling. That instant is the spark.
		if fraction > 0.0 and _burn_seen[i] <= 0.0:
			_spark_left[i] = SPARK_FLASH_TIME
		_burn_seen[i] = fraction
		# Two things, kept apart because they are two different facts: the FRONT grows with the burned fraction (a
		# sphere of flame from the plug, sqrt of the burned mass by volume), and the BRIGHTNESS peaks part way through,
		# when the burn is fastest. The burn ends at frame N, so the glow is held for FLAME_FADE instead of snapping.
		var target := 0.0
		if fraction > 0.0 and fraction < 1.0:
			target = pow(sin(PI * fraction), 0.6)
			_flame_front[i] = sqrt(fraction)
		elif fraction <= 0.0:
			_flame_front[i] = 0.0 # the charge was reset for a new cycle
		_flame_level[i] = target if target >= _flame_level[i] else maxf(target, _flame_level[i] - delta / FLAME_FADE)
		var glow := _flame_level[i]
		var heat := clampf((temp - FLAME_COOL_K) / (FLAME_HOT_K - FLAME_COOL_K), 0.0, 1.0) if temp > 0.0 else 0.5
		var flame := _flames[i]
		flame.visible = glow > 0.01
		# contained: the chamber is between the crown at this crank angle and the head, and inside the bore
		var piston: Node3D = _chambers[i].piston
		var crown: float = float(_chambers[i].roof)
		if piston != null:
			crown = piston.position.y + float(_chambers[i].crown)
		var height := maxf(float(_chambers[i].roof) - crown, 0.004)
		var r := bore * lerpf(FLAME_MIN_SCALE, FLAME_MAX_SCALE, _flame_front[i])
		flame.scale = Vector3(maxf(r, 0.001), height, maxf(r, 0.001))
		flame.position.y = crown + height * 0.5
		var mat: StandardMaterial3D = flame.material_override
		mat.albedo_color = Color(1.0, lerpf(0.32, 0.82, heat), lerpf(0.05, 0.5, heat), glow)
		_spark_left[i] = maxf(_spark_left[i] - delta, 0.0)
		var flash := _spark_left[i] / SPARK_FLASH_TIME
		_sparks[i].visible = flash > 0.0
		# the light is the spark's flash AND the burn's glow: with the covers on, the flame is hidden inside the head but
		# the light it makes is not, so the engine flashes from the combustion rather than only from the spark plug
		_spark_lights[i].visible = flash > 0.0 or glow > 0.02
		if _spark_lights[i].visible:
			_spark_lights[i].light_energy = SPARK_LIGHT_ENERGY * maxf(flash, glow * 0.7)
			_spark_lights[i].light_color = Color(1.0, lerpf(0.5, 0.82, heat), lerpf(0.15, 0.55, heat))


# ---- what a test (or a HUD) can ask about the combustion ----
func flame_count() -> int:
	return _flames.size()


func flame_visible(i: int) -> bool:
	return i >= 0 and i < _flames.size() and _flames[i].visible


func flame_radius(i: int) -> float:
	return _flames[i].scale.x if i >= 0 and i < _flames.size() else 0.0


func flame_position(i: int) -> Vector3:
	return _flames[i].global_position if i >= 0 and i < _flames.size() else Vector3.ZERO


# Local (bank) space, so a test can see the flame is inside the chamber rather than in the head or the crankcase.
func chamber_local(i: int) -> Dictionary:
	if i < 0 or i >= _chambers.size():
		return {}
	var c: Dictionary = _chambers[i]
	var piston: Node3D = c.piston
	var crown: float = float(c.roof)
	if piston != null:
		crown = piston.position.y + float(c.crown)
	return {"crown": crown, "roof": float(c.roof), "bore": float(c.bore)}


func flame_local(i: int) -> Dictionary:
	if i < 0 or i >= _flames.size():
		return {}
	var f := _flames[i]
	return {"bottom": f.position.y - f.scale.y * 0.5, "top": f.position.y + f.scale.y * 0.5, "radius": f.scale.x}


func chamber_plug(i: int) -> Vector3:
	if i < 0 or i >= _chambers.size():
		return Vector3.ZERO
	var c: Dictionary = _chambers[i]
	return c.bank.to_global(Vector3(c.x, c.roof, 0.0))


func combustion_light_energy(i: int) -> float:
	return _spark_lights[i].light_energy if i >= 0 and i < _spark_lights.size() and _spark_lights[i].visible else 0.0


func spark_visible(i: int) -> bool:
	return i >= 0 and i < _sparks.size() and _sparks[i].visible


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


static func _mat(c: Color, rough: float, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, alpha)
	m.roughness = rough
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func iron_material() -> StandardMaterial3D:
	return _mat(Color(0.2, 0.21, 0.23), 0.48)
