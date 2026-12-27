class_name Clutch
extends Node3D

# Visual clutch pack on the end of the gearbox mainshaft, just outboard of the primary driven gear. Its state follows
# EngineSim.clutch_engage: 1 = springs pressing the plates together, 0 = lever pulled, pressure plate lifted.
#
# From the gear outwards: the basket's back web (bolted to the primary driven gear through a boss) and its fingers; the pack,
# friction plates (cork) tabbed into the basket slots alternating with steel plates splined onto the inner hub, which a washer and
# a lock nut hold on the mainshaft. Two layouts, both from parts drawings (docs/clutch_references.md):
#   outer plate  the pressure plate closes the pack from outside, coil springs on posts standing on the hub press it in, and the
#                release moves it outward (MC51, Ninja 300, H2R, MT-07)
#   inner plate  the pressure plate lies behind the pack and its posts pass through the hub to a lifter plate; the springs push the
#                lifter plate out, and the release pushes it inward (cover_push: MC14, K45)
# What moves the plate, from the bearing at its centre to the cable or hose, is clutch_release.gd.
# The basket turns with the primary gear and the hub with the mainshaft, so the two spin apart while the clutch slips.
#
# Sizes come from the simulator where it has them: the friction faces' mean radius and the number of friction plates are
# EngineSim's CLUTCH_MEAN_R and CLUTCH_FACES, so the picture and the torque capacity describe the same clutch. The rest
# (basket, hub, thicknesses, springs) are estimates, not measured parts.
#
# Reference images and figures this follows (looked up 2026-11-15): the labelled basket, friction plates, steel plates and inner hub
# at https://motorcycleninja.com/wp-content/uploads/2023/05/Multi-plates-Clutch-Assembly.jpg (a deep slotted drum with the driven gear
# behind it; friction plates with lugs on the outside, steel plates toothed on the inside), the Motorcyclist note on clutch anatomy
# https://motorcyclistonline.com/motorcycle-clutches-friction-factor-mc-garage-tech, and bolt heads on the springs around a central
# release cup on the pressure plate (many photos of an assembled clutch). Steel plate thickness 1.6 mm is the TRW steel plate set for
# Yamaha models, https://alphatechnik.com/trw-lucas-steel-plate-set-for-various-yamaha-models/21-mes401-8, which also lists 134 mm outer
# and 100 mm inner diameter: about 1.6 times this drawing's size, because the simulator's CLUTCH_MEAN_R is an estimate.
#
# The assembly is built along an "outward" axis u (u grows away from the gear) and mapped to X by _out, which is +1 when the clutch
# is on the +X side of the bike and -1 on the -X side, so the springs always face outboard and the basket back always faces the gear.

const EngineR1M = preload("res://scripts/model/engine/engine_r1m.gd")
const SideCover = preload("res://scripts/model/engine/side_cover.gd")
const Release = preload("res://scripts/model/bike/clutch_release.gd")
const Revolved = preload("res://scripts/model/parts/revolved_mesh.gd")
const BASKET_RADIUS := 0.5 # scene units, outer radius of the basket's back web
const FRICTION_PLATES := int(EngineSim.CLUTCH_FACES * 0.5) # two friction faces per plate, as the simulator counts them
const FACE_HALF_WIDTH := 0.08 # radial half width of the friction faces; mean radius is the simulator's
const LIFT := 0.02 # illustrative axial travel; not a measured factory value
const FINGERS := 12 # basket wall segments, the slots between them hold the friction plate lugs
const LUG_WIDTH := 0.07 # tangential width of a friction plate lug
const SLOT_WIDTH := 0.09 # tangential width of a basket slot: the lug with a little play
const PACK_PITCH := 0.034 # one friction plate and one steel plate, axially
const FRICTION_THICKNESS := 0.018
const STEEL_THICKNESS := 0.016 # 1.6 mm, see the header
const BACK_WEB_U := -0.075 # basket back web centre
const FIRST_PLATE_U := -0.02 # first friction plate centre
const HUB_RADIUS := 0.25
const HUB_START_U := -0.04
const HUB_END_U := 0.14
const HUB_WALL := 0.04 # the hub is a cup: this wall round a web that stands on the mainshaft
const HUB_WEB_U := 0.02 # outer face of that web
const JOURNAL_RADIUS := 0.11 # mainshaft at the clutch: 21.98 mm on the MC14 (service manual, section 10)
const INNER_PLATE_SHIFT := 0.03 # how far the pack moves out to make room for an inner pressure plate
const SPLINES := 24
const ROLLERS := 24 # needle rollers in the basket bearing, estimate
const CAGE_RING := 0.015 # end rings of the roller cage, estimate
const PLATE_U := 0.165 # pressure plate centre, engaged: just past the last steel plate
const PLATE_THICKNESS := 0.04
const POST_RADIUS := 0.17 # spring circle
const POST_CAP_U := 0.295 # centre of the cap on each post; the spring's fixed end is the cap's underside
const POST_CAP_THICKNESS := 0.02
const COVER_MARGIN := 0.07 # cover wall outside the basket
const CRANK_COVER := 0.535 # radius of the separate round cover on the crank end of a stacked gearbox: 107 mm across on a 2015 YZF-R1
const COIL_LENGTH := 0.1 # length of the shared coil mesh along its axis, scale 1

