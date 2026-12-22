class_name CarDifferential
extends Node3D

# An open differential drawn with its working parts, built in its own frame: the axle runs along X, the pinion comes in along +Z.
# Inside a translucent cast housing:
#   ring gear (a bevel gear on the axle axis) driven by the pinion (a bevel gear on the Z axis),
#   carrier cross pin on the ring gear, with two spider gears on it (bevel gears on the Y axis),
#   two side gears on the axle axis, one at the end of each half-shaft.
# The gear pairs are true straight-bevel pairs: each shares its apex at the centre, and the two pitch-cone half angles of a pair add up to
# 90 degrees (tan of the ring's half angle = ring teeth / pinion teeth), so the axes are perpendicular and the cones roll on each other.
# Kinematics are those of an open differential: the carrier (and ring gear) turn at the mean of the two side gears,
#   w_carrier = (w_left + w_right) / 2,  and each spider turns relative to the carrier at (w_left - w_right) / 2 x (side teeth / spider teeth);
# the pinion turns at w_carrier x ring teeth / pinion teeth. With both wheels turning alike the spiders only ride round with the carrier.
# Tooth counts are VISUAL (pinion 11, side gears 14, spiders 10); only the ring ratio follows the spec's final drive.
# Teeth are straight, not hypoid. This is a drawing with correct motion, not a gear-contact model.

const PINION_TEETH := 11
const SIDE_TEETH := 14
const SPIDER_TEETH := 10
const TOOTH := 0.09 # tooth height as a share of the pitch radius
const HALF_LEN := 1.5 # housing half length across the car, scene units
const HOUSING_R := 1.3

var ring_teeth := 33
var _ring: Node3D # ring gear, with the carrier and spiders on it
var _carrier: Node3D
var _pinion: Node3D
var _side: Array[Node3D] = []
var _spiders: Array[Node3D] = []
var _carrier_angle := 0.0
var _left_angle := 0.0
var _right_angle := 0.0
var _spider_angle := 0.0 # accumulated from the steps, so it stays continuous when the wheel angles wrap


# Cone half angle (radians, from the gear's own axis) of a gear of n teeth meshing with a mate of m teeth on a perpendicular axis.
static func pitch_half_angle(n: int, m: int) -> float:
	return atan2(float(n), float(m))


# A straight bevel gear, axis along +X, apex at the origin: the pitch cone of half angle `delta` between slant distances s0 and s1,
# teeth cut as a trapezoid wave in radius.
static func bevel_mesh(teeth: int, delta: float, s0: float, s1: float) -> ArrayMesh:
	var steps := teeth * 6
	return BoostHardware._grid(2, steps, func(i: int, j: int) -> Vector3:
		var s := lerpf(s0, s1, float(i) / 2.0)
		var a := TAU * float(j) / steps
		var wave := clampf(cos(float(teeth) * a) * 2.0, -1.0, 1.0)
		var r := s * sin(delta) * (1.0 + TOOTH * 0.5 * wave)
		return Vector3(s * cos(delta), r * sin(a), r * cos(a)))


