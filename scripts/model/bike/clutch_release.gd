extends Node3D

# The clutch release, from the end of the cable or hose to the rod that moves the pressure plate. It stands still while the
# clutch turns, and shares the clutch node's origin: x is the mainshaft axis.
#
# Which mechanism a bike has is EngineSpec.clutch_release_model. Sources, variants and gaps: docs/clutch_references.md.
#   cover_pull   lever shaft in the clutch cover hooks a pull rod held by a bearing in the pressure plate (Kawasaki)
#   cover_rack   the same place, but a pinion on the shaft pulls a toothed rod (Yamaha)
#   cover_push   lever shaft in the clutch cover pushes a lifter pin inward (Honda MC14, K45)
#   cover_ramp   ball ramp inside the primary cover, the cable goes straight into the cover (Harley Sportster)
#   shaft_arm    lever shaft in the opposite cover pushes a long rod through the mainshaft (Honda MC51)
#   shaft_screw  push screw on the mainshaft axis in the opposite cover, long rod (Yamaha RD350)
#   shaft_slave  hydraulic slave cylinder on the mainshaft axis, long rod (Kawasaki H2R, Ducati V4)
#
# The arm turns by exactly the wire that the hand lever pulls (cable_travel), so the wire keeps its length.
# Sourced size: the 12 mm lever shaft (Honda 12x18x12 needle bearing and 12x18x4 seal). Placement, arm lengths and
# wall thicknesses are fitted to the drawn cover, not measured.

const Revolved := preload("res://scripts/model/parts/revolved_mesh.gd")
const NIPPLE_ARM := 0.26 # hand lever pivot to its cable nipple
const SHAFT_RADIUS := 0.06 # 12 mm lever shaft
const CORE_RADIUS := 0.03 # where the shaft is cut away to clear the rod
const ROD_RADIUS := 0.03
const LONG_ROD_RADIUS := 0.02 # inside the drawn mainshaft; the MC51 seal is for a 7 mm rod
const WIRE_RADIUS := 0.010
const COVER_TOP := 0.62 # top of the shaft housing on the clutch cover
const STAY := 0.45 # arm end to cable stay, along the wire
const PINION_TEETH := 12

var kind := ""
var anchor := Vector3.ZERO # where the sheath or hose starts
var anchor_dir := Vector3.UP # and the way it leaves
var rod: Node3D
var _arm: Node3D
var _wire: MeshInstance3D
var _axis := Vector3.UP
var _arm_dir := Vector3.ZERO # arm at mid travel
var _pull_dir := Vector3.ZERO # way the wire pulls the arm end
var _length := 0.0
var _swing := 0.0 # whole arm travel, rad
var _eye := Vector3.ZERO
var _lift := 0.0
var _rod_dir := 1.0


# Wire drawn past the hand lever's nipple for a pull of 0..1, which the release arm must follow.
static func cable_travel(pull: float) -> float:
	var half := Drivetrain.LEVER_TRAVEL * 0.5
	return NIPPLE_ARM * (sin(clampf(pull, 0.0, 1.0) * Drivetrain.LEVER_TRAVEL - half) + sin(half))


# out: the clutch's outboard sign. rod_u: where the rod meets the release bearing. lift: plate travel. rod_dir: +1 when the plate
# is released outward, -1 inward. cover: {depth, wall} of the clutch cover. far: {face, shaft_end, top} at the other end of the
# mainshaft. X values are in this node's frame; u is along `out`.
func build(release_kind: String, out: float, rod_u: float, lift: float, rod_dir: float, cover: Dictionary, far: Dictionary, casting: Material) -> void:
	kind = release_kind
	_lift = lift
	_rod_dir = out * rod_dir
	rod = Node3D.new()
	rod.name = "ReleaseRod"
	add_child(rod)
	match kind:
		"cover_pull", "cover_rack", "cover_push":
			_build_in_cover(out, rod_u, cover, casting)
		"cover_ramp":
			_build_ramp(out, rod_u, cover, casting)
		"shaft_arm", "shaft_screw", "shaft_slave":
			_build_through_shaft(out, rod_u, far, casting)
	update(0.0)


func update(pull: float) -> void:
	rod.position.x = _rod_dir * _lift * clampf(pull, 0.0, 1.0)
	if _arm == null:
		return
	var angle := asin(clampf(cable_travel(pull) / _length - sin(_swing * 0.5), -1.0, 1.0))
	_arm.basis = Basis(_axis, angle)
	if _arm.has_meta("rest_x"): # a ramp or a screw climbs along the axis as it turns
		_arm.position.x = rod.position.x + _arm.get_meta("rest_x")
	var end := _arm.position + (_arm_dir * cos(angle) + _pull_dir * sin(angle)) * _length
	end.y += _eye_rise()
	stretch(_wire, end, _eye)


