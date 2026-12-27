class_name CarDrivetrain
extends Node3D

# A car's own driveline and engine mounts, built in the car's frame (forward +z, up +y, rear axle at z = 0, a child of CarModel):
#   bellhousing and a closed gearbox case behind the engine; for a front engine a propshaft to the rear differential, for a mid
#   engine a transaxle whose case runs to the differential; for all-wheel drive a transfer case and a second shaft past the
#   engine to a front differential; half-shafts to the hubs; a brake disc on each wheel and a caliper on its upright; and a
#   cradle (two rails, a cross member, arms) that hangs the engine and gearbox case from.
# The disc, its carrier and the caliper are the bike's parts (BikeBrakes), sized up. Everything here is a plain shape: a closed
# case, not gears, and no suspension. Dimensions are estimates; see each preset's notes for the layout's sources.
#
# Each shaft and housing axis is recorded in `ends` (name -> [from, to]) so a test can check that every one meets the next.

const M := Units.M_TO_SCENE
const MM := Units.MM_TO_SCENE
# gearbox case radius and length, scene units, by type (estimates)
const CASE := {"automatic": Vector2(1.65, 5.5), "dual_clutch": Vector2(1.6, 6.0), "manual": Vector2(1.4, 4.2), "sequential": Vector2(1.0, 3.5)}
const BELL_R := 1.9
const BELL_LEN := 1.8
const SHAFT_R := 0.45
const JOINT_R := 0.65
const DIFF_R := 1.3
const DIFF_HALF := 1.5 # the differential housing's half length across the car
const HUB_R := 0.9
const HUB_LEN := 1.0 # how far the hub reaches in from the wheel's centre plane
const DISC_IN := 0.9 # the disc's plane, inboard of the wheel's centre plane
const UPRIGHT_IN := 0.45 # the upright's inner face, further inboard of the disc plane
const DISC_OF_RIM := 0.72 # disc radius as a share of the rim radius
const CALIPER_SCALE := 1.6 # the bike's caliper, sized up
const OVERLAP := 0.03 # parts that bolt together overlap by this much, so they touch

var ends := {}
var rail_x := 0.0 # the cradle rails' distance from the car's centre line: everything else outboard of the engine stays outside it
var shaft_x := 0.0 # the front shaft's distance from the centre line (all-wheel drive)
var _spins: Array[Dictionary] = []
var _diffs: Array[Dictionary] = [] # each: node (CarDifferential), front flag
var _final_drive := 1.0


# Every side word in the model is the rider's/driver's own side: the car, like the bike, faces +z, so world -x is the
# DRIVER's RIGHT and world +x the driver's left (BikeCockpit._rider_tag is the same rule on the bars). This is the one
# place every half-shaft, joint, hub, brake and cradle name gets its tag: it is the inverse of the `side` sign, so a
# part named ...Right... sits at x < 0. Spin never keys on the word — update() keys on the side sign.
static func _driver_tag(side: float, short := false) -> String:
	return ("R" if side < 0.0 else "L") if short else ("Right" if side < 0.0 else "Left")