var _basket: Node3D # turns with the primary gear
var _inner: Node3D # turns with the gearbox input shaft
var _cage: Node3D # needle cage and rollers; null where no bearing size is sourced
var _cage_share := 0.5
var _pressure: Node3D # slides along the shaft
var _springs: Array[MeshInstance3D] = []
var _release_rod: Node3D
var _release: Release
var _cover: MeshInstance3D
var _casting: Array[StandardMaterial3D] = [] # cover and release housing, see-through in the inspection view
var _out := 1.0
var _traced_cover := false
var _plate_dir := 1.0 # which way the pressure plate leaves the pack: +1 outward, -1 toward the gear
var _spring_fixed := 0.0 # u of the spring end that stays put
var _spring_seat := 0.0 # u of the end that moves with the plate, engaged


# The release this bike is drawn with. A hydraulic link always works through the mainshaft, and so does a clutch mirrored to the +X
# side, where no clutch cover is drawn to carry a lever shaft.
static func release_kind(spec: EngineSpec, primary_x: float) -> String:
	if spec.clutch_release_model == "automatic":
		return "automatic"
	if spec.clutch_link_model == "clutch_hydraulic":
		return "shaft_slave"
	if primary_x >= 0.0 and spec.clutch_release_model.begins_with("cover"):
		return "shaft_arm"
	return spec.clutch_release_model


