extends RefCounted

# Drawn shift linkage, pedal to drum: rod, spindle arm, spindle, claw on the drum pins, star plate on the drum end,
# sprung stopper arm with its roller, and the spindle return spring. Every size here is an estimate, not a measured part.
# The pedal and spindle arms are equal and parallel (a parallelogram), so the spindle turns by the pedal's angle.
# The R1M's lever and shaft arms differ (FootrestR1M), so there the spindle's angle is solved from the rod's length.
# The drum still follows the selected gear (GearboxSelector), so a shift the dogs refuse strokes the claw and nothing else.

const Revolved := preload("res://scripts/model/parts/revolved_mesh.gd")
const Selector := preload("res://scripts/model/bike/gearbox_selector.gd")
const ARM := 0.16 # spindle arm and pedal arm length, scene units
const PEDAL_ARM_INSET := 0.1 # pedal arm, inboard of the pedal pivot's centre
const SPINDLE_RADIUS := 0.022
const SPINDLE_DROP := 0.51 # spindle axis below the gear shafts
const SPINDLE_BACK := 0.14 # spindle axis behind the drum axis
const STACK_SPINDLE := Vector2(1.30, -0.10) # (up, forward) of the output shaft on a stacked gearbox, from the same cutaways as the drum
# The star cam's outline, proportions taken from the owner's reference photos (not measured parts): six rounded
# lobes, a valley per gear, and a narrow neutral notch cut into the tip between 1st and 2nd.
const STAR_TIP := 0.092
const STAR_VALLEY := 0.070 # 0.76 of the tip
const NOTCH_BOTTOM := 0.072
const NOTCH_HALF := 0.262 # 15 degrees either side of neutral
const STAR_BORE := 0.012
const STAR_THICKNESS := 0.012
const PIN_CIRCLE := 0.045
const ROLLER := 0.013
const STOPPER_AZIMUTH := PI # in the (y, z) plane from the drum axis: straight down

var spindle: Node3D # turns with the pedal
var rod: Node3D # pedal to spindle arm; built by connect_pedal
var roller: MeshInstance3D
var stopper_arm: MeshInstance3D
var _parent: Node3D
var _selector: Selector
var _drum_yz: Vector2 # (y, z)
var _spindle_yz: Vector2
var _stopper_pivot: Vector2
var _ends: Vector2 # the spindle's two ends along X
var _steel: Material
var _lever := Vector3.ZERO # an unequal linkage: the pedal's pivot and its ball from there
var _ball := Vector3.ZERO
var _arm := Vector3.ZERO # the spindle's ball, from its axis
var _arm_length: float
var _rest_angle: float # stopper arm, seated in a gear's valley
var _swing: float # which way round the pivot lifts the roller off the star
var _seated_at := NAN


static func spindle_drop(drive_sweep: float) -> float:
	# Keep the whole stub below the lower chain wrap, including plate ends.
	return maxf(SPINDLE_DROP, drive_sweep + SPINDLE_RADIUS + 0.005)


# Shaft places are (y, z).
static func spindle_yz(main: Vector2, counter: Vector2, drive_sweep := 0.0) -> Vector2:
	if not is_equal_approx(main.x, counter.x):
		return counter + STACK_SPINDLE
	return Vector2(main.x - spindle_drop(drive_sweep), (main.y + counter.y) * 0.5 - SPINDLE_BACK)