func build(spec: EngineSpec, car: CarModel, engine: EngineModel) -> void:
	for child in get_children():
		child.queue_free()
	ends.clear()
	_spins.clear()
	_diffs.clear()
	_final_drive = maxf(spec.final_drive, 0.1)
	var steel := Materials.steel()
	var dark := CarModel._material(Color(0.12, 0.12, 0.13), 0.7, 0.3)
	var alu := CarModel._material(Color(0.62, 0.64, 0.67), 0.45, 0.6)
	var env := engine.chassis_envelope()
	var y_c := engine.crank_position().y
	var z_e := car.engine_z
	var z_r := z_e + env.position.x # the engine case's rear face (flywheel end)
	var z_f := z_e + env.end.x # and its front face
	var half_w := env.size.z * 0.5
	var rear := car.rear_axle
	var front := car.front_axle
	var drive := spec.drive_wheels
	var awd := drive == "awd"
	var front_engine := spec.engine_position == "front"
	var case_dims: Vector2 = CASE.get(spec.gearbox_housing, CASE["automatic"])
	rail_x = maxf(half_w, BELL_R) + 0.4
	shaft_x = rail_x + 0.9

	# bellhousing and the gearbox case, coaxial with the crank
	var bell_a := Vector3(0.0, y_c, z_r + OVERLAP)
	var bell_b := Vector3(0.0, y_c, z_r - BELL_LEN)
	_cyl("Bellhousing", bell_a, bell_b, BELL_R, alu)
	ends["bellhousing"] = [bell_a, bell_b]
	var case_a := Vector3(0.0, y_c, bell_b.z + OVERLAP)
	var case_end_z := case_a.z - case_dims.y if front_engine else rear.z
	var case_b := Vector3(0.0, y_c, case_end_z)
	_cyl("GearboxCase", case_a, case_b, case_dims.x, alu)
	ends["gearbox_case"] = [case_a, case_b]

	# the rear differential on the rear axle, with its pinion nose pointing forward
	var diff := Vector3(0.0, rear.y, rear.z)
	_differential("RearDifferential", diff, true, false)
	ends["rear_differential"] = [diff + Vector3(-DIFF_HALF, 0.0, 0.0), diff + Vector3(DIFF_HALF, 0.0, 0.0)]
	var take_off_z := case_b.z # where the drive leaves the gearbox
	if front_engine:
		var nose := diff + Vector3(0.0, 0.0, 1.9)
		_cyl("RearPinion", diff, nose, 0.8, alu)
		ends["rear_pinion"] = [diff, nose]
		var shaft_from := Vector3(0.0, y_c, case_b.z - OVERLAP)
		if awd:
			# the transfer case: a fat cylinder on the end of the gearbox case, with the propshaft leaving its far end
			var transfer_b := Vector3(0.0, y_c, case_b.z - 1.2)
			_cyl("TransferCase", Vector3(0.0, y_c, case_b.z + OVERLAP), transfer_b, 1.1, alu)
			ends["transfer_case"] = [Vector3(0.0, y_c, case_b.z + OVERLAP), transfer_b]
			shaft_from = transfer_b
			take_off_z = transfer_b.z
		_shaft("Propshaft", shaft_from, nose, SHAFT_R, steel, "prop")
		_ball("PropshaftJointA", shaft_from, JOINT_R, dark)
		_ball("PropshaftJointB", nose, JOINT_R, dark)
	# all-wheel drive: a cross shaft out of the case's side, a shaft forward past the engine, and a front differential off the centre
	var front_diff := Vector3(shaft_x, front.y, front.z)
	if awd:
		var link_y := y_c - 0.6
		var link_z := (take_off_z + OVERLAP) if front_engine else (case_a.z - 0.5)
		var link_from := Vector3(0.0, link_y, link_z)
		var link_to := Vector3(shaft_x, link_y, link_z)
		_cyl("FrontLink", link_from, link_to, SHAFT_R, steel)
		ends["front_link"] = [link_from, link_to]
		var front_nose := front_diff + Vector3(0.0, 0.0, -1.9)
		_shaft("FrontShaft", link_to, front_nose, SHAFT_R, steel, "prop")
		_ball("FrontShaftJointA", link_to, JOINT_R, dark)
		_ball("FrontShaftJointB", front_nose, JOINT_R, dark)
		_cyl("FrontPinion", front_diff, front_nose, 0.8, alu)
		ends["front_pinion"] = [front_diff, front_nose]
		_differential("FrontDifferential", front_diff, false, true)
		ends["front_differential"] = [front_diff + Vector3(-DIFF_HALF, 0.0, 0.0), front_diff + Vector3(DIFF_HALF, 0.0, 0.0)]

	# half-shafts, hubs, discs and calipers at the wheels
	var driven_rear := true
	var driven_front := awd or drive == "fwd"
	for info in car._wheel_info:
		var front_wheel: bool = info.front
		if front_wheel and not driven_front:
			_hub_only(info, steel)
		elif not front_wheel and not driven_rear:
			_hub_only(info, steel)
		else:
			var centre: Vector3 = info.centre
			var side: int = info.side
			var diff_centre := front_diff if front_wheel else diff
			var inner := diff_centre + Vector3(side * DIFF_HALF, 0.0, 0.0)
			var hub_start := Vector3(centre.x - side * HUB_LEN, centre.y, centre.z)
			var name_stem := ("Front" if front_wheel else "Rear") + _driver_tag(side)
			_shaft(name_stem + "Halfshaft", inner, hub_start, SHAFT_R, steel, "front_half" if front_wheel else "rear_half", float(side))
			_ball(name_stem + "InnerJoint", inner, JOINT_R, dark)
			_ball(name_stem + "OuterJoint", hub_start, JOINT_R, dark)
			_hub(info, name_stem, hub_start, steel)
		_brake(info, steel, dark)

	_cradle(env, y_c, z_e, z_r, z_f, half_w, case_a.z, case_b.z, case_dims.x, steel)