# centre: the crank centre, from EngineModel. The pack sits on the end of the gearbox mainshaft, just outboard of the
# primary gear at primary_x.
func build(centre: Vector3, spec: EngineSpec, primary_x: float) -> void:
	for c in get_children():
		c.queue_free()
	_springs.clear()
	_casting.clear()
	_release = null
	_cage = null
	_out = 1.0 if primary_x >= 0.0 else -1.0
	_traced_cover = GearboxModel.stacked(spec) and _out < 0.0 # shortcut: the R1M is the only stacked gearbox, ask for the preset when a second one comes
	var steel := Materials.steel()
	var dark := Materials.named("dark")
	var cork := Materials.cork()
	var alu := Materials.alu()
	var kind := release_kind(spec, primary_x)
	var inner_plate := kind == "cover_push"
	var shift := INNER_PLATE_SHIFT if inner_plate else 0.0
	_plate_dir = -1.0 if inner_plate else 1.0

	var main := GearboxModel.mainshaft_position(centre, spec)
	position = Vector3(primary_x + _out * 0.15, main.y, main.z)
	_basket = Node3D.new()
	_basket.name = "ClutchBasket"
	add_child(_basket)
	_inner = Node3D.new()
	_inner.name = "ClutchInner"
	add_child(_inner)

	# basket: back web, the boss to the primary driven gear, and the fingers round the pack
	var gear_x := primary_x - GearboxModel.GEAR_WIDTH * 0.5 - position.x # the gear's centre, in this node's X
	var boss_radius := GearboxModel.clutch_boss_radius(spec)
	var hub_start := 0.004 if inner_plate else HUB_START_U
	var bearing_start := INF
	var washer_start := INF # where the guide ends and the shaft steps down to the washer's bore
	if boss_radius > 0.0:
		var thickness: float = spec.clutch_washer_mm[2] * Units.MM_TO_SCENE
		hub_start = maxf(hub_start, BACK_WEB_U + 0.0175 + thickness) # the washer fits between the basket and the hub
		washer_start = hub_start - thickness
		# The bearing is wider than the shaft stub drawn without one: move the pack out so it reaches no further into the
		# crankcase than that stub did.
		var stub := -0.15 - _out * GearboxModel.GEAR_WIDTH * 0.5 - GearboxModel.GEAR_WIDTH * 0.5 - 0.03
		var shift_out := maxf(0.0, stub - (washer_start - spec.clutch_bearing_mm[2] * Units.MM_TO_SCENE))
		position.x += _out * shift_out
		gear_x -= _out * shift_out
		bearing_start = _build_needle_bearing(spec, boss_radius, out_u(gear_x), washer_start, steel, dark)
	else: # no sourced bearing size for this bike: a solid boss
		_add_disc(_basket, BASKET_RADIUS + 0.01, 0.035, dark, _out * BACK_WEB_U)
		var back_x: float = _out * BACK_WEB_U
		var boss := _add_disc(_basket, 0.145, absf(gear_x - back_x) + 0.035, steel, (gear_x + back_x) * 0.5)
		boss.name = "PrimaryDriveBoss"
	var finger_start := BACK_WEB_U + 0.0175
	var finger_end := PLATE_U + PLATE_THICKNESS * 0.5 + 0.015 # the fingers reach just past the pressure plate
	for i in FINGERS:
		var angle := TAU * i / FINGERS
		var finger := MeshInstance3D.new()
		var shape := BoxMesh.new()
		shape.size = Vector3(finger_end - finger_start, 0.05, TAU * 0.485 / FINGERS - SLOT_WIDTH)
		finger.mesh = shape
		finger.material_override = dark
		finger.position = Vector3(_out * (finger_start + finger_end) * 0.5, cos(angle) * 0.485, sin(angle) * 0.485)
		finger.rotation.x = angle
		_basket.add_child(finger)

	# inner hub: a cup, with its splines, on the mainshaft's journal, held by a washer and the lock nut
	var hub_end := HUB_END_U + shift
	var web_u := HUB_WEB_U + shift
	var hub_length := hub_end - hub_start
	_add_disc(_inner, HUB_RADIUS, web_u - hub_start, steel, _out * (hub_start + web_u) * 0.5).name = "HubWeb"
	_add_mesh(_inner, _ring_mesh(HUB_RADIUS, HUB_RADIUS - HUB_WALL, hub_length), steel, _out * (hub_start + hub_end) * 0.5, "HubWall")
	var journal_u := minf(out_u(gear_x) - GearboxModel.GEAR_WIDTH * 0.5 - 0.03, bearing_start)
	var journal_end := minf(web_u, washer_start)
	_add_disc(_inner, JOURNAL_RADIUS, journal_end - journal_u, steel, _out * (journal_u + journal_end) * 0.5).name = "MainshaftJournal"
	if journal_end < web_u:
		_add_disc(_inner, spec.clutch_washer_mm[0] * 0.5 * Units.MM_TO_SCENE, web_u - journal_end, steel,
			_out * (journal_end + web_u) * 0.5).name = "MainshaftStep"
	_add_disc(_inner, 0.065, 0.095, steel, _out * (web_u + 0.0475)).name = "MainshaftThread"
	_add_disc(_inner, 0.125, 0.012, steel, _out * (web_u + 0.006)).name = "LockWasher"
	var nut := _add_disc(_inner, 0.118, 0.055, steel, _out * (web_u + 0.0395))
	nut.name = "LockNut"
	(nut.mesh as CylinderMesh).radial_segments = 6
	for i in SPLINES:
		var angle := TAU * (i + 0.5) / SPLINES
		var spline := MeshInstance3D.new()
		var spline_shape := BoxMesh.new()
		spline_shape.size = Vector3(hub_length, 0.012, 0.02)
		spline.mesh = spline_shape
		spline.material_override = steel
		spline.position = Vector3(_out * (hub_start + hub_end) * 0.5, cos(angle) * (HUB_RADIUS + 0.006), sin(angle) * (HUB_RADIUS + 0.006))
		spline.rotation.x = angle
		_inner.add_child(spline)

	# the pack: friction plates (basket) alternate with steel plates (hub). The friction faces are centred on the simulator's mean radius.
	var mean_radius := EngineSim.CLUTCH_MEAN_R * Units.M_TO_SCENE
	var friction_out := mean_radius + FACE_HALF_WIDTH
	var friction_in := mean_radius - FACE_HALF_WIDTH
	var friction_ring := _ring_mesh(friction_out, friction_in, FRICTION_THICKNESS)
	var steel_ring := _ring_mesh(friction_out - 0.03, HUB_RADIUS + 0.004, STEEL_THICKNESS) # the hub splines (to HUB_RADIUS + 0.012) drive it
	for i in FRICTION_PLATES:
		var u := FIRST_PLATE_U + shift + i * PACK_PITCH
		_add_mesh(_basket, friction_ring, cork, _out * u, "FrictionPlate%d" % (i + 1))
		for k in FINGERS: # a tab in every slot between two fingers
			var tab_angle := TAU * (k + 0.5) / FINGERS
			var tab := MeshInstance3D.new()
			var tab_shape := BoxMesh.new()
			tab_shape.size = Vector3(FRICTION_THICKNESS, 0.06, LUG_WIDTH) # out into the slot, or the fingers cannot drive it
			tab.mesh = tab_shape
			tab.material_override = cork
			tab.position = Vector3(_out * u, cos(tab_angle) * (friction_out + 0.027), sin(tab_angle) * (friction_out + 0.027))
			tab.rotation.x = tab_angle
			_basket.add_child(tab)
		_add_mesh(_inner, steel_ring, steel, _out * (u + PACK_PITCH * 0.5), "SteelPlate%d" % (i + 1))

	_pressure = Node3D.new()
	_pressure.name = "PressurePlate"
	_inner.add_child(_pressure)
	var count := spec.clutch_spring_count
	var bearing_u: float
	if inner_plate:
		bearing_u = _build_inner_plate(count, web_u, friction_out, steel, alu)
	elif kind == "cover_ramp":
		bearing_u = _build_diaphragm_plate(web_u, friction_out, steel, alu)
	else:
		bearing_u = _build_outer_plate(count, web_u, friction_out, steel, alu)
	_seat_springs(0.0)

	_build_cover(centre, spec, primary_x)
	_release_rod = null
	if kind != "automatic":
		_build_release(centre, spec, primary_x, kind, bearing_u)
	set_cover_assembled(true)
	update(0.0, 1.0)


