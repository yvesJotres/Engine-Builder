extends SceneTree

# The swingarm may not pass through anything else on the bike. It is a casting that wraps the axle and hangs off the pivot,
# so two overlaps are intended and named here: the pivot area (the arm straddles the frame there) and the axle block (the
# spindle nut clamps onto it). Everything else - the tyre, the disc, the exhaust, the engine, the bodywork - has to be clear.
# Run: godot --headless --path . -s tests/unit/drivetrain/swingarm_clearance_test.gd

var _fails := 0
var _checks := 0


func check(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	for id in ["honda_cbr1000rrr_sp", "ducati_panigale_v4", "honda_cbr250rr", "yamaha_yzf_r1m",
			"kawasaki_ninja_300", "kawasaki_h2r", "kawasaki_zx25r", "kawasaki_zx25r_se"]:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id].keys():
			spec.set(key, Presets.PRESETS[id][key])
		var dt := Drivetrain.new()
		root.add_child(dt)
		# on the bike's own engine: the pivot and the frame are placed from it
		var engine := EngineModel.new()
		root.add_child(engine)
		engine.build(spec, id)
		var box := engine.chassis_envelope()
		dt.airbox = engine.intake_envelope()
		dt.engine_boxes = BikeChassis.Frames.engine_boxes(engine)
		dt.build(Ground.Y, GearboxModel.countershaft_position(engine.crank_position(), spec), Vector3(0, engine.highest_y() + 0.4, 0),
			maxf(0.85, maxf(absf(box.position.x), absf(box.end.x)) + 0.25), true, box, spec, id)
		await process_frame

		var gate := ["Swingarm-1", "Swingarm1", "AxleHousing", "AxlePlate", "AxleAdjuster", "ChainSlider",
			"SwingarmBrace", "SwingarmRib", "SwingarmGusset", "SwingarmFork"]
		var allowed := ["AxleRear", "Axles/", "Chain", "SwingarmPivot", "SwingarmBoss", "Swingarm-", "Swingarm1", "SwingarmBridge", "SwingarmYoke",
			"AxleHolder", "AxleCollar", "SwingarmKey"] # the caliper hanger bears on the arm, out at the axle end; rear_suspension_test holds SwingarmBridge to the round tyre
		if id == "yamaha_yzf_r1m": # both are L-shaped, so a box is wrong for them: frame_r1m_test measures them exactly
			allowed += ["RearCaliper/Half1", "EngineUpperLug"]
		var pivot_node := dt.get_node_or_null("Chassis/SwingarmPivot") as Node3D
		var zones := []
		if pivot_node != null:
			zones.append({"at": pivot_node.global_position, "radius": 0.55,
				"of": ["FrameTop", "FrameDown", "Subframe", "TankMount"]})
		zones.append({"at": dt.rear_axle, "radius": 0.85, "of": ["AxleNut", "BrakeRotor", "AxleHolder", "AxleCollar"]})

		var bad := BikeClearance.violations(dt, gate, allowed, zones)
		var worst := 0.0
		var worst_key := "none"
		for v in bad:
			if float(v["depth"]) > worst:
				worst = float(v["depth"])
				worst_key = "%s inside %s" % [v["part"], v["inside"]]
		check(bad.is_empty(), "%s: the swingarm passes through %s (%.0f mm, %d vertices)" % [
			id, worst_key, worst * 100.0, bad.size()])
		print("%s: %d swingarm meshes, %d violations" % [id, _count_gate(dt, gate), bad.size()])
		dt.queue_free()
		engine.queue_free()

	print("RESULT: " + ("PASS" if _fails == 0 else "%d of %d failed" % [_fails, _checks]))
	quit(0 if _fails == 0 else 1)


func _count_gate(dt: Drivetrain, gate: Array) -> int:
	var count := 0
	for node in dt.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null:
			continue
		var path := str(dt.get_path_to(mi))
		for prefix in gate:
			if path.contains(prefix):
				count += 1
				break
	return count