# A differential with its gears (CarDifferential) at `at`, its pinion toward +Z (rear) or -Z (front).
func _differential(part_name: String, at: Vector3, nose_forward: bool, front: bool) -> void:
	var d := CarDifferential.new()
	d.name = part_name
	d.position = at
	add_child(d)
	d.build(_final_drive, nose_forward)
	_diffs.append({"node": d, "front": front})


# a hub with nothing driving it (the undriven axle): a stub from the wheel's centre plane inboard
func _hub_only(info: Dictionary, steel: Material) -> void:
	var centre: Vector3 = info.centre
	var side: int = info.side
	_hub(info, ("Front" if info.front else "Rear") + _driver_tag(side), Vector3(centre.x - side * HUB_LEN, centre.y, centre.z), steel)


func _hub(info: Dictionary, name_stem: String, hub_start: Vector3, steel: Material) -> void:
	var centre: Vector3 = info.centre
	_cyl(name_stem + "Hub", hub_start + Vector3(info.side * OVERLAP, 0.0, 0.0), centre, HUB_R, steel)
	ends[name_stem + "_hub"] = [hub_start, centre]


# a disc on the wheel (it turns with it), a caliper on an upright reaching in from the hub
func _brake(info: Dictionary, steel: Material, dark: Material) -> void:
	var wheel: Node3D = info.node
	var side: int = info.side
	var rim: float = info.rim
	var disc_r := rim * DISC_OF_RIM
	var name_stem := ("Front" if info.front else "Rear") + _driver_tag(side)
	BikeBrakes.add_brake_rotor(wheel, -side * DISC_IN, disc_r, steel, dark, false, null, name_stem)
	var holder := Node3D.new()
	holder.name = name_stem + "CaliperHolder"
	holder.position = info.centre
	holder.scale = Vector3.ONE * CALIPER_SCALE
	add_child(holder)
	var disc_centre := Vector3(-side * DISC_IN / CALIPER_SCALE, 0.0, 0.0)
	BikeBrakes.add_radial_caliper(holder, name_stem + "Caliper", disc_centre, disc_r / CALIPER_SCALE, float(side), steel, dark, true)
	# the upright: from the hub, inboard of the disc, out along the caliper's radial line to its mounting ear
	var angle := deg_to_rad(BikeBrakes.CALIPER_ANGLE_DEG)
	var radial := Vector3(0.0, sin(angle), cos(angle))
	var centre: Vector3 = info.centre
	var inboard_x := centre.x - side * (DISC_IN + UPRIGHT_IN)
	var from := Vector3(inboard_x, centre.y, centre.z)
	var to := Vector3(inboard_x, centre.y, centre.z) + radial * disc_r
	_cyl(name_stem + "Upright", from, to, 0.28, dark)
	ends[name_stem + "_upright"] = [from, to]


# The cradle: two rails beside the engine and gearbox, a cross member across the front, arms bolted to the engine case and the
# gearbox case. It hangs from them; it does not reach the body.
func _cradle(env: AABB, _y_c: float, _z_e: float, z_r: float, z_f: float, half_w: float, case_a_z: float, case_b_z: float, case_r: float, steel: Material) -> void:
	var y_r := env.position.y + 0.4 # low on the case's side, so the exhaust primaries leaving the ports pass above the rails
	var cross_z := z_f + 0.6
	var arm_z_front := z_f - 0.9
	var arm_z_rear := z_r + 0.9
	var arm_z_case := (case_a_z + case_b_z) * 0.5
	var rail_back := arm_z_case - 0.45 # the rails end on the gearbox arm
	var rail_len := cross_z + 0.25 - rail_back
	var beam := 0.5
	for side in [-1.0, 1.0]:
		var rail_name := "CradleRail" + _driver_tag(side)
		_box(rail_name, Vector3(side * rail_x, y_r, rail_back + rail_len * 0.5), Vector3(beam, beam, rail_len), steel)
		# arms from the rail in to the engine case's side face, front and rear
		for arm_z in [arm_z_front, arm_z_rear]:
			var inner := half_w - 0.05
			var outer := rail_x - beam * 0.5 + OVERLAP
			_box("EngineMount%s%d" % [_driver_tag(side, true), int(arm_z * 10.0)], Vector3(side * (inner + outer) * 0.5, y_r, arm_z), Vector3(outer - inner, 0.5, 0.9), steel)
		# an arm to the gearbox case's side
		var g_inner := case_r - 0.05
		var g_outer := rail_x - beam * 0.5 + OVERLAP
		_box("GearboxMount" + _driver_tag(side, true), Vector3(side * (g_inner + g_outer) * 0.5, y_r, arm_z_case), Vector3(g_outer - g_inner, 0.5, 0.9), steel)
	_box("CradleCrossMember", Vector3(0.0, y_r, cross_z), Vector3(2.0 * rail_x, beam, beam), steel)


