extends SceneTree

# The 2017 YZF-R6 stock exhaust tail: the side silencer is at the measured R6 position, the 4-2-1 headers/catalyst are
# retained, and the silver shield, oval end and black valve housing are drawn. Sources: docs/exhaust_references.md.
# Run: godot --headless --path . -s tests/unit/exhaust/r6_exhaust_test.gd

const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")


func _init() -> void:
	await process_frame
	var built: Dictionary = await Scene.build(self, "yamaha_yzf_r6")
	var layout: ExhaustLayout = built.layout
	var engine: EngineModel = built.engine
	var fails := 0
	if not layout.r6:
		print("FAIL the R6 layout is not selected")
		fails += 1
	var can: ExhaustLayout.Pipe = null
	var tail: ExhaustLayout.Pipe = null
	var catalysts: Array[ExhaustLayout.Pipe] = []
	for pipe in layout.pipes:
		if pipe.kind == "muffler":
			can = pipe
		elif pipe.kind == "tail":
			tail = pipe
		elif pipe.kind == "catalyst":
			catalysts.append(pipe)
	if can == null or tail == null or catalysts.size() != 2:
		print("FAIL R6 twin catalyst, can or tail is missing (catalysts %d)" % catalysts.size())
		fails += 1
	else:
		var crank := engine.crank_position()
		var start := ExhaustR6.at(crank, ExhaustR6.CAN_X, ExhaustR6.CAN_FRONT.x, ExhaustR6.CAN_FRONT.y)
		var end := ExhaustR6.at(crank, ExhaustR6.CAN_X, ExhaustR6.CAN_REAR.x, ExhaustR6.CAN_REAR.y)
		if can.pts[0].distance_to(start) > 0.005:
			print("FAIL R6 can does not start at the measured front: %s vs %s" % [str(can.pts[0]), str(start)])
			fails += 1
		if can.pts[-1].distance_to(end) > 0.02:
			print("FAIL R6 can does not end at the measured rear: %s vs %s" % [str(can.pts[-1]), str(end)])
			fails += 1
		var expected_m := start.distance_to(end) / Units.M_TO_SCENE
		if absf(can.length_m() - expected_m) > 0.03:
			print("FAIL R6 can length %.1f mm, measured %.1f mm" % [can.length_m() * 1000.0, expected_m * 1000.0])
			fails += 1
		if tail.pts[-1].distance_to(can.pts[-1]) > 0.12:
			print("FAIL R6 tail is not recessed at the can end (%.1f mm)" % [tail.pts[-1].distance_to(can.pts[-1]) * 1000.0])
			fails += 1
	var exhaust_node: Node3D = built.exhaust
	for node_name in ["R6SilencerShield", "R6SilencerEnd", "R6SilencerHanger", "R6ValveHousing", "R6ValvePulley",
			"R6ExupCableClamp", "R6ExupServo", "R6ExupServoBracket", "R6CatalystBox", "R6CatalystHeatShield",
			"R6CatalystOutlet1", "R6CatalystOutlet2",
			"LambdaBoss", "LambdaBoss2", "SensorLead2", "R6BoxMount1Arm", "R6BoxMount2Arm"]:
		if exhaust_node.get_node_or_null(node_name) == null:
			print("FAIL R6 exhaust node missing: %s" % node_name)
			fails += 1
	if layout.balance_pipe.size() != 2:
		print("FAIL R6 header balance pipe is missing")
		fails += 1
	# BN6 4-2-1: outer primary pair (1/4) finishes on the lower stacked secondary, inner pair (2/3) on the
	# upper one, both on the centreline at the box-front inlets.
	var lower_ends := 0
	var upper_ends := 0
	var crank := engine.crank_position()
	var box_y := crank.y + ExhaustR6.BOX_CENTER_UP * Units.MM_TO_SCENE
	for pipe in layout.pipes:
		if pipe.kind == "primary":
			var end_pt: Vector3 = pipe.pts[-1]
			var outer := pipe.cyl == 0 or pipe.cyl == 3
			var want_y := box_y + (-ExhaustR6.PAIR_STACK_Y if outer else ExhaustR6.UPPER_STACK_Y) * Units.MM_TO_SCENE
			if absf(end_pt.x) > 0.02 or absf(end_pt.y - want_y) > 0.02:
				print("FAIL R6 primary %d pair merge is not on the stacked box-front inlet: %s" % [pipe.cyl + 1, str(end_pt)])
				fails += 1
			elif outer:
				lower_ends += 1
			else:
				upper_ends += 1
	if lower_ends != 2 or upper_ends != 2:
		print("FAIL R6 header pair merges are not the outer/inner stacked pairs (%d/%d)" % [lower_ends, upper_ends])
		fails += 1
	if exhaust_node.find_children("R6HeaderFlange*", "MeshInstance3D", true, false).size() < 4:
		print("FAIL R6 header flange plates are missing")
		fails += 1
	if catalysts.size() == 2:
		var lane_l: float = catalysts[0].pts[0].x
		var lane_r: float = catalysts[1].pts[0].x
		if absf(lane_l - lane_r) < 0.8:
			print("FAIL R6 catalyst lanes are not separated")
			fails += 1
	print("RESULT: " + ("PASS" if fails == 0 else "%d failed" % fails))
	built.world.queue_free()
	quit(1 if fails > 0 else 0)