# The basket rides the mainshaft on a guide sleeve and caged needle rollers, with a thrust washer before the hub
# (Honda parts book E-8). Sizes: spec.clutch_bearing_mm and clutch_washer_mm. Returns the u where the guide starts.
func _build_needle_bearing(spec: EngineSpec, boss_radius: float, gear_u: float, end: float, steel: Material, dark: Material) -> float:
	var inner: float = spec.clutch_bearing_mm[0] * 0.5 * Units.MM_TO_SCENE
	var outer: float = spec.clutch_bearing_mm[1] * 0.5 * Units.MM_TO_SCENE
	var width: float = spec.clutch_bearing_mm[2] * Units.MM_TO_SCENE
	var start := end - width
	_add_mesh(_basket, _ring_mesh(BASKET_RADIUS + 0.01, boss_radius, 0.035), dark, _out * BACK_WEB_U, "BasketWeb")
	var from := minf(start, gear_u - GearboxModel.GEAR_WIDTH * 0.5)
	_add_mesh(_basket, _ring_mesh(boss_radius, outer, end - from), steel, _out * (from + end) * 0.5, "PrimaryDriveBoss")
	_add_mesh(_inner, _ring_mesh(inner, JOURNAL_RADIUS, width), steel, _out * (start + end) * 0.5, "ClutchOuterGuide")
	var thickness: float = spec.clutch_washer_mm[2] * Units.MM_TO_SCENE
	_add_mesh(_inner, _ring_mesh(spec.clutch_washer_mm[1] * 0.5 * Units.MM_TO_SCENE, spec.clutch_washer_mm[0] * 0.5 * Units.MM_TO_SCENE,
		thickness), steel, _out * (end + thickness * 0.5), "ThrustWasher")

	_cage = Node3D.new()
	_cage.name = "ClutchBearing"
	add_child(_cage)
	_cage_share = outer / (inner + outer)
	var roller := (outer - inner) * 0.5 # radius: the rollers fill the gap and ride on the guide and the boss bore
	var pitch := inner + roller
	var ring := _ring_mesh(pitch + roller * 0.5, pitch - roller * 0.5, CAGE_RING)
	_add_mesh(_cage, ring, dark, _out * (start + CAGE_RING * 0.5), "CageRingInner")
	_add_mesh(_cage, ring, dark, _out * (end - CAGE_RING * 0.5), "CageRingOuter")
	for i in ROLLERS:
		var angle := TAU * i / ROLLERS
		_add_disc(_cage, roller, width - CAGE_RING * 2.0, steel, _out * (start + end) * 0.5,
			Vector3(0.0, cos(angle), sin(angle)) * pitch).name = "Roller%d" % (i + 1)
	return start