# A cylinder between two points, closed, along their line.
func _cyl(part_name: String, a: Vector3, b: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 24
	var node := MeshInstance3D.new()
	node.name = part_name
	node.mesh = mesh
	node.material_override = material
	node.transform = Transform3D(_axis_basis(b - a), (a + b) * 0.5)
	add_child(node)
	return node


# A shaft that turns: a pivot on its axis, with a key along it so the turning shows. kind picks the speed it turns at,
# side records which end of the car it belongs to (0 for the centre-line shafts) so a rear half-shaft can pick its wheel's
# speed by that sign — never by the Left/Right word in its name, which is a label, not geometry.
func _shaft(part_name: String, a: Vector3, b: Vector3, radius: float, material: Material, kind: String, side := 0.0) -> void:
	var pivot := Node3D.new()
	pivot.name = part_name
	var base := _axis_basis(b - a)
	pivot.transform = Transform3D(base, (a + b) * 0.5)
	add_child(pivot)
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 16
	var body := MeshInstance3D.new()
	body.name = "Shaft"
	body.mesh = mesh
	body.material_override = material
	pivot.add_child(body)
	var key_mesh := BoxMesh.new()
	key_mesh.size = Vector3(radius * 0.6, a.distance_to(b) * 0.8, radius * 0.6)
	var key := MeshInstance3D.new()
	key.name = "Key"
	key.mesh = key_mesh
	key.material_override = CarModel._material(Color(0.9, 0.4, 0.1), 0.5, 0.2)
	key.position = Vector3(radius * 0.9, 0.0, 0.0)
	pivot.add_child(key)
	_spins.append({"name": part_name, "pivot": pivot, "base": base, "kind": kind, "angle": 0.0, "side": side})
	ends[part_name] = [a, b]


func _ball(part_name: String, at: Vector3, radius: float, material: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	var node := MeshInstance3D.new()
	node.name = part_name
	node.mesh = mesh
	node.material_override = material
	node.position = at
	add_child(node)


func _box(part_name: String, at: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.name = part_name
	node.mesh = mesh
	node.material_override = material
	node.position = at
	add_child(node)


# The shafts turn with the wheels: the half-shafts at their wheel's speed, the propshafts at the final drive ratio times the
# rear wheels' (the gearbox's own ratio sits between the propshaft and the engine, in the closed case).
# The rear_left_turn / rear_right_turn pair is CarModel's axle-speed pair, passed positionally: index 0 (its left_turn)
# drives the world -x wheel — the part this file names ...Right... — and index 1 the +x wheel. Which word physics uses
# for those two speeds is the sim's business; the split here follows the side sign, not the name.
func update(rear_turn: float, front_turn: float, rear_left_turn := NAN, rear_right_turn := NAN) -> void:
	var left_turn := rear_turn if is_nan(rear_left_turn) else rear_left_turn
	var right_turn := rear_turn if is_nan(rear_right_turn) else rear_right_turn
	for spin in _spins:
		var turn := rear_turn
		match spin.kind:
			"prop":
				# the propshaft turns with the carrier, the mean of the two rear wheels
				turn = 0.5 * (left_turn + right_turn) * _final_drive
			"rear_half":
				# the -x wheel's speed for the -x shaft: keyed on the sign, so renaming the tags moves no spin
				turn = left_turn if float(spin.side) < 0.0 else right_turn
			"front_half":
				turn = front_turn
		spin.angle = fposmod(spin.angle + turn, TAU)
		(spin.pivot as Node3D).basis = (spin.base as Basis) * Basis(Vector3.UP, spin.angle)
	for d in _diffs:
		if d.front:
			(d.node as CarDifferential).advance(front_turn, front_turn)
		else:
			(d.node as CarDifferential).advance(left_turn, right_turn)


# How far a shaft has turned, radians, for the tests.
func shaft_angle(part_name: String) -> float:
	for spin in _spins:
		if spin.name == part_name:
			return spin.angle
	return NAN


func _axis_basis(direction: Vector3) -> Basis:
	var d := direction.normalized()
	if absf(d.dot(Vector3.UP)) > 0.9999:
		return Basis.IDENTITY if d.y > 0.0 else Basis(Vector3.RIGHT, PI)
	return Basis(Quaternion(Vector3.UP, d))