# x_min, x_max: the end walls' inner faces; wall: their thickness.
func build(parent: Node3D, selector: Selector, main: Vector3, counter: Vector3, x_min: float, x_max: float, wall: float,
		steel: Material, fork_material: Material, drive_sweep := 0.0) -> void:
	_parent = parent
	_selector = selector
	_steel = steel
	var drum: Node3D = selector.drum
	_drum_yz = Vector2(drum.position.y, drum.position.z)
	_spindle_yz = spindle_yz(Vector2(main.y, main.z), Vector2(counter.y, counter.z), drive_sweep)
	var outer := x_max + wall
	# from the wall out: stopper arm, then the claw among the pins, then the star on their far ends
	var star_x := outer + 0.030
	var claw_x := outer + 0.015
	var pitch := selector.detent(0) * 2.0
	var star_face := star_x + STAR_THICKNESS * 0.5
	var brass := _finish(Color(0.72, 0.58, 0.26))
	var dark := _finish(Color(0.08, 0.08, 0.09))

	var half := STAR_THICKNESS * 0.5
	var section := PackedVector2Array([Vector2(STAR_BORE, -half), Vector2(STAR_TIP - 0.002, -half), Vector2(STAR_TIP, -half + 0.002),
		Vector2(STAR_TIP, half - 0.002), Vector2(STAR_TIP - 0.002, half), Vector2(STAR_BORE, half), Vector2(STAR_BORE, -half)])
	var cut := func(v: Vector3) -> Vector3:
		if Vector2(v.x, v.z).length() < 0.05:
			return v
		var k := star_radius_at(atan2(v.z, v.x)) / STAR_TIP
		return Vector3(v.x * k, v.y, v.z * k)
	Selector._round_part(drum, "DrumStar", Revolved.build(section, 0.0, TAU, 360, cut), Vector3(star_x - drum.position.x, 0, 0), steel)
	Selector._round_part(drum, "DrumStarBoss", Revolved.ring(0.03, 0.0, star_x - half - outer), Vector3((outer + star_x - half) * 0.5 - drum.position.x, 0, 0), steel)
	# outboard face: a raised, chamfered boss with a locating slot and dowel, then the washer and hex bolt
	var boss := PackedVector2Array([Vector2(STAR_BORE, -0.004), Vector2(0.056, -0.004), Vector2(0.060, 0.0), Vector2(0.060, 0.004),
		Vector2(STAR_BORE, 0.004), Vector2(STAR_BORE, -0.004)])
	# local -y faces +X once turned onto the shaft, so the chamfer is listed first
	Selector._round_part(drum, "StarBoss", Revolved.build(boss), Vector3(star_face + 0.004 - drum.position.x, 0, 0), steel)
	var boss_face := star_face + 0.008
	var clock := Vector2.from_angle(STOPPER_AZIMUTH) # over 1st gear's valley
	for piece in [["StarSlot", 0.022, 0.060, 0.0004, 0.016, dark], ["StarDowel", 0.026, 0.056, 0.003, 0.008, steel]]:
		var x: float = boss_face + float(piece[3]) * 0.5 - drum.position.x
		Selector._strut(drum, piece[0], Vector3(x, clock.x * piece[1], clock.y * piece[1]), Vector3(x, clock.x * piece[2], clock.y * piece[2]), piece[3], piece[4], piece[5])
		drum.get_child(drum.get_child_count() - 1).set_meta("part", piece[0])
	Selector._round_part(drum, "StarWasher", Revolved.ring(0.024, 0.0, 0.004), Vector3(boss_face + 0.002 - drum.position.x, 0, 0), brass)
	Selector._round_part(drum, "StarBolt", Revolved.ring(0.018, 0.0, 0.014, 0.0, TAU, 6), Vector3(boss_face + 0.011 - drum.position.x, 0, 0), brass)

	# the shift pins stand between the drum end and the star
	var toward := (_spindle_yz - _drum_yz).angle()
	for i in roundi(TAU / pitch):
		var at := Vector2.from_angle(toward + pitch * (i + 0.5)) * PIN_CIRCLE
		Selector._round_part(drum, "ShiftPin", Revolved.ring(0.006, 0.0, star_x - half - outer), Vector3((outer + star_x - half) * 0.5 - drum.position.x, at.x, at.y), steel)

	# spindle with its two-hook claw over the pins
	spindle = Node3D.new()
	spindle.name = "ShiftSpindlePivot"
	spindle.position = Vector3(0, _spindle_yz.x, _spindle_yz.y)
	parent.add_child(spindle)
	_ends = Vector2(x_min - wall - 0.02, claw_x + 0.07)
	Selector._round_part(spindle, "ShiftSpindle", Revolved.ring(SPINDLE_RADIUS, 0.0, _ends.y - _ends.x), Vector3((_ends.x + _ends.y) * 0.5, 0, 0), steel)
	Selector._round_part(spindle, "ShiftClawHub", Revolved.ring(0.034, 0.0, 0.012), Vector3(claw_x, 0, 0), steel)
	var reach := minf(pitch * 0.5, 0.7)
	for side in [-1.0, 1.0]:
		var hook := _drum_yz - _spindle_yz + Vector2.from_angle(toward + side * reach) * 0.064
		var tip := _drum_yz - _spindle_yz + Vector2.from_angle(toward + side * reach) * 0.052
		Selector._strut(spindle, "ShiftClaw%d" % (side + 2), Vector3(claw_x, 0, 0), Vector3(claw_x, hook.x, hook.y), 0.012, 0.018, fork_material)
		Selector._strut(spindle, "ShiftHook%d" % (side + 2), Vector3(claw_x, hook.x, hook.y), Vector3(claw_x, tip.x, tip.y), 0.012, 0.012, fork_material)

	# return spring round the spindle, its two legs either side of a pin in the case
	# shortcut: the coils are stacked rings, not a swept helix; sweep one if the spring is ever shown close up.
	var spring_x := claw_x + 0.022
	for i in 4:
		Selector._round_part(parent, "ReturnSpring", Revolved.ring(0.036, 0.028, 0.006), Vector3(spring_x + i * 0.008, _spindle_yz.x, _spindle_yz.y), steel)
	Selector._round_part(parent, "SpringAnchor", Revolved.ring(0.008, 0.0, spring_x + 0.03 - outer), Vector3((outer + spring_x + 0.03) * 0.5, _spindle_yz.x + 0.058, _spindle_yz.y), steel)
	for side in [-1.0, 1.0]:
		Selector._strut(parent, "SpringLeg%d" % (side + 2), Vector3(spring_x + 0.012, _spindle_yz.x + 0.03, _spindle_yz.y + side * 0.011),
			Vector3(spring_x + 0.012, _spindle_yz.x + 0.07, _spindle_yz.y + side * 0.011), 0.006, 0.006, steel)

	# stopper arm: pivots on the case, its roller sits in the star's notch for the selected gear
	_stopper_pivot = _drum_yz + Vector2(-0.11, 0.11)
	Selector._round_part(parent, "StopperPivot", Revolved.ring(0.012, 0.0, 0.022), Vector3(outer + 0.011, _stopper_pivot.x, _stopper_pivot.y), steel)
	for i in 3:
		Selector._round_part(parent, "StopperSpring", Revolved.ring(0.019, 0.013, 0.004), Vector3(outer + 0.008 + i * 0.005, _stopper_pivot.x, _stopper_pivot.y), steel)
	var seat := _drum_yz + Vector2.from_angle(STOPPER_AZIMUTH) * (STAR_VALLEY + ROLLER)
	_arm_length = seat.distance_to(_stopper_pivot)
	_rest_angle = (seat - _stopper_pivot).angle()
	_swing = signf(Vector2.from_angle(_rest_angle + PI * 0.5).dot(seat - _drum_yz))
	# the roller is long enough to reach from the arm, behind the claw, out to the star
	var roller_end := star_x + half
	roller = Selector._round_part(parent, "StopperRoller", Revolved.ring(ROLLER, 0.0, roller_end - outer - 0.002), Vector3((outer + 0.002 + roller_end) * 0.5, seat.x, seat.y), fork_material)
	Selector._strut(parent, "StopperArm", Vector3(outer + 0.003, _stopper_pivot.x, _stopper_pivot.y), Vector3(outer + 0.003, seat.x, seat.y), 0.005, 0.018, fork_material)
	stopper_arm = parent.get_child(parent.get_child_count() - 1)
	_seated_at = NAN
	follow_drum()