func _eye_rise() -> float:
	return _eye.y - _arm.position.y if _axis.is_equal_approx(Vector3.UP) or _axis.is_equal_approx(Vector3.DOWN) else 0.0


func _set_arm(at: Vector3, arm_dir: Vector3, pull_dir: Vector3, length: float) -> void:
	_arm = Node3D.new()
	_arm.name = "ReleaseShaft"
	_arm.position = at
	add_child(_arm)
	_arm_dir = arm_dir
	_pull_dir = pull_dir
	_axis = arm_dir.cross(pull_dir)
	_length = length
	_swing = 2.0 * asin(cable_travel(1.0) / (2.0 * length))
	_wire = wire(self, "ClutchCableWire")


# ZX-25R cover photo: a tapered tube is cast on the cover from the clutch centre to its top edge, the arm sits on top and points
# inboard, and the cable stay is a pressed plate on two cover bolts in front of it.
func _build_in_cover(out: float, rod_u: float, cover: Dictionary, casting: Material) -> void:
	var steel := Materials.steel()
	_set_arm(Vector3.ZERO, Vector3(-out, 0, 0), Vector3(0, 0, 1), 0.30)
	var throw := _lift / _swing # shaft axis to rod axis, so the whole swing gives the plate its travel
	var shaft_u: float = cover.depth - 0.04
	if kind == "cover_rack":
		_arm.position = Vector3(out * shaft_u, 0, -throw - ROD_RADIUS * 0.6)
	else:
		_arm.position = Vector3(out * shaft_u, 0, throw if kind == "cover_push" else -throw)
	var top := maxf(COVER_TOP, _wall_top(cover.wall, 0.0) + 0.04) # a bigger cover carries its arm higher
	member(self, "ClutchReleaseHousing", _arm.position + Vector3(0, -0.15, 0), _arm.position + Vector3(0, top, 0), 0.090, casting, 0.105)
	_lever_shaft(top, steel)

	if kind == "cover_rack":
		var pitch := TAU * throw / PINION_TEETH
		for i in PINION_TEETH:
			var d := Vector3(cos(TAU * i / PINION_TEETH), 0, sin(TAU * i / PINION_TEETH))
			bar(_arm, "PinionTooth%d" % i, d * CORE_RADIUS, d * (throw + 0.006), 0.05, 0.015, d.cross(Vector3.UP), steel)
		var end_u := shaft_u + pitch * 2.0
		# the rod is flat where the teeth are cut, so the pinion's tips clear it, and its end runs in a boss on the housing
		var flat_u := shaft_u - pitch * 2.0 - _lift
		member(rod, "PullRod", Vector3(out * (rod_u - 0.006), 0, 0), Vector3(out * flat_u, 0, 0), ROD_RADIUS, steel)
		bar(rod, "PullRodFlat", Vector3(out * flat_u, 0, 0.009), Vector3(out * end_u, 0, 0.009), 0.05, 0.042, Vector3.BACK, steel)
		member(self, "PullRodBoss", Vector3(out * shaft_u, 0, 0), Vector3(out * (end_u + _lift + 0.008), 0, 0), 0.055, casting)
		for i in 4:
			var x := out * (shaft_u + (i - 1.5) * pitch - _lift * 0.5)
			bar(rod, "RackTooth%d" % i, Vector3(x, 0, -ROD_RADIUS * 0.4), Vector3(x, 0, -ROD_RADIUS * 0.6 - 0.006), 0.05, 0.015, Vector3.RIGHT, steel)
		member(rod, "PullRodHead", Vector3(out * (rod_u - 0.012), 0, 0), Vector3(out * rod_u, 0, 0), 0.06, steel)
	elif kind == "cover_pull":
		# two tines either side of the rod, behind its head
		var head_u := shaft_u + 0.012 - _lift * 0.5
		for side in [-1.0, 1.0]:
			bar(_arm, "ReleaseClaw%d" % (side + 2), Vector3(0, side * 0.045, 0), Vector3(0, side * 0.045, throw + 0.02), 0.02, 0.024, Vector3.RIGHT, steel)
		member(rod, "PullRod", Vector3(out * (rod_u - 0.012), 0, 0), Vector3(out * head_u, 0, 0), ROD_RADIUS, steel)
		member(rod, "PullRodHead", Vector3(out * (rod_u - 0.012), 0, 0), Vector3(out * rod_u, 0, 0), 0.06, steel)
		member(rod, "PullRodEnd", Vector3(out * head_u, 0, 0), Vector3(out * (head_u + 0.016), 0, 0), 0.037, steel)
	else:
		var end_u := shaft_u - 0.012 + _lift * 0.5
		bar(_arm, "LifterCam", Vector3.ZERO, Vector3(0, 0, -throw - 0.02), 0.06, 0.024, Vector3.RIGHT, steel)
		member(rod, "LifterPin", Vector3(out * (rod_u - 0.03), 0, 0), Vector3(out * end_u, 0, 0), ROD_RADIUS, steel)
		member(rod, "LifterPinFlange", Vector3(out * rod_u, 0, 0), Vector3(out * (rod_u + 0.012), 0, 0), 0.06, steel)

	_eye = _arm.position + _arm_dir * _length + Vector3(0, top + 0.065, STAY)
	var lugs: Array[Vector3] = []
	for dz in [-0.22, 0.12]:
		lugs.append(Vector3(_eye.x, _wall_top(cover.wall, _eye.z + dz) - 0.01, _eye.z + dz))
	_stay(lugs, Vector3(out, 0, 0), 0.03, casting)