# The usual motorcycle pack: springs on hub posts press the outer plate in. Returns the u of the bearing face the rod works on.
func _build_outer_plate(count: int, web_u: float, friction_out: float, steel: Material, alu: Material) -> float:
	_add_mesh(_pressure, _ring_mesh(friction_out + 0.01, 0.1, PLATE_THICKNESS), alu, _out * PLATE_U, "PlateBody")
	_spring_fixed = POST_CAP_U - POST_CAP_THICKNESS * 0.5
	_spring_seat = PLATE_U + PLATE_THICKNESS * 0.5 + 0.012
	for k in count:
		var at := _post_at(k, count)
		_add_disc(_pressure, 0.045, 0.012, steel, _out * (_spring_seat - 0.006), at)
		_add_post(k, web_u, POST_CAP_U + POST_CAP_THICKNESS * 0.5, at, _inner, steel)
		var cap := _add_disc(_inner, 0.04, POST_CAP_THICKNESS, steel, _out * POST_CAP_U, at)
		cap.name = "PostCap%d" % (k + 1)
		(cap.mesh as CylinderMesh).radial_segments = 6
	_add_springs(count, alu)
	return _add_bearing(PLATE_U)


# Honda MC14 and K45: the plate behind the pack, posts through the hub web, lifter plate and its bearing outside the springs.
# The hub's own flange closes the pack.
func _build_inner_plate(count: int, web_u: float, friction_out: float, steel: Material, alu: Material) -> float:
	const LIFTER_U := 0.265
	_add_mesh(_pressure, _ring_mesh(friction_out + 0.01, JOURNAL_RADIUS + 0.005, 0.026), alu, _out * -0.012, "PlateBody")
	_add_mesh(_inner, _ring_mesh(friction_out, HUB_RADIUS - HUB_WALL, 0.02), steel, _out * (HUB_END_U + INNER_PLATE_SHIFT + 0.010), "HubFlange")
	# a rounded triangle or square with a corner at every post, as drawn in the K45 and MC14 parts pages
	var corner := func(v: Vector3) -> Vector3:
		var r := Vector2(v.x, v.z).length()
		if r < 0.12:
			return v
		var a := atan2(v.z, v.x)
		return Vector3(v.x, 0, v.z) * lerpf(0.76, 1.0, 0.5 + 0.5 * cos(a * count)) + Vector3(0, v.y, 0)
	var section := PackedVector2Array([Vector2(0.1, -0.01), Vector2(0.225, -0.01), Vector2(0.225, 0.01), Vector2(0.1, 0.01), Vector2(0.1, -0.01)])
	# the ring's own x axis points along +Y once it is turned onto the shaft, which is where post 0 stands
	_add_mesh(_pressure, Revolved.build(section, 0.0, TAU, 48, corner), alu, _out * LIFTER_U, "LifterPlate")
	_spring_fixed = web_u
	_spring_seat = LIFTER_U - 0.01
	for k in count:
		var at := _post_at(k, count)
		_add_post(k, -0.01, LIFTER_U, at, _pressure, steel)
		var head := _add_disc(_pressure, 0.04, 0.022, steel, _out * (LIFTER_U + 0.021), at)
		head.name = "PostCap%d" % (k + 1)
		(head.mesh as CylinderMesh).radial_segments = 6
	_add_springs(count, alu)
	return _add_bearing(LIFTER_U)


