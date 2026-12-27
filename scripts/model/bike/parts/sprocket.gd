class_name Sprocket
extends RefCounted

# Toothed sprocket generator, following the standard roller chain geometry:
# - pitch circle radius P / (2·sin(180°/N)), where P is the chain pitch and N the tooth count
# - tip (outside) diameter P·(0.6 + cot(180°/N))
# - a roller seat curve centred on each roller position on the pitch circle, facing the centre
# Tooth flanks are simplified; this is a visual model, not a manufacturing drawing.
#
# A rear sprocket is not a flat star: it is a toothed ring bolted to a carrier, with a hub on the shaft and arms between
# hub and ring. build() returns that assembly - Teeth, Hub, Bore, Spoke*, Bolt* - so the part reads as a casting from any
# angle instead of a disc with a serrated edge.

const ROLLER_RADIUS := Drivetrain.ROLLER_RADIUS
const SEAT_SCALE := 1.02 # seat radius is slightly larger than the roller
const SEAT_POINTS := 7 # points along each roller seat
const SEAT_SPAN := 0.9 # radians of seat on each side of the roller's inward direction
const SPOKES := 6 # an odd number, so no two arms line up across the axle
const BOLTS := 6
const HUB_RADIUS_SHARE := 0.34 # of the pitch radius
# Six rear nuts on a circle of 0.82 pitch radius, both read off a CBR1000RR-R photo (docs/chain_sprocket_references.md).
# shortcut: M10 nut, 14 mm across flats, from an aftermarket R6 listing and not an OEM figure; replace per bike when measured.
const BOLT_CIRCLE_SHARE := 0.82
const NUT_AF_MM := 14.0
const NUT_HEIGHT_MM := 8.0


# A hex nut lying on the X axis.
static func hex_nut(across_flats: float, height: float) -> MeshInstance3D:
	var nut := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = across_flats / sqrt(3.0)
	mesh.bottom_radius = mesh.top_radius
	mesh.height = height
	mesh.radial_segments = 6
	mesh.rings = 0
	nut.mesh = mesh
	nut.material_override = Materials.steel()
	nut.rotation.z = PI * 0.5
	return nut


# Pitch circle radius of the sprocket, scene units.
static func pitch_radius(teeth: int, pitch := Drivetrain.CHAIN_PITCH) -> float:
	return Drivetrain.sprocket_radius(teeth, pitch)


# Tip (outside) radius, scene units: outside diameter P·(0.6 + cot(180°/N)) / 2.
static func tip_radius(teeth: int, pitch := Drivetrain.CHAIN_PITCH) -> float:
	return pitch * (0.6 + 1.0 / tan(PI / teeth)) * 0.5


# Where the teeth stop and the carrier starts.
static func ring_inner_radius(teeth: int, pitch := Drivetrain.CHAIN_PITCH) -> float:
	return pitch_radius(teeth, pitch) * 0.72


static func hub_radius(teeth: int) -> float:
	return pitch_radius(teeth) * HUB_RADIUS_SHARE


# Outline in the XY plane, sorted by polar angle so it forms one closed star around the centre.
static func outline(teeth: int, pitch := Drivetrain.CHAIN_PITCH, roller_r := ROLLER_RADIUS) -> PackedVector2Array:
	var pitch_r := pitch_radius(teeth, pitch)
	var tip_r := tip_radius(teeth, pitch)
	var seat_r := roller_r * SEAT_SCALE
	var step := TAU / teeth
	var pts: Array = []
	for i in teeth:
		var a := i * step
		# tooth tip, two corners
		pts.append(Vector2.from_angle(a - 0.12 * step) * tip_r)
		pts.append(Vector2.from_angle(a + 0.12 * step) * tip_r)
		# roller seat for the roller that sits between this tooth and the next
		var b := a + 0.5 * step
		var centre := Vector2.from_angle(b) * pitch_r
		for j in SEAT_POINTS:
			var phi := lerpf(-SEAT_SPAN, SEAT_SPAN, float(j) / (SEAT_POINTS - 1))
			pts.append(centre + Vector2.from_angle(b + PI + phi) * seat_r)
	pts.sort_custom(func(p: Vector2, q: Vector2) -> bool: return atan2(p.y, p.x) < atan2(q.y, q.x))
	return PackedVector2Array(pts)


static func ring_mesh(teeth: int, thickness: float, pitch := Drivetrain.CHAIN_PITCH, roller_r := ROLLER_RADIUS) -> ArrayMesh:
	var points := outline(teeth, pitch, roller_r)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var ia := a.normalized() * ring_inner_radius(teeth, pitch)
		var ib := b.normalized() * ring_inner_radius(teeth, pitch)
		var x := thickness * 0.5
		var ap := Vector3(x, a.y, -a.x)
		var bp := Vector3(x, b.y, -b.x)
		var aip := Vector3(x, ia.y, -ia.x)
		var bip := Vector3(x, ib.y, -ib.x)
		var am := Vector3(-x, a.y, -a.x)
		var bm := Vector3(-x, b.y, -b.x)
		var aim := Vector3(-x, ia.y, -ia.x)
		var bim := Vector3(-x, ib.y, -ib.x)
		for vertex in [ap, aip, bp, bp, aip, bip, am, bm, aim, bm, bim, aim,
				ap, bp, am, bp, bm, am, aip, aim, bip, bip, aim, bim]:
			surface.add_vertex(vertex)
	return preload("res://scripts/model/parts/mesh_finish.gd").commit(surface)


