extends SceneTree

# The single-sided rule. One cast arm carries the wheel, so everything that drives or stops the wheel is on the ARM side:
# chain, rear sprocket, the arm itself, the rear disc and its caliper. The open side shows a clean wheel face and the hub
# nut, and nothing else. The side is DERIVED from the chain plane (the preset's `chain_side`), so a preset that mirrors the
# chain moves the brake with it - there is no hardcoded -1.0 behind this. Double-sided presets are untouched: an arm on each
# side and the rear disc on the left, exactly as before.
# The rider's feet are NOT part of that rule: the rear brake pedal and its master cylinder are always the rider's right
# (world -x) and the gear lever always the rider's left, whichever side the disc ends up on
# (BikeChassis.REAR_BRAKE_PEDAL_SIDE). Section 2 checks this for both chain directions.
# Run: godot --headless --path . -s tests/unit/drivetrain/single_sided_test.gd

var _fails := 0
var _checks := 0


func check(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _spec(id: String) -> EngineSpec:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[id].keys():
		spec.set(key, Presets.PRESETS[id][key])
	return spec


# the way the game builds it (same call as tests/unit/drivetrain/swingarm_clearance_test.gd)
func _build(spec: EngineSpec, id: String) -> Drivetrain:
	var dt := Drivetrain.new()
	root.add_child(dt)
	dt.build(Ground.Y, Vector3(0.0, 0.9, -0.5), Vector3(0.0, 4.0, -1.0), 1.1, true, AABB(), spec, id)
	return dt


func _side(x: float) -> int:
	return 1 if x > 0.0 else -1


# The bike faces +Z (drivetrain puts the front wheel at axle.z + wheelbase), so world +X is the RIDER's LEFT and world -X
# the rider's right. The checks below work in world signs; the labels print rider words so a photo can be read against them.
func _words(side: int) -> String:
	return "rider-left(+x)" if side > 0 else "rider-right(-x)"


# the arm nodes are named Swingarm-1 / Swingarm1 (BikeSwingarm); bosses, housings and the pivot tube are not arms.
func _arm_sides(dt: Drivetrain) -> Array:
	var out: Array = []
	var chassis := dt.get_node_or_null("Chassis")
	if chassis == null:
		return out
	for child in chassis.get_children():
		if child.name == "Swingarm-1":
			out.append(-1)
		elif child.name == "Swingarm1":
			out.append(1)
	out.sort()
	return out


func _rotor_side(dt: Drivetrain) -> int:
	# an authored rotor scene replaces the procedural one and hides it, so read whichever is drawn
	for node in dt._wheel_pivot.get_children():
		if node.name in ["BrakeRotor", "AuthoredRotor"] and node.visible:
			return _side((node as Node3D).position.x)
	return 0


func _caliper_side(dt: Drivetrain) -> int:
	var caliper := dt.get_node_or_null("BrakeHardware/RearCaliper") as Node3D
	return 0 if caliper == null else _side(caliper.position.x)


func _nut_side(dt: Drivetrain) -> int:
	var nut := dt.get_node_or_null("Axles/RearAxleNut") as Node3D
	return 0 if nut == null else _side(nut.position.x)


# The rider's feet do not move with the disc: brake = right foot (world -x), gear lever = left foot (world +x), on every
# preset, whichever side the chain, the arm and therefore the disc sit on. -999 if a pedal is missing (a failed check, not
# a silent pass).
func _brake_pedal_x(dt: Drivetrain) -> float:
	var pedal := dt.get_node_or_null("FootControls/RearBrakePedal") as Node3D
	return -999.0 if pedal == null else pedal.position.x


func _shift_pedal_x(dt: Drivetrain) -> float:
	var pedal := dt.get_node_or_null("FootControls/ShiftPedal") as Node3D
	return -999.0 if pedal == null else pedal.position.x


# the rear master cylinder works the pedal, so it belongs on the pedal side, not the disc side
func _rear_master_x(dt: Drivetrain) -> float:
	var master := dt.get_node_or_null("BrakeHardware/RearMasterCylinder") as Node3D
	return -999.0 if master == null else master.position.x


func _check_pedals(dt: Drivetrain, tag: String) -> void:
	check(_brake_pedal_x(dt) < 0.0, "%s: the rear brake pedal stays on the rider's right (x=%.3f)" % [tag, _brake_pedal_x(dt)])
	check(_shift_pedal_x(dt) > 0.0, "%s: the shift pedal stays on the rider's left (x=%.3f)" % [tag, _shift_pedal_x(dt)])
	check(_rear_master_x(dt) < 0.0, "%s: the rear master cylinder sits above the brake pedal (x=%.3f)" % [tag, _rear_master_x(dt)])


func _init() -> void:
	await process_frame

	# 1. every preset: the rule, whichever way its chain runs
	for id in Presets.PRESETS:
		var spec := _spec(id)
		var single := spec.swingarm_style == "single_sided"
		var dt := _build(spec, id)
		var arm := _side(dt._chain_x)
		var rotor := _rotor_side(dt)
		var caliper := _caliper_side(dt)
		var nut := _nut_side(dt)
		var arms := _arm_sides(dt)
		if single:
			print("%s: single-sided -> chain %s, arm %s, rotor %s, caliper %s, hub nut %s" % [
				id, _words(arm), arms, _words(rotor), _words(caliper), _words(nut)])
			check(arms == [arm], "%s: one arm, on the chain side %d (found %s)" % [id, arm, arms])
			check(rotor == arm, "%s: the rear disc is on the arm/chain side, not the open side" % id)
			check(caliper == arm, "%s: the rear caliper is on the arm/chain side" % id)
			check(nut == -arm, "%s: the hub nut is on the open side, opposite the arm" % id)
			check(_arm_sides_without(dt, arm).is_empty(), "%s: the open side carries no arm hardware" % id)
			check(_chain_gap_clear(dt), "%s: the chain runs in the gap, not through the casting" % id)
			# the disc moved with the arm; the rider's right foot did not. Only meaningful when the arm is on the rider's
			# left: then the disc and the brake pedal are legitimately on OPPOSITE sides, which no hardcoded coupling allows.
			if arm > 0:
				check(_side(_brake_pedal_x(dt)) == -arm,
					"%s: disc on the arm side %s but the brake pedal stays on %s" % [id, _words(rotor), _words(-arm)])
		else:
			check(arms == [-1, 1], "%s: double-sided keeps an arm each side (found %s)" % [id, arms])
			check(rotor == -1, "%s: the double-sided rear disc stays on %s" % [id, _words(-1)])
			check(caliper == -1, "%s: the double-sided rear caliper stays on %s" % [id, _words(-1)])
		_check_pedals(dt, id)
		dt.queue_free()

	# 2. the rule is derived: move the chain of the same single-sided preset and the brake moves with the arm
	for want in ["left", "right"]:
		var spec := _spec("ducati_panigale_v4")
		spec.swingarm_style = "single_sided"
		spec.chain_side = want
		var dt := _build(spec, "ducati_panigale_v4")
		var expected := 1 if want == "left" else -1 # rider's left is world +x: the bike faces +z
		print("ducati_panigale_v4 chain_side=%s -> chain %s, arm %s, rotor %s, caliper %s, hub nut %s" % [
			want, _words(_side(dt._chain_x)), _arm_sides(dt), _words(_rotor_side(dt)), _words(_caliper_side(dt)),
			_words(_nut_side(dt))])
		check(_side(dt._chain_x) == expected, "chain_side %s puts the chain plane on %s" % [want, _words(expected)])
		check(_arm_sides(dt) == [expected], "chain_side %s puts the single arm on %s" % [want, _words(expected)])
		check(_rotor_side(dt) == expected, "chain_side %s moves the rear disc with the arm, to %s" % [want, _words(expected)])
		check(_caliper_side(dt) == expected, "chain_side %s moves the caliper with the arm, to %s" % [want, _words(expected)])
		check(_nut_side(dt) == -expected, "chain_side %s leaves the hub nut alone on the open side %s" % [want, _words(-expected)])
		_check_pedals(dt, "ducati_panigale_v4 chain_side=%s" % want)
		print("  pedals: RearBrakePedal.x=%.3f ShiftPedal.x=%.3f RearMasterCylinder.x=%.3f" % [
			_brake_pedal_x(dt), _shift_pedal_x(dt), _rear_master_x(dt)])
		dt.queue_free()

	# 3. the shipped preset matches the factory photo: everything works on the rider's left, the show side is clean
	var ducati := _spec("ducati_panigale_v4")
	ducati.swingarm_style = "single_sided"
	ducati.chain_side = "left"
	var panigale := _build(ducati, "ducati_panigale_v4")
	check(_side(panigale._chain_x) == 1,
		"the Panigale's chain and one arm are on the rider's left, as Ducati builds it (%s)" % _words(_side(panigale._chain_x)))
	check(_rotor_side(panigale) == 1, "the Panigale's rear disc is behind the arm, on the rider's left")
	check(_nut_side(panigale) == -1, "the Panigale's open wheel face and hub nut are on the rider's right")
	_check_pedals(panigale, "ducati_panigale_v4 as shipped")
	print("as shipped: rotor %s, caliper %s, hub nut %s, brake pedal x=%.3f, shift pedal x=%.3f" % [
		_words(_rotor_side(panigale)), _words(_caliper_side(panigale)), _words(_nut_side(panigale)),
		_brake_pedal_x(panigale), _shift_pedal_x(panigale)])
	panigale.queue_free()

	print("RESULT: " + ("PASS (%d checks)" % _checks if _fails == 0 else "FAIL: %d of %d failed" % [_fails, _checks]))
	quit(0 if _fails == 0 else 1)


# every arm-side-tagged node (arm, boss, axle housing, plate, adjuster) that is NOT on `arm`: the open face has to be clean
func _arm_sides_without(dt: Drivetrain, arm: int) -> Array:
	var out: Array = []
	var chassis := dt.get_node_or_null("Chassis")
	if chassis == null:
		return out
	for child in chassis.get_children():
		var n := str(child.name)
		for prefix in ["SwingarmBoss", "AxleHousing", "AxlePlate", "AxleAdjuster"]:
			# the tag is the whole suffix: "-1" ends with "1" too, so match the exact name, not a suffix
			if n == prefix + str(-arm):
				out.append(n)
	return out


# A swingarm passes OUTSIDE the chain: at the axle end the casting's inner face has to be outboard of the chain's outer
# face. A single-sided arm is wider than either arm of a pair, so this is the check that catches a fat casting eating the gap.
func _chain_gap_clear(dt: Drivetrain) -> bool:
	var arm := dt.get_node_or_null("Chassis/Swingarm%s" % str(int(_side(dt._chain_x)))) as MeshInstance3D
	if arm == null:
		return false
	var need := absf(dt._chain_x) + Drivetrain.CHAIN_OUTER_FACE
	var inner := INF
	for v in arm.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var p: Vector3 = arm.global_transform * v
		if absf(p.z - dt.rear_axle.z) < 0.30:
			inner = minf(inner, absf(p.x))
	return inner >= need - 0.001
