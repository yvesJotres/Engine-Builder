class_name Clutch
extends Node3D

# Visual clutch pack on the end of the gearbox mainshaft, just outboard of the primary driven gear. Its state follows
# EngineSim.clutch_engage: 1 = springs pressing the plates together, 0 = lever pulled, pressure plate lifted.
#
# From the gear outwards: the basket's back web (bolted to the primary driven gear through a boss) and its eight fingers; the
# pack, friction plates (cork) tabbed into the basket slots alternating with steel plates splined onto the inner hub; the pressure
# plate with a seat for every spring and the release bearing at its centre; six coil springs, each on a post that stands on the hub
# and ends in a cap. Pulling the lever pushes the plate outward, against the springs, through the rod in the mainshaft.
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

const SideCover = preload("res://scripts/model/engine/side_cover.gd")
const BASKET_RADIUS := 0.5 # scene units, outer radius of the basket's back web
const FRICTION_PLATES := int(EngineSim.CLUTCH_FACES * 0.5) # two friction faces per plate, as the simulator counts them
const FACE_HALF_WIDTH := 0.08 # radial half width of the friction faces; mean radius is the simulator's
const SPRING_COUNT := 6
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
const HUB_END_U := 0.155
const SPLINES := 24
const PLATE_U := 0.165 # pressure plate centre, engaged: just past the last steel plate
const PLATE_THICKNESS := 0.04
const POST_RADIUS := 0.17 # spring circle
const POST_CAP_U := 0.295 # centre of the cap on each post; the spring's fixed end is the cap's underside
const POST_CAP_THICKNESS := 0.02
const COIL_LENGTH := 0.1 # length of the shared coil mesh along its axis, scale 1

var _basket: Node3D # turns with the primary gear
var _inner: Node3D # turns with the gearbox input shaft
var _pressure: Node3D # slides along the shaft
var _springs: Array[MeshInstance3D] = []
var _release_rod: Node3D
var _cover: MeshInstance3D
var _out := 1.0