# Sportster XL: hub pillars pass through the pressure plate and carry a snap ring, and a diaphragm spring between that ring and the
# plate closes the pack. It flattens as the plate is drawn out.
func _build_diaphragm_plate(web_u: float, friction_out: float, steel: Material, alu: Material) -> float:
	const RING_U := 0.24
	const PILLARS := 6
	_add_mesh(_pressure, _ring_mesh(friction_out + 0.01, 0.1, PLATE_THICKNESS), alu, _out * PLATE_U, "PlateBody")
	for k in PILLARS:
		_add_post(k, web_u, RING_U + 0.012, _post_at(k, PILLARS), _inner, steel)
		_add_disc(_inner, 0.03, 0.012, steel, _out * (RING_U + 0.006), _post_at(k, PILLARS)).name = "PostCap%d" % (k + 1)
	_add_mesh(_inner, _ring_mesh(0.195, 0.145, 0.012), steel, _out * (RING_U + 0.006), "SnapRing")
	_spring_fixed = RING_U
	_spring_seat = PLATE_U + PLATE_THICKNESS * 0.5
	# a cone from the plate (outer edge) up to the snap ring (inner edge); its length along the shaft is COIL_LENGTH like the coils',
	# so _seat_springs scales both the same way. The slots between its fingers are not drawn.
	var h := COIL_LENGTH * 0.5
	var cone := PackedVector2Array([Vector2(0.15, h - 0.016), Vector2(0.33, -h), Vector2(0.33, -h + 0.016), Vector2(0.15, h), Vector2(0.15, h - 0.016)])
	if _out > 0.0:
		for i in cone.size():
			cone[i].y = -cone[i].y
		cone.reverse()
	var disc := MeshInstance3D.new()
	disc.name = "DiaphragmSpring"
	disc.mesh = _turned_onto_x(Revolved.build(cone))
	disc.material_override = steel
	_inner.add_child(disc)
	_springs.append(disc)
	return _add_bearing(PLATE_U)


func _post_at(k: int, count: int) -> Vector3:
	var a := TAU * k / count
	return Vector3(0.0, cos(a) * POST_RADIUS, sin(a) * POST_RADIUS)


func _add_post(k: int, from_u: float, to_u: float, at: Vector3, parent: Node3D, steel: Material) -> void:
	_add_disc(parent, 0.02, to_u - from_u, steel, _out * (from_u + to_u) * 0.5, at).name = "Post%d" % (k + 1)


# Shared helical mesh keeps all the visible coils in one reusable resource.
func _add_springs(count: int, mat: Material) -> void:
	var coil_mesh := _coil_mesh()
	for k in count:
		var spring := MeshInstance3D.new()
		spring.name = "Spring%d" % (k + 1)
		spring.mesh = coil_mesh
		spring.material_override = mat
		spring.position = _post_at(k, count)
		_inner.add_child(spring)
		_springs.append(spring)


# The ball bearing in the plate's bore, which lets the rod stand still while the plate turns. Returns the u of its face on the
# side the release pushes or pulls: the inner face, or for an inner plate the outer one.
func _add_bearing(plate_u: float) -> float:
	const WIDTH := 0.05
	var steel := Materials.steel()
	for race in [["ReleaseBearing", 0.1, 0.083], ["ReleaseBearingInner", 0.056, 0.028]]:
		_add_mesh(_pressure, _ring_mesh(race[1], race[2], WIDTH, 24), Materials.named("dark"), _out * plate_u, race[0])
	var ball := SphereMesh.new()
	ball.radius = 0.0145
	ball.height = 0.029
	ball.radial_segments = 10
	ball.rings = 5
	for i in 8:
		var a := TAU * i / 8.0
		_add_mesh(_pressure, ball, steel, _out * plate_u, "ReleaseBall%d" % i).position += Vector3(0, cos(a), sin(a)) * 0.0695
	return plate_u - _plate_dir * WIDTH * 0.5


func _build_release(centre: Vector3, spec: EngineSpec, primary_x: float, kind: String, bearing_u: float) -> void:
	var side := -_out
	var bearings := GearboxModel.bearing_xs(spec)
	var span := GearboxModel.mainshaft_span(spec, primary_x)
	var case_x := bearings.y + GearboxModel.BEARING_LENGTH * 0.5 if side > 0.0 else bearings.x - GearboxModel.BEARING_LENGTH * 0.5
	var far := {
		"face": case_x - position.x,
		"shaft_end": (span.y if side > 0.0 else span.x) - position.x,
		"top": maxf(GearboxModel.main_tip_radius(spec), GearboxModel.counter_tip_radius(spec)) + GearboxModel.CASE_GAP + GearboxModel.CASE_WALL,
	}
	var cover := {}
	if _cover != null:
		var plate_u := POST_CAP_U + 0.08
		cover = {"depth": plate_u + float(_cover.get_meta("release_height")), "face": plate_u + SideCover.FACE_STEP,
			"wall": EngineR1M.release_wall(_mainshaft_mm(centre)) if _traced_cover else SideCover.outline(Vector2.ZERO, _cover_radius(spec), Vector2.ZERO, 0.0, COVER_MARGIN) if GearboxModel.stacked(spec)
				else SideCover.outline(Vector2.ZERO, BASKET_RADIUS + 0.01, Vector2(centre.y - position.y, centre.z - position.z), _crank_gear_radius(spec), COVER_MARGIN)}
	var casting := Materials.alu().duplicate() as StandardMaterial3D
	if spec.casting_profile == "ribbed_primary":
		casting.albedo_color = SideCover.GRAPHITE
	_casting.append(casting)
	_release = Release.new()
	_release.name = "ClutchRelease"
	add_child(_release)
	if _traced_cover:
		_release.basis = EngineR1M.release_basis()
	_release.build(kind, -_out if _traced_cover else _out, bearing_u, LIFT, _plate_dir, cover, far, casting)
	_release_rod = _release.rod