# Sportster XL: the cable goes through the primary cover to a coupling on the outer ramp. Pulling turns the outer ramp on three
# balls against the inner ramp, so it climbs outward and draws the adjusting screw and the pressure plate with it.
func _build_ramp(out: float, rod_u: float, cover: Dictionary, casting: Material) -> void:
	var steel := Materials.steel()
	var face: float = cover.face # the cover plate, behind the access plug's boss
	var pull_dir := Vector3(0, 0.6, 0.8)
	_set_arm(Vector3.ZERO, Vector3(0, 0.8, -0.6), pull_dir, 0.16)
	_arm.set_meta("rest_x", out * (face + 0.022))
	member(self, "InnerRamp", Vector3(out * (face - 0.007), 0, 0), Vector3(out * (face + 0.005), 0, 0), 0.13, steel)
	for i in 3:
		var a := TAU * i / 3.0
		var ball := SphereMesh.new()
		ball.radius = 0.012
		ball.height = 0.024
		ball.radial_segments = 12
		ball.rings = 6
		_mesh(self, "RampBall%d" % i, ball, Vector3(out * (face + 0.010), cos(a) * 0.09, sin(a) * 0.09), steel)
		# the ramped track rolls over the ball and gets deeper by the plate's travel over the swing
		for k in range(1, 6):
			var t := a + _swing * (0.5 - k / 5.0)
			var foot := Vector3(0, cos(t) * 0.09, sin(t) * 0.09)
			member(_arm, "RampTrack%d_%d" % [i, k], foot, foot - Vector3(out * (0.006 + _lift * k / 5.0), 0, 0), 0.014, steel)
	member(_arm, "OuterRamp", Vector3(-out * 0.006, 0, 0), Vector3(out * 0.008, 0, 0), 0.13, steel)
	bar(_arm, "RampLug", Vector3.ZERO, _arm_dir * 0.18, 0.06, 0.012, Vector3.RIGHT, steel)
	member(_arm, "CableCoupling", _arm_dir * _length - Vector3(0.012, 0, 0), _arm_dir * _length + Vector3(0.012, 0, 0), 0.026, steel)
	member(rod, "AdjustingScrew", Vector3(out * (rod_u - 0.012), 0, 0), Vector3(out * (face + 0.030), 0, 0), ROD_RADIUS, steel)
	member(rod, "AdjustingScrewHead", Vector3(out * (rod_u - 0.012), 0, 0), Vector3(out * rod_u, 0, 0), 0.06, steel)
	var at := Vector3(out * (face + 0.022), 0, 0) + _arm_dir * _length
	_eye = at + pull_dir * 0.31
	member(self, "ClutchCableBoss", _eye - pull_dir * 0.03, _eye + pull_dir * 0.12, 0.062, casting)
	_fitting(pull_dir, 0.10, steel)