# centre: the crank centre, from EngineModel. The pack sits on the end of the gearbox mainshaft, just outboard of the
# primary gear at primary_x.
func build(centre: Vector3, spec: EngineSpec, primary_x: float) -> void:
	for c in get_children():
		c.queue_free()
	_springs.clear()
	_out = 1.0 if primary_x >= 0.0 else -1.0
	var steel := Materials.steel()
	var dark := Materials.named("dark")
	var cork := Materials.cork()
	var alu := Materials.alu()

	var main := GearboxModel.mainshaft_position(centre, spec)
	position = Vector3(primary_x + _out * 0.15, main.y, main.z)
	_basket = Node3D.new()
	_basket.name = "ClutchBasket"
	add_child(_basket)
	_inner = Node3D.new()
	_inner.name = "ClutchInner"
	add_child(_inner)

	# basket: back web, the boss to the primary driven gear, and the fingers round the pack
	_add_disc(_basket, BASKET_RADIUS + 0.01, 0.035, dark, _out * BACK_WEB_U)
	var gear_x := primary_x - GearboxModel.GEAR_WIDTH * 0.5 - position.x # the gear's centre, in this node's X
	var back_x: float = _out * BACK_WEB_U
	var boss := _add_disc(_basket, 0.12, absf(gear_x - back_x) + 0.035, steel, (gear_x + back_x) * 0.5)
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

	# inner hub: the body the steel plates are splined onto, with its splines
	var hub_length := HUB_END_U - HUB_START_U
	_add_disc(_inner, HUB_RADIUS, hub_length, steel, _out * (HUB_START_U + HUB_END_U) * 0.5)
	for i in SPLINES:
		var angle := TAU * (i + 0.5) / SPLINES
		var spline := MeshInstance3D.new()
		var spline_shape := BoxMesh.new()
		spline_shape.size = Vector3(hub_length, 0.012, 0.02)
		spline.mesh = spline_shape
		spline.material_override = steel
		spline.position = Vector3(_out * (HUB_START_U + HUB_END_U) * 0.5, cos(angle) * (HUB_RADIUS + 0.006), sin(angle) * (HUB_RADIUS + 0.006))
		spline.rotation.x = angle
		_inner.add_child(spline)

	# the pack: friction plates (basket) alternate with steel plates (hub). The friction faces are centred on the simulator's mean radius.
	var mean_radius := EngineSim.CLUTCH_MEAN_R * Units.M_TO_SCENE
	var friction_out := mean_radius + FACE_HALF_WIDTH
	var friction_in := mean_radius - FACE_HALF_WIDTH
	var friction_ring := _ring_mesh(friction_out, friction_in, FRICTION_THICKNESS)
	var steel_ring := _ring_mesh(friction_out - 0.03, HUB_RADIUS + 0.016, STEEL_THICKNESS)
	for i in FRICTION_PLATES:
		var u := FIRST_PLATE_U + i * PACK_PITCH
		_add_mesh(_basket, friction_ring, cork, _out * u, "FrictionPlate%d" % (i + 1))
		for k in FINGERS: # a tab in every slot between two fingers
			var tab_angle := TAU * (k + 0.5) / FINGERS
			var tab := MeshInstance3D.new()
			var tab_shape := BoxMesh.new()
			tab_shape.size = Vector3(FRICTION_THICKNESS, 0.03, LUG_WIDTH)
			tab.mesh = tab_shape
			tab.material_override = cork
			tab.position = Vector3(_out * u, cos(tab_angle) * (friction_out + 0.012), sin(tab_angle) * (friction_out + 0.012))
			tab.rotation.x = tab_angle
			_basket.add_child(tab)
		_add_mesh(_inner, steel_ring, steel, _out * (u + PACK_PITCH * 0.5), "SteelPlate%d" % (i + 1))

	# pressure plate with a seat under each spring, and the release bearing at its centre
	_pressure = Node3D.new()
	_pressure.name = "PressurePlate"
	_inner.add_child(_pressure)
	_add_mesh(_pressure, _ring_mesh(friction_out + 0.01, 0.1, PLATE_THICKNESS), alu, _out * PLATE_U, "PlateBody")
	for k in SPRING_COUNT:
		var a := TAU * k / SPRING_COUNT
		_add_disc(_pressure, 0.045, 0.012, steel, _out * (PLATE_U + PLATE_THICKNESS * 0.5 + 0.006), Vector3(0.0, cos(a) * POST_RADIUS, sin(a) * POST_RADIUS))

	# Shared helical mesh keeps all six visible coils in one reusable resource. Each spring stands on the plate seat and
	# ends at its post's cap, which does not move: a lifted plate shortens the spring from the plate end.
	var coil_mesh := _coil_mesh()
	var seat_u := PLATE_U + PLATE_THICKNESS * 0.5 + 0.012
	for k in SPRING_COUNT:
		var a := TAU * k / SPRING_COUNT
		var spring := MeshInstance3D.new()
		spring.name = "Spring%d" % (k + 1)
		spring.mesh = coil_mesh
		spring.material_override = alu
		spring.position = Vector3(0.0, cos(a) * POST_RADIUS, sin(a) * POST_RADIUS)
		_inner.add_child(spring)
		_springs.append(spring)
		# the post the spring rides on, from the hub face to its cap
		var post_start := HUB_END_U
		var post_end := POST_CAP_U + POST_CAP_THICKNESS * 0.5
		_add_disc(_inner, 0.02, post_end - post_start, steel, _out * (post_start + post_end) * 0.5, Vector3(0.0, cos(a) * POST_RADIUS, sin(a) * POST_RADIUS))
		var cap := _add_disc(_inner, 0.04, POST_CAP_THICKNESS, steel, _out * POST_CAP_U, Vector3(0.0, cos(a) * POST_RADIUS, sin(a) * POST_RADIUS))
		cap.name = "PostCap%d" % (k + 1)
	_seat_springs(seat_u, 0.0)

	# The release rod passes through the end of the mainshaft and ends in the bearing that pushes the plate. It moves with the plate.
	_release_rod = Node3D.new()
	_release_rod.name = "ReleaseRod"
	add_child(_release_rod)
	_add_disc(_release_rod, 0.04, 0.12, steel, _out * 0.14)
	var bearing := _add_disc(_release_rod, 0.085, 0.03, Materials.named("dark"), _out * (PLATE_U + PLATE_THICKNESS * 0.5 + 0.015))
	bearing.name = "ReleaseBearing"
	update(0.0, 1.0)
	_build_cover(centre, spec, primary_x)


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
	var crank_gear := GearboxModel.primary_teeth(spec).x * module * 0.5 + module
	var material := Materials.alu().duplicate() as StandardMaterial3D
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cover = SideCover.build(Vector2(0.0, 0.0), BASKET_RADIUS + 0.01, Vector2(centre.y - position.y, centre.z - position.z), crank_gear, end_face - position.x, _out * (POST_CAP_U + 0.08), 0.07, 0.03, material)
	_cover.name = "ClutchCover"
	add_child(_cover)
	set_cover_assembled(true)