func build(final_drive: float, nose_forward := true) -> void:
	for c in get_children():
		c.queue_free()
	_side.clear()
	_spiders.clear()
	ring_teeth = maxi(int(round(PINION_TEETH * maxf(final_drive, 1.0))), PINION_TEETH + 2)
	var steel := BoostHardware._material(Color(0.55, 0.57, 0.6), 0.85, 0.3)
	var dark := BoostHardware._material(Color(0.22, 0.22, 0.25), 0.8, 0.35)
	var cast := BoostHardware._material(Color(0.62, 0.64, 0.67), 0.45, 0.6, 0.16)

	# housing: a bowl at the middle running out to the axle tubes
	var profile := func(x: float) -> float:
		var ax := absf(x)
		if ax <= 0.7:
			return HOUSING_R
		if ax <= 1.0:
			return lerpf(HOUSING_R, 0.5, (ax - 0.7) / 0.3)
		return 0.5
	BoostHardware._mesh_node("Housing", BoostHardware._grid(24, 32, func(i: int, j: int) -> Vector3:
		var x := lerpf(-HALF_LEN, HALF_LEN, float(i) / 24.0)
		var r: float = profile.call(x)
		var a := TAU * float(j) / 32.0
		return Vector3(x, r * sin(a), r * cos(a))), cast, self)

	# ring gear on +X of centre and its pinion on +Z, one bevel pair
	var d_ring := pitch_half_angle(ring_teeth, PINION_TEETH)
	var d_pin := PI * 0.5 - d_ring
	_ring = Node3D.new()
	_ring.name = "RingGear"
	add_child(_ring)
	BoostHardware._mesh_node("teeth", bevel_mesh(ring_teeth, d_ring, 0.8, 1.15), steel, _ring)
	_carrier = Node3D.new()
	_carrier.name = "Carrier"
	_ring.add_child(_carrier)
	BoostHardware._cylinder("cross_pin", 0.07, 0.07, 1.3, Vector3.ZERO, dark, _carrier).rotation_degrees = Vector3.ZERO # along Y
	for k in 2:
		var sp := Node3D.new()
		sp.name = "Spider%d" % k
		sp.position = Vector3(0.0, 0.55 * (1.0 if k == 0 else -1.0), 0.0)
		_carrier.add_child(sp)
		var m := BoostHardware._mesh_node("teeth", bevel_mesh(SPIDER_TEETH, pitch_half_angle(SPIDER_TEETH, SIDE_TEETH), 0.2, 0.42), steel, sp)
		# the mesh's own axis is +X; the spider's axis is the pin (Y), pointing at the centre
		m.basis = Basis(Vector3(0.0, 0.0, 1.0), -PI * 0.5 if k == 0 else PI * 0.5).orthonormalized()
		_spiders.append(sp)
	_pinion = Node3D.new()
	_pinion.name = "Pinion"
	add_child(_pinion)
	var pm := BoostHardware._mesh_node("teeth", bevel_mesh(PINION_TEETH, d_pin, 0.8, 1.15), steel, _pinion)
	pm.basis = Basis(Vector3(0.0, 1.0, 0.0), -PI * 0.5) # mesh axis +X becomes +Z

	# side gears, one each side on the axle axis, with a short stub toward its half-shaft
	for k in 2:
		var sg := Node3D.new()
		sg.name = "SideGear%d" % k
		add_child(sg)
		var side_sign := -1.0 if k == 0 else 1.0
		var mesh_node := BoostHardware._mesh_node("teeth", bevel_mesh(SIDE_TEETH, pitch_half_angle(SIDE_TEETH, SPIDER_TEETH), 0.3, 0.62), steel, sg)
		if side_sign < 0.0:
			mesh_node.basis = Basis(Vector3.UP, PI)
		BoostHardware._cylinder("stub", 0.28, 0.28, 0.8, Vector3(side_sign * 0.95, 0.0, 0.0), dark, sg)
		_side.append(sg)
	if not nose_forward:
		rotation_degrees = Vector3(0.0, 180.0, 0.0)


# Advances the drawn gears by the wheel turns of this step (radians): left and right half-shaft.
func advance(left_turn: float, right_turn: float) -> void:
	_left_angle = fposmod(_left_angle + left_turn, TAU)
	_right_angle = fposmod(_right_angle + right_turn, TAU)
	_carrier_angle = fposmod(_carrier_angle + (left_turn + right_turn) * 0.5, TAU)
	_spider_angle = fposmod(_spider_angle + (left_turn - right_turn) * 0.5 * float(SIDE_TEETH) / SPIDER_TEETH, TAU)
	_apply()


func _apply() -> void:
	if _ring == null:
		return
	_ring.basis = Basis(Vector3.RIGHT, _carrier_angle)
	_pinion.basis = Basis(Vector3(0.0, 0.0, 1.0), _carrier_angle * float(ring_teeth) / PINION_TEETH)
	_side[0].basis = Basis(Vector3.RIGHT, _left_angle)
	_side[1].basis = Basis(Vector3.RIGHT, _right_angle)
	for k in 2:
		_spiders[k].basis = Basis(Vector3.UP, _spider_angle * (1.0 if k == 0 else -1.0))


# For the tests.
func carrier_angle() -> float:
	return _carrier_angle


func pinion_angle() -> float:
	return fposmod(_carrier_angle * float(ring_teeth) / PINION_TEETH, TAU)


func spider_spin() -> float:
	return _spider_angle


func part_count() -> int:
	return get_child_count()