# The far end of the mainshaft: a housing bolted round it on the gearbox end wall, and what pushes the long rod.
func _build_through_shaft(out: float, rod_u: float, far: Dictionary, casting: Material) -> void:
	var steel := Materials.steel()
	var s := -out
	var face: float = far.face
	var shaft_end: float = far.shaft_end
	var push_x := shaft_end + s * 0.03 # the rod's outer end
	member(self, "ReleaseFlange", Vector3(face, 0, 0), Vector3(face + s * 0.035, 0, 0), 0.19, casting)
	for i in 3:
		var a := TAU * (i + 0.5) / 3.0
		bolt(self, "ReleaseFlangeBolt%d" % i, Vector3(face + s * 0.035, cos(a) * 0.15, sin(a) * 0.15), Vector3(s, 0, 0), 0.035, steel) # ends at the wall's face
	member(rod, "PushRod", Vector3(out * rod_u, 0, 0), Vector3(push_x, 0, 0), LONG_ROD_RADIUS, steel)
	member(rod, "PushRodJoint", Vector3(out * (rod_u - 0.012), 0, 0), Vector3(out * rod_u, 0, 0), 0.06, steel)
	if kind == "shaft_slave":
		# the piston sits on the rod inside the cylinder; the banjo and the bleeder stand on the end cap
		var end := push_x + s * 0.13
		member(self, "ClutchSlave", Vector3(face + s * 0.03, 0, 0), Vector3(end, 0, 0), 0.115, casting)
		member(rod, "SlavePiston", Vector3(push_x, 0, 0), Vector3(push_x + s * 0.06, 0, 0), 0.085, steel)
		var port := Vector3(end - s * 0.05, 0, 0.11)
		member(self, "SlavePort", port, port + Vector3(0, 0, 0.04), 0.045, casting)
		member(self, "SlaveBleeder", Vector3(end - s * 0.05, 0.07, -0.07), Vector3(end - s * 0.05, 0.16, -0.16), 0.022, steel)
		anchor_dir = Vector3.UP # between the front sprocket and the alternator
		banjo(self, "ClutchSlaveBanjo", port + Vector3(0, 0, 0.04), Vector3(0, 0, 1), anchor_dir, steel)
		anchor = port + Vector3(0, 0, 0.062) + anchor_dir * 0.12
		return
	if kind == "shaft_screw":
		# RD350: the screw turns in its housing on the mainshaft axis and pushes the rod through a ball
		var arm_x := push_x + s * 0.15
		_set_arm(Vector3(arm_x, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0), 0.30)
		_arm.set_meta("rest_x", arm_x)
		member(self, "PushScrewHousing", Vector3(face + s * 0.03, 0, 0), Vector3(arm_x - s * 0.04, 0, 0), 0.11, casting)
		member(_arm, "PushScrew", Vector3(-s * 0.13, 0, 0), Vector3(s * 0.05, 0, 0), SHAFT_RADIUS, steel)
		var ball := SphereMesh.new()
		ball.radius = 0.016
		ball.height = 0.032
		_mesh(rod, "PushRodBall", ball, Vector3(push_x + s * 0.012, 0, 0), steel)
		bar(_arm, "ClutchReleaseArm", Vector3.ZERO, Vector3(0, 0, _length), 0.07, 0.03, Vector3.RIGHT, steel)
		hex(_arm, "ReleaseArmNut", Vector3(s * 0.015, 0, 0), Vector3(s * 0.045, 0, 0), 0.085, steel)
		_nipple(Vector3(0, 0, _length), Vector3.RIGHT, steel)
		_eye = Vector3(arm_x, STAY, _length)
		var root := arm_x - s * 0.10
		_stay([Vector3(root, 0.10, 0.02), Vector3(root, 0.03, 0.10)] as Array[Vector3], Vector3(s, 0, 0), -0.03, casting)
		return
	# shaft_arm, CBR250RR parts book E-10 and E-15: the lever shaft stands in the left rear cover and its arm points forward. The
	# cable holder and a guide clamp are each bolted to the top of the crankcase, so the cable comes across from the other side.
	var top: float = maxf(far.top + 0.03, 0.20)
	var shaft_x := push_x + s * 0.012
	_set_arm(Vector3.ZERO, Vector3(0, 0, 1), Vector3(-s, 0, 0), 0.30)
	var throw := _lift / _swing
	_arm.position = Vector3(shaft_x - s * _lift * 0.5, 0, -throw)
	member(self, "ClutchReleaseTunnel", Vector3(face + s * 0.03, 0, 0), Vector3(shaft_x, 0, 0), 0.105, casting)
	member(self, "ClutchReleaseHousing", Vector3(shaft_x, -0.15, -throw), Vector3(shaft_x, top, -throw), 0.105, casting)
	_lever_shaft(top, steel)
	bar(_arm, "LifterCam", Vector3.ZERO, Vector3(0, 0, throw + 0.02), 0.06, 0.024, Vector3.RIGHT, steel)
	# photos of a removed MC51 cover: the arm's end carries a swivelling hook that the cable's end drops into
	var tip := Vector3(0, top + 0.065, _length)
	bar(_arm, "ReleaseArmHook", tip + Vector3(0, -0.075, 0), tip + Vector3(0, -0.005, 0), 0.07, 0.055, Vector3.RIGHT, steel)
	_eye = Vector3(face - s * 0.16, top + 0.065, _arm.position.z + _length)
	var clamp_at := _eye - Vector3(s * 0.32, 0, 0)
	for item in [["ClutchCableStay", _eye, 0.055, 0.0], ["ClutchCableClamp", clamp_at, 0.045, 0.028]]:
		var at: Vector3 = item[1]
		var foot := Vector3(at.x, far.top, 0.08)
		member(self, item[0] + "Boss", foot, foot + Vector3(0, 0.03, 0), 0.05, casting)
		bar(self, item[0] + "Foot", foot + Vector3(0, 0.025, -0.04), Vector3(at.x, far.top + 0.025, at.z), 0.09, 0.024, Vector3.UP, steel)
		bar(self, item[0] + "Upright", Vector3(at.x, far.top + 0.02, at.z), at - Vector3(0, item[3], 0), 0.09, 0.024, Vector3.RIGHT, steel)
		bolt(self, item[0] + "Bolt", foot + Vector3(0, 0.035, 0), Vector3.UP, 0.035, steel)
		if item[0] == "ClutchCableStay":
			member(self, "CableStayEye", at - Vector3(0.03, 0, 0), at + Vector3(0.03, 0, 0), item[2], steel)
		else:
			ring(self, "ClutchCableClampRing", at, Vector3.RIGHT, item[2], 0.024, 0.04, steel)
	_fitting(_pull_dir, 0.13, steel)