# Assembled: the cover is opaque. Inspection: it turns see-through so the clutch and primary drive show, as the engine's own covers do.
func set_cover_assembled(assembled: bool) -> void:
	if _cover == null:
		return
	var material := _cover.material_override as StandardMaterial3D
	material.albedo_color.a = 1.0 if assembled else 0.2
	material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if assembled else BaseMaterial3D.TRANSPARENCY_ALPHA


# crank_deg: 0..720 crank angle. engage: 0..1 from EngineSim.clutch_engage.
func update(crank_deg: float, engage: float, input_deg := NAN) -> void:
	if _basket == null:
		return
	_basket.rotation.x = deg_to_rad(crank_deg)
	_inner.rotation.x = deg_to_rad(input_deg if is_finite(input_deg) else crank_deg)
	var lift := LIFT * (1.0 - clampf(engage, 0.0, 1.0))
	_pressure.position.x = _out * lift
	_seat_springs(PLATE_U + PLATE_THICKNESS * 0.5 + 0.012, lift)
	_release_rod.position.x = _out * lift


# Each spring runs from the plate seat (moved by lift) to the post cap's underside; its length follows.
func _seat_springs(seat_u: float, lift: float) -> void:
	var fixed_u := POST_CAP_U - POST_CAP_THICKNESS * 0.5
	var length := fixed_u - (seat_u + lift)
	for spring in _springs:
		spring.scale.x = length / COIL_LENGTH
		spring.position.x = _out * (fixed_u - 0.5 * COIL_LENGTH * spring.scale.x)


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
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := width * 0.5
	for i in segments:
		var a0 := TAU * float(i) / segments
		var a1 := TAU * float(i + 1) / segments
		var c0 := Vector2(cos(a0), sin(a0))
		var c1 := Vector2(cos(a1), sin(a1))
		var quads := [
			[Vector3(c0.x * r_out, h, c0.y * r_out), Vector3(c1.x * r_out, h, c1.y * r_out), Vector3(c1.x * r_out, -h, c1.y * r_out), Vector3(c0.x * r_out, -h, c0.y * r_out)],
			[Vector3(c0.x * r_in, h, c0.y * r_in), Vector3(c1.x * r_in, h, c1.y * r_in), Vector3(c1.x * r_in, -h, c1.y * r_in), Vector3(c0.x * r_in, -h, c0.y * r_in)],
			[Vector3(c0.x * r_out, h, c0.y * r_out), Vector3(c1.x * r_out, h, c1.y * r_out), Vector3(c1.x * r_in, h, c1.y * r_in), Vector3(c0.x * r_in, h, c0.y * r_in)],
			[Vector3(c0.x * r_out, -h, c0.y * r_out), Vector3(c1.x * r_out, -h, c1.y * r_out), Vector3(c1.x * r_in, -h, c1.y * r_in), Vector3(c0.x * r_in, -h, c0.y * r_in)],
		]
		for q in quads:
			for tri in [[0, 1, 2], [0, 2, 3], [2, 1, 0], [3, 2, 0]]:
				for index in tri:
					surface.add_vertex(q[index])
	surface.generate_normals()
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