# The whole sprocket, thickness along X so it sits on the chain plane.
#   carrier: true for a rear sprocket (ring, arms, hub, bolts), false for the plain front one
static func build(teeth: int, thickness: float, mat: Material, carrier := true, inboard := -1.0,
		pitch := Drivetrain.CHAIN_PITCH, roller_r := ROLLER_RADIUS) -> Node3D:
	# `inboard` is the +X or -X direction that points back at the wheel: the carrier spider and the bolts that clamp it hang
	# off the sprocket on that side. It is the side AWAY from the chain plane, so drivetrain passes -signf(_chain_x): -1 for
	# the default rider's-left chain (a Ducati), +1 for a chain on the rider's right. The carrier never reaches through the
	# swingarm on the outboard side.
	var group := Node3D.new()
	group.name = "Sprocket"
	if carrier:
		var ring := MeshInstance3D.new()
		ring.name = "Teeth"
		ring.mesh = ring_mesh(teeth, thickness, pitch, roller_r)
		ring.material_override = mat
		group.add_child(ring)
	else:
		var csg := CSGPolygon3D.new()
		csg.name = "Teeth"
		csg.polygon = outline(teeth, pitch, roller_r)
		csg.mode = CSGPolygon3D.MODE_DEPTH
		csg.depth = thickness
		csg.material = mat
		csg.rotation.y = PI / 2.0
		group.add_child(csg)
	if not carrier:
		return group

	# shortcut: hole sizes are illustrative, replace with measured sprocket dimensions when available.
	var radius := pitch_radius(teeth, pitch)
	var plate := CSGCombiner3D.new()
	plate.name = "PerforatedPlate"
	group.add_child(plate)
	var disc := CSGCylinder3D.new()
	disc.radius = ring_inner_radius(teeth, pitch) * 1.01
	disc.height = thickness * 0.98 # Keep the overlapping plate faces below the ring to avoid z-fighting.
	disc.sides = 64
	disc.rotation.z = PI * 0.5
	disc.material = mat
	plate.add_child(disc)
	for i in range(7):
		var hole := CSGCylinder3D.new()
		hole.name = "CentreBore" if i == 0 else "LighteningHole%d" % i
		hole.operation = CSGShape3D.OPERATION_SUBTRACTION
		hole.radius = radius * (0.40 if i == 0 else 0.12)
		hole.height = thickness * 2.0
		hole.sides = 24
		hole.rotation.z = PI * 0.5
		if i > 0:
			var angle := TAU * (i - 1) / 6.0
			hole.position = Vector3(0, cos(angle) * radius * 0.56, sin(angle) * radius * 0.56)
		plate.add_child(hole)
	# shortcut: carrier dimensions are illustrative; replace with measured wheel-hub hardware when available.
	var carrier_node := CSGCombiner3D.new()
	carrier_node.name = "WheelCarrier"
	carrier_node.position.x = inboard * thickness * 1.5
	group.add_child(carrier_node)
	var hub := CSGCylinder3D.new()
	hub.name = "CarrierHub"
	hub.radius = radius * 0.30
	hub.height = thickness * 2.0
	hub.sides = 24
	hub.rotation.z = PI * 0.5
	hub.material = mat
	carrier_node.add_child(hub)
	var bore := CSGCylinder3D.new()
	bore.radius = minf(BikeAxles.AXLE_REAR_RADIUS * 1.05, hub.radius * 0.7)
	bore.height = thickness * 3.0
	bore.sides = 24
	bore.rotation.z = PI * 0.5
	bore.operation = CSGShape3D.OPERATION_SUBTRACTION
	carrier_node.add_child(bore)
	var nut_h := NUT_HEIGHT_MM * Drivetrain.MM
	var nut_r := NUT_AF_MM * Drivetrain.MM / sqrt(3.0)
	# a small sprocket pulls the circle in so the nuts stay clear of the chain's plates
	var bolt_circle := minf(radius * BOLT_CIRCLE_SHARE, radius - pitch * 0.6 - nut_r)
	for i in BOLTS:
		var angle := TAU * (float(i) + 0.5) / BOLTS
		var reach := bolt_circle + nut_r - hub.radius * 0.6
		var arm := MeshInstance3D.new()
		arm.name = "CarrierArm%d" % i
		var arm_mesh := BoxMesh.new()
		arm_mesh.size = Vector3(thickness, reach, nut_r * 2.0)
		arm.mesh = arm_mesh
		arm.material_override = mat
		arm.rotation.x = angle
		arm.position = Vector3(inboard * thickness * 0.95, cos(angle) * (bolt_circle + nut_r - reach * 0.5), sin(angle) * (bolt_circle + nut_r - reach * 0.5))
		group.add_child(arm)
		var bolt := MeshInstance3D.new()
		bolt.name = "MountingBolt%d" % i
		var bolt_mesh := CylinderMesh.new()
		bolt_mesh.top_radius = 5.0 * Drivetrain.MM
		bolt_mesh.bottom_radius = bolt_mesh.top_radius
		bolt_mesh.height = thickness * 2.0 + nut_h
		bolt_mesh.radial_segments = 12
		bolt.mesh = bolt_mesh
		bolt.material_override = Materials.steel()
		bolt.rotation.z = PI * 0.5
		# from the carrier arm, through the ring, out past its nut
		bolt.position = Vector3(inboard * (thickness * 0.5 - nut_h * 0.5), cos(angle) * bolt_circle, sin(angle) * bolt_circle)
		group.add_child(bolt)
		var nut := hex_nut(NUT_AF_MM * Drivetrain.MM, nut_h)
		nut.name = "SprocketNut%d" % i
		nut.position = Vector3(-inboard * (thickness + nut_h) * 0.5, cos(angle) * bolt_circle, sin(angle) * bolt_circle)
		group.add_child(nut)
	return group