# Lever shaft standing on y: the journal in the housing, a waist past the rod, the pilot below, then seal, return spring, arm
# and nut above the housing's top.
func _lever_shaft(top: float, steel: Material) -> void:
	var core := CORE_RADIUS
	member(_arm, "LeverShaftPilot", Vector3(0, -0.13, 0), Vector3(0, -0.07, 0), SHAFT_RADIUS, steel)
	member(_arm, "LeverShaftWaist", Vector3(0, -0.07, 0), Vector3(0, 0.07, 0), core, steel)
	member(_arm, "LeverShaft", Vector3(0, 0.07, 0), Vector3(0, top + 0.10, 0), SHAFT_RADIUS, steel)
	var base := _arm.position
	ring(self, "LeverShaftSeal", base + Vector3(0, top + 0.005, 0), Vector3.UP, 0.09, SHAFT_RADIUS - 0.002, 0.012, Materials.named("dark"))
	# shortcut: the return spring is stacked coils, as on the shift spindle, not a swept helix
	for i in 4:
		ring(self, "LeverReturnSpring%d" % i, base + Vector3(0, top + 0.015 + i * 0.009, 0), Vector3.UP, 0.085, SHAFT_RADIUS, 0.010, steel)
	var arm_y := top + 0.065
	member(_arm, "ReleaseArmHub", Vector3(0, arm_y - 0.02, 0), Vector3(0, arm_y + 0.02, 0), 0.085, steel)
	bar(_arm, "ClutchReleaseArm", Vector3(0, arm_y, 0), Vector3(0, arm_y, 0) + _arm_dir * _length, 0.07, 0.03, Vector3.UP, steel)
	hex(_arm, "ReleaseArmNut", Vector3(0, arm_y + 0.02, 0), Vector3(0, arm_y + 0.045, 0), 0.075, steel)
	_nipple(Vector3(0, arm_y, 0) + _arm_dir * _length, Vector3.UP, steel)


func _nipple(at: Vector3, axis: Vector3, steel: Material) -> void:
	member(_arm, "ReleaseArmNipple", at - axis * 0.035, at + axis * 0.035, 0.028, steel)


