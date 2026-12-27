extends SceneTree

# The CBR250RR (MC51, 2017-2020) front master kit: the master casting and its mounting ears, the separate holder under
# them, the tall lever pivot post, the cap and the oil bolt. The parts catalogue F-5-10 (2020) gives the assembly; the
# sources and estimated dimensions are in docs/brake_references.md.
# Run: godot --headless --path . -s tests/unit/drivetrain/cbr250rr_master_test.gd

var _fails := 0
var _checks := 0


func check(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	for id in ["honda_cbr250rr", "honda_cbr250rr_2020"]:
		_build(id)
	for id in ["honda_cbr250rr_mc14", "honda_cbr250rr_sp_qs"]:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		check(spec.front_master_model == "generic", "%s: left on the generic master until its own part is sourced" % id)
	print("RESULT: " + ("PASS (%d checks)" % _checks if _fails == 0 else "%d of %d failed" % [_fails, _checks]))
	quit(1 if _fails > 0 else 0)


func _build(id: String) -> void:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[id]:
		spec.set(key, Presets.PRESETS[id][key])
	var bike := Drivetrain.new()
	root.add_child(bike)
	bike.build(Ground.Y, Vector3.ZERO, Vector3(0.0, 4.0, 0.0), 1.5, spec.abs_hardware(), AABB(), spec, id)
	var bar: Array = BikeCockpit.clip_on(bike, bike._head, -1.0)
	var dir: Vector3 = bar[2]
	var grip: Vector3 = bar[3]
	var brakes := bike.get_node("BrakeHardware")
	var master := brakes.get_node_or_null("FrontMasterCylinder") as Node3D
	var body := brakes.get_node_or_null("FrontMasterCylinder/Body") as Node3D
	var reservoir := brakes.get_node_or_null("FrontReservoir") as Node3D
	var clamp := brakes.get_node_or_null("FrontMasterClamp") as Node3D
	var pivot := brakes.get_node_or_null("FrontMasterPivot") as Node3D
	var banjo := brakes.get_node_or_null("FrontMasterBanjo") as Node3D
	var lever := bike.get_node_or_null("Cockpit/FrontBrakeLever") as Node3D
	check(master != null and body != null, "%s: the CBR250RR master and its body exist" % id)
	check(reservoir != null and clamp != null and pivot != null and banjo != null, "%s: reservoir, clamp, pivot and banjo" % id)
	if master == null or body == null or reservoir == null or clamp == null or pivot == null or banjo == null or lever == null:
		bike.free()
		return
	check(brakes.has_node("FrontReservoirCap"), "%s: the reservoir has its cap" % id)
	check(brakes.has_node("FrontReservoirScrew0") and brakes.has_node("FrontReservoirScrew1"), "%s: two cap screws" % id)
	check(brakes.has_node("FrontMasterPivotArm"), "%s: the pivot arm reaches the body" % id)
	check(brakes.has_node("FrontMasterPivotPost"), "%s: the tall pivot post exists" % id)
	check(brakes.has_node("FrontMasterMountEar0") and brakes.has_node("FrontMasterMountEar1"), "%s: the master has its two mounting ears" % id)
	check(brakes.has_node("FrontMasterHolderBolt0") and brakes.has_node("FrontMasterHolderBolt1"), "%s: the two 6x22 holder bolts exist" % id)
	check(brakes.has_node("FrontMasterBanjoBolt") and brakes.has_node("FrontMasterBanjoWasherTop") and brakes.has_node("FrontMasterBanjoWasherBottom"),
		"%s: the oil bolt and its two washers exist" % id)
	check(lever.has_node("LeverEye"), "%s: the lever has its eye on the pivot post" % id)
	# the holder is on the bar under the mounting ears, the body is above it, and the reservoir is above the body
	var clamp_offset: Vector3 = clamp.global_position - grip
	check(absf(clamp_offset.dot(dir) + 0.225) < 0.002, "%s: the holder is 22.5 mm inboard of the grip (%.1f mm)" % [id, -clamp_offset.dot(dir) * 100.0])
	check(lever.global_position.y > grip.y + 0.30, "%s: the brake lever sits up on the pivot post (%.0f mm above the bar)" % [id, (lever.global_position.y - grip.y) * 100.0])
	var above_bar := body.global_position - (grip - dir * (body.global_position - grip).dot(dir))
	check(above_bar.y > 0.20, "%s: the body clears the bar (%.1f mm above)" % [id, above_bar.y * 100.0])
	check(reservoir.global_position.y > body.global_position.y + 0.15,
		"%s: the reservoir stands on the body (%.1f mm above)" % [id, (reservoir.global_position.y - body.global_position.y) * 100.0])
	# the pivot boss lines up with the brake lever's pivot; the boss has the hole the cockpit bolt goes through
	check(absf(pivot.global_position.x - lever.global_position.x) < 0.005
		and absf(pivot.global_position.z - lever.global_position.z) < 0.005,
		"%s: the pivot boss is under the brake lever's pivot" % id)
	check(absf(lever.global_position.y - pivot.global_position.y) < 0.12,
		"%s: the lever's pivot height is inside the boss" % id)
	# the banjo is at the inboard end, well inboard of the pivot
	var banjo_inboard: float = -(banjo.global_position - lever.global_position).dot(dir)
	check(banjo_inboard > 0.50, "%s: the banjo is inboard of the pivot (%.0f mm)" % [id, banjo_inboard * 100.0])
	check(banjo.global_position.y < body.global_position.y, "%s: the banjo sits below the body's centre" % id)
	check(banjo.global_position.y > grip.y + 0.10, "%s: the banjo eye clears the bar" % id)
	bike.free()