static func _finish(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.7
	material.roughness = 0.4
	return material


# Star outline radius at a drum-local azimuth.
func star_radius_at(azimuth: float) -> float:
	var pitch := _selector.detent(0) * 2.0
	var turn := STOPPER_AZIMUTH - azimuth # the drum angle that brings this point under the roller
	var u := absf(wrapf(turn, -pitch * 0.5, pitch * 0.5)) / (pitch * 0.5)
	var radius := lerpf(STAR_VALLEY, STAR_TIP, 0.5 - 0.5 * cos(PI * u))
	var off := absf(wrapf(turn - _selector.detent(0), -PI, PI)) / NOTCH_HALF
	if off < 1.0:
		radius = minf(radius, lerpf(NOTCH_BOTTOM, STAR_TIP, off * off))
	return radius


# How far the roller centre at `at` sits from the outline; negative inside the star.
func _clearance(at: Vector2, drum_angle: float) -> float:
	var rel := at - _drum_yz
	var local := rel.angle() - drum_angle
	if rel.length() < star_radius_at(local):
		return -1.0
	var nearest := INF
	for i in range(-40, 41):
		var a := local + i * 0.006
		nearest = minf(nearest, rel.distance_squared_to(Vector2.from_angle(a + drum_angle) * star_radius_at(a)))
	return sqrt(nearest)


# The roller rides the star: the arm swings about its pivot until the roller just touches the outline.
func follow_drum() -> void:
	var drum_angle: float = _selector.drum.rotation.x
	if drum_angle == _seated_at:
		return
	_seated_at = drum_angle
	var inside := -0.3
	var outside := 0.6
	for i in 14:
		var mid := (inside + outside) * 0.5
		var centre := _stopper_pivot + Vector2.from_angle(_rest_angle + _swing * mid) * _arm_length
		if _clearance(centre, drum_angle) < ROLLER:
			inside = mid
		else:
			outside = mid
	var angle := _rest_angle + _swing * outside
	var at := _stopper_pivot + Vector2.from_angle(angle) * _arm_length
	roller.position = Vector3(roller.position.x, at.x, at.y)
	var middle := _stopper_pivot.lerp(at, 0.5)
	stopper_arm.position = Vector3(stopper_arm.position.x, middle.x, middle.y)
	stopper_arm.rotation.x = angle


# The arm and rod outside the case. pedal: the shift pedal's pivot, in the gearbox's space.
func connect_pedal(pedal: Vector3, ball := Vector3.ZERO) -> void:
	var side := 1.0 if pedal.x >= 0.0 else -1.0
	if ball != Vector3.ZERO:
		_lever = pedal
		_ball = ball
		_arm = RearR1M.at(Vector3.ZERO, 0.0, FootrestR1M.SHAFT_ARM)
		var from_x := _ends.y if side > 0.0 else _ends.x
		Selector._round_part(spindle, "ShiftStub", Revolved.ring(SPINDLE_RADIUS, 0.0, absf(pedal.x - from_x) + 0.07), Vector3((pedal.x + from_x + side * 0.07) * 0.5, 0, 0), _steel)
		FootrestR1M.build_shaft_arm(spindle, pedal.x, _arm, _steel)
		rod = Node3D.new()
		rod.name = "ShiftRod"
		_parent.add_child(rod)
		FootrestR1M.build_rod(rod, _rod_length(), _steel)
		set_angle(0.0)
		return
	var arm_x := pedal.x - side * PEDAL_ARM_INSET
	var end := _ends.y if side > 0.0 else _ends.x
	Selector._round_part(spindle, "ShiftStub", Revolved.ring(SPINDLE_RADIUS, 0.0, absf(arm_x - end)), Vector3((arm_x + end) * 0.5, 0, 0), _steel)
	Selector._strut(spindle, "ShiftArm", Vector3(arm_x, 0, 0), Vector3(arm_x, -ARM, 0), 0.022, 0.035, _steel)
	rod = Node3D.new()
	rod.name = "ShiftRod"
	_parent.add_child(rod)
	var from := Vector3(arm_x, _spindle_yz.x - ARM, _spindle_yz.y)
	var to := Vector3(arm_x, pedal.y - ARM, pedal.z)
	Selector._strut(rod, "Rod", from, to, 0.02, 0.02, _steel)
	for at in [from, to]:
		Selector._round_part(rod, "RodEnd", Revolved.ring(0.028, 0.0, 0.03), at, _steel)


func _rod_length() -> float:
	return (Vector3(_lever.x, _spindle_yz.x, _spindle_yz.y) + _arm).distance_to(_lever + _ball)


# Where the rod's length lets the spindle's arm meet the lever's ball: two circles crossing, the one nearest rest.
func _solve_unequal(angle: float) -> void:
	var axis := Vector3(_lever.x, _spindle_yz.x, _spindle_yz.y)
	var low := _lever + _ball.rotated(Vector3.RIGHT, angle)
	var d := low - axis
	var length := _rod_length()
	var reach := acos(clampf((_arm.length_squared() + d.length_squared() - length * length) / (2.0 * _arm.length() * d.length()), -1.0, 1.0))
	var toward := atan2(d.z, d.y)
	var rest := atan2(_arm.z, _arm.y)
	var a := wrapf(toward + reach - rest, -PI, PI)
	var b := wrapf(toward - reach - rest, -PI, PI)
	spindle.rotation.x = a if absf(a) < absf(b) else b
	var top := axis + _arm.rotated(Vector3.RIGHT, spindle.rotation.x)
	rod.position = top
	rod.quaternion = Quaternion(Vector3.DOWN, top.direction_to(low))


func set_angle(angle: float) -> void:
	if _ball != Vector3.ZERO:
		_solve_unequal(angle)
		return
	spindle.rotation.x = angle
	if rod != null:
		rod.position = Vector3(0, ARM * (1.0 - cos(angle)), -ARM * sin(angle))