# A pressed plate on two cast lugs, its eye holding the threaded end of the sheath. n is the plate's normal.
func _stay(lugs: Array[Vector3], n: Vector3, eye_offset: float, casting: Material) -> void:
	var steel := Materials.steel()
	for i in lugs.size():
		var lug := lugs[i]
		member(self, "CableStayLug%d" % i, lug - n * 0.06, lug + n * 0.02, 0.05, casting)
		bar(self, "ClutchCableStay%d" % i, lug + n * 0.03, _eye + n * eye_offset, 0.07, 0.025, n, steel)
		bolt(self, "CableStayBolt%d" % i, lug + n * 0.04, n, 0.09, steel)
	member(self, "CableStayEye", _eye - _pull_dir * 0.035, _eye + _pull_dir * 0.035, 0.055, steel)
	_fitting(_pull_dir, 0.13, steel)


# The threaded end of the sheath with a nut either side of the eye.
func _fitting(dir: Vector3, length: float, steel: Material) -> void:
	member(self, "ClutchCableAdjuster", _eye - dir * 0.08, _eye + dir * length, 0.03, steel)
	hex(self, "ClutchCableNutIn", _eye - dir * 0.06, _eye - dir * 0.03, 0.05, steel)
	hex(self, "ClutchCableNutOut", _eye + dir * 0.03, _eye + dir * 0.06, 0.05, steel)
	anchor = _eye + dir * length
	anchor_dir = dir


# Height of the cover's edge at z: the highest crossing of its outline (y, z).
static func _wall_top(wall: PackedVector2Array, z: float) -> float:
	var best := -INF
	for i in wall.size():
		var a := wall[i]
		var b := wall[(i + 1) % wall.size()]
		if (a.y - z) * (b.y - z) <= 0.0 and a.y != b.y:
			best = maxf(best, lerpf(a.x, b.x, (z - a.y) / (b.y - a.y)))
	return best if is_finite(best) else 0.0


# ---- small parts, also used for the hand lever's perch ----

static func _mesh(parent: Node3D, label: String, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node


static func member(parent: Node3D, label: String, from: Vector3, to: Vector3, radius: float, material: Material, radius_end := -1.0) -> void:
	BikeChassis.add_member(parent, label, from, to, radius, material, radius_end)


static func hex(parent: Node3D, label: String, from: Vector3, to: Vector3, radius: float, material: Material) -> void:
	BikeChassis.add_member(parent, label, from, to, radius, material)
	((parent.get_child(-1) as MeshInstance3D).mesh as CylinderMesh).radial_segments = 6


# A bolt with its head's underside at `at`; dir points out of the joint.
static func bolt(parent: Node3D, label: String, at: Vector3, dir: Vector3, length: float, material: Material) -> void:
	member(parent, label + "Shank", at - dir * length, at, 0.024, material)
	hex(parent, label, at, at + dir * 0.026, 0.046, material)


static func ring(parent: Node3D, label: String, at: Vector3, axis: Vector3, outer: float, inner: float, width: float, material: Material) -> void:
	_mesh(parent, label, Revolved.ring(outer, inner, width, 0.0, TAU, 24), at, material).quaternion = Quaternion(Vector3.UP, axis)


# A flat bar from one point to another. `normal` is the way its thin side faces.
static func bar(parent: Node3D, label: String, from: Vector3, to: Vector3, width: float, thickness: float, normal: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, from.distance_to(to), thickness)
	var along := (to - from).normalized()
	var across := along.cross(normal).normalized()
	_mesh(parent, label, mesh, (from + to) * 0.5, material).basis = Basis(across, along, across.cross(along))


# A banjo union: the eye, its bolt along `axis` and the crimped hose tail along `tail`.
static func banjo(parent: Node3D, label: String, seat: Vector3, axis: Vector3, tail: Vector3, material: Material) -> void:
	var eye := seat + axis * 0.022
	member(parent, label, seat, seat + axis * 0.044, 0.06, material)
	hex(parent, label + "Bolt", seat + axis * 0.044, seat + axis * 0.07, 0.046, material)
	member(parent, label + "Tail", eye, eye + tail * 0.13, 0.03, material)


# The bare inner wire: a unit cylinder that stretch() lays between two points.
static func wire(parent: Node3D, label: String) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = WIRE_RADIUS
	mesh.bottom_radius = WIRE_RADIUS
	mesh.height = 1.0
	mesh.radial_segments = 8
	return _mesh(parent, label, mesh, Vector3.ZERO, Materials.steel())


static func stretch(node: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var span := to - from
	node.transform = Transform3D(Basis(Quaternion(Vector3.UP, span.normalized())) * Basis.from_scale(Vector3(1, span.length(), 1)), (from + to) * 0.5)