func _crank_gear_radius(spec: EngineSpec) -> float:
	return (GearboxModel.primary_teeth(spec).x * 0.5 + 1.0) * GearboxModel.primary_module(spec)


# Under the cover's margin. A stacked gearbox's cover is one round drum the size of the driven gear; the others taper in to the basket.
func _cover_radius(spec: EngineSpec) -> float:
	if GearboxModel.stacked(spec):
		return (GearboxModel.primary_teeth(spec).y * 0.5 + 1.0) * GearboxModel.primary_module(spec) + 0.03 - COVER_MARGIN
	return BASKET_RADIUS + 0.01


# u of an x in this node.
func out_u(x: float) -> float:
	return _out * x


# The clutch cover: one shell over the crank's primary drive gear and the clutch, standing on the crankcase end face. It is only built when
# the clutch is on the -X side; on the +X side the alternator cover already stands there, and the two would overlap.
# shortcut: illustrative outline (hull of the two circles plus a margin), not a measured casting.
func _build_cover(centre: Vector3, spec: EngineSpec, primary_x: float) -> void:
	_cover = null
	if _out > 0.0:
		return
	var bore := spec.bore_mm * Units.MM_TO_SCENE
	var end_face := primary_x + maxf(0.2, bore * 0.25 + 0.03) - bore * 0.25 # the case end face, which the primary gear stands off from
	var module := GearboxModel.primary_module(spec)
	var teeth := GearboxModel.primary_teeth(spec)
	var crank_gear := _crank_gear_radius(spec)
	var driven_tip := teeth.y * module * 0.5 + module
	var gear_face := primary_x - position.x + _out * (GearboxModel.GEAR_WIDTH + 0.025)
	var material := Materials.alu().duplicate() as StandardMaterial3D
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var stacked := GearboxModel.stacked(spec)
	if _traced_cover:
		_build_traced_cover(centre, spec, end_face, gear_face, crank_gear, driven_tip, material)
		return
	_cover = SideCover.build(Vector2.ZERO, _cover_radius(spec),
		Vector2(centre.y - position.y, centre.z - position.z), crank_gear,
		end_face - position.x, _out * (POST_CAP_U + 0.08), COVER_MARGIN, 0.03, material, driven_tip, gear_face, spec.casting_profile == "ribbed_primary", stacked)
	_cover.name = "ClutchCover"
	add_child(_cover)
	_casting.append(_cover.material_override as StandardMaterial3D)
	if stacked:
		var crank := Vector2(centre.y - position.y, centre.z - position.z)
		var radius := CRANK_COVER - COVER_MARGIN
		var end := SideCover.build(crank, radius, crank, radius, gear_face + _out * 0.02, gear_face + _out * 0.14, COVER_MARGIN, 0.03, material)
		end.name = "CrankEndCover"
		add_child(end)
		_casting.append(end.material_override as StandardMaterial3D)


# The 2015 YZF-R1's clutch and crank end covers, traced from a side photograph.
func _build_traced_cover(centre: Vector3, spec: EngineSpec, end_face: float, gear_face: float, crank_gear: float, driven_tip: float, material: StandardMaterial3D) -> void:
	var main := _mainshaft_mm(centre)
	var base := SideCover.outline(Vector2.ZERO, _cover_radius(spec), Vector2(centre.y - position.y, centre.z - position.z), crank_gear, COVER_MARGIN)
	var gear_u := out_u(gear_face)
	var top_u := POST_CAP_U + 0.08
	var crank_u := gear_u + 0.19 # over the drawn crank's end
	_cover = _add_casting("ClutchCover", EngineR1M.clutch_cover(main, base, out_u(end_face - position.x), gear_u, top_u, (driven_tip + 0.03) / Units.MM_TO_SCENE), material)
	_cover.set_meta("release_height", 0.02)
	_add_casting("CrankEndCover", EngineR1M.crank_end_cover(main, gear_u, crank_u), material)
	var fittings := Node3D.new()
	fittings.name = "CoverFittings"
	add_child(fittings)
	EngineR1M.clutch_cover_fittings(fittings, main, gear_u, top_u, crank_u, material)
	_casting.append(material)


func _add_casting(label: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = material
	add_child(node)
	return node


# The mainshaft from the crank: millimetres ahead and up.
func _mainshaft_mm(centre: Vector3) -> Vector2:
	return Vector2(position.z - centre.z, position.y - centre.y) / Units.MM_TO_SCENE


# Assembled: the cover is opaque. Inspection: it turns see-through so the clutch and primary drive show, as the engine's own covers do.
func set_cover_assembled(assembled: bool) -> void:
	for material in _casting:
		material.albedo_color.a = 1.0 if assembled else 0.2
		material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if assembled else BaseMaterial3D.TRANSPARENCY_ALPHA


# Where the cable's sheath or the hose ends at the clutch, and the way it leaves. No line for an automatic clutch.
func has_control() -> bool:
	return _release != null


func release_model() -> String:
	return _release.kind if _release != null else "automatic"


func control_position() -> Vector3:
	return _release.to_global(_release.anchor)


func control_direction() -> Vector3:
	return _release.global_basis * _release.anchor_dir


# crank_deg: 0..720 crank angle. engage: 0..1 from EngineSim.clutch_engage.
func update(crank_deg: float, engage: float, input_deg := NAN) -> void:
	if _basket == null:
		return
	var basket_angle := deg_to_rad(crank_deg)
	var input_angle := deg_to_rad(input_deg if is_finite(input_deg) else crank_deg)
	if _cage != null: # rolling without slip on the guide (hub side) and the boss bore (basket side)
		_cage.rotation.x = fposmod(_cage.rotation.x + lerpf(wrapf(input_angle - _inner.rotation.x, -PI, PI),
			wrapf(basket_angle - _basket.rotation.x, -PI, PI), _cage_share), TAU)
	_basket.rotation.x = basket_angle
	_inner.rotation.x = input_angle
	var pull := 1.0 - clampf(engage, 0.0, 1.0)
	_pressure.position.x = _out * _plate_dir * LIFT * pull
	_seat_springs(LIFT * pull)
	if _release != null:
		_release.update(pull)


# Each spring runs from its fixed end to the seat that moves with the plate; its length follows.
func _seat_springs(lift: float) -> void:
	var seat := _spring_seat + _plate_dir * lift
	for spring in _springs:
		spring.scale.x = absf(_spring_fixed - seat) / COIL_LENGTH
		spring.position.x = _out * (_spring_fixed + seat) * 0.5


func _add_disc(parent: Node3D, radius: float, width: float, mat: Material, x: float, offset := Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = width
	mesh.radial_segments = 24
	var disc := MeshInstance3D.new()
	disc.mesh = mesh
	disc.material_override = mat
	disc.position = Vector3(x, offset.y, offset.z)
	disc.rotation.z = PI / 2.0
	parent.add_child(disc)
	return disc


func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, x: float, label: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = mat
	node.position = Vector3(x, 0.0, 0.0)
	node.rotation.z = PI / 2.0 # the ring's axis is Y; along X
	parent.add_child(node)
	return node


# A flat ring with its axis along Y: outer and inner wall and both faces, written with both windings so it shows from any side.
static func _ring_mesh(r_out: float, r_in: float, width: float, segments := 40) -> ArrayMesh:
	return Revolved.ring(r_out, r_in, width, 0.0, TAU, segments)


# A mesh revolved round Y, laid along X, for a part that is scaled along the shaft.
static func _turned_onto_x(mesh: ArrayMesh) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.append_from(mesh, 0, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO))
	return surface.commit()


static func _coil_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var turns := 4.0
	var segments := 48
	var sides := 6
	for i in segments:
		for j in sides:
			for pair in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i, j + 1), Vector2i(i, j + 1), Vector2i(i + 1, j), Vector2i(i + 1, j + 1)]:
				var phase := TAU * turns * float(pair.x) / segments
				var around := TAU * float(pair.y) / sides
				var ring := 0.03 + 0.006 * cos(around)
				surface.add_vertex(Vector3(-0.05 + 0.1 * float(pair.x) / segments + 0.006 * sin(around), ring * cos(phase), ring * sin(phase)))
	surface.generate_normals()
	return surface.commit()


static func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m
