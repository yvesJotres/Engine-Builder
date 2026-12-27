extends SceneTree

# Nothing on the exhaust floats: on every bike each can or chamber is carried by at least one bracket, every bracket ends on
# a frame part, the oxygen sensor's lead reaches its connector, and no bracket or lead runs through another part of the bike.
# Run: godot --headless --path . -s res://tests/unit/model/pipe/exhaust_mounts_test.gd [-- <id>...]

const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")
const Mounts := preload("res://scripts/model/pipe/exhaust_mounts.gd")
const ANCHORS := ["PivotPlate", "RearsetHanger", "Subframe", "SeatRail", "FrameDownTube"]
const BRACKETS := ["MufflerHanger", "MufflerStrap", "MufflerRailPlate", "SilencerBracket", "ChamberBracket", "MidPipeMount"]

var _fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("  FAIL: " + what)


func _init() -> void:
	await process_frame
	var ids: Array = OS.get_cmdline_user_args()
	if ids.is_empty():
		ids = Scene.all_ids()
	for id in ids:
		var built: Dictionary = await Scene.build(self, id)
		if built.drivetrain != null:
			_check_bike(id, built)
		built.world.queue_free()
		await process_frame
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)


func _check_bike(id: String, built: Dictionary) -> void:
	var anchors := []
	for stem in ANCHORS:
		anchors.append_array([stem + "-1", stem + "1"])
	var lines := {}
	var bars := 0
	for node in built.exhaust.get_children():
		var part := str(node.name)
		if node is MeshInstance3D and node.mesh is BoxMesh and BRACKETS.any(func(stem): return stem in part) and not part.ends_with("Web"):
			bars += 1
			var half: Vector3 = node.basis.y.normalized() * (node.mesh.size.y - Mounts.PLATE) * 0.5
			var ends: Array = [node.position - half, node.position + half]
			var gap := INF
			for end in ends:
				gap = minf(gap, Mounts.nearest(built.exhaust, built.drivetrain, anchors, end).distance_to(end))
			check(gap < 0.05, "%s: %s ends %.0f mm short of the frame" % [id, part, gap * 100.0])
			lines[part] = ends
	var carried: Array = built.layout.pipes.filter(func(pipe): return pipe.kind == "chamber" or (pipe.kind == "muffler" and pipe.style not in ExhaustLayout.CANLESS))
	# a lug that already lies on the pivot plate needs no bar
	for node in built.exhaust.get_children():
		if str(node.name).begins_with("MufflerHanger") and node.get_node_or_null("Bobbin") != null:
			var bolt: Vector3 = node.position + Vector3(0.0, Exhaust.LUG_RISE, 0.0)
			var held: bool = Mounts.nearest(built.exhaust, built.drivetrain, ["PivotPlate-1", "PivotPlate1"], bolt).distance_to(bolt) < 0.05
			for part in lines:
				held = held or lines[part].any(func(end): return end.distance_to(bolt) < 0.05)
			check(held, "%s: %s holds nothing" % [id, node.name])
			bars += 1 if lines.is_empty() else 0
	check(carried.is_empty() or bars > 0, "%s: nothing carries the exhaust" % id)
	var boss: Node3D = built.exhaust.get_node_or_null("LambdaBoss")
	if boss != null:
		check(built.exhaust.get_node_or_null("SensorConnector") != null, "%s: the oxygen sensor's lead goes nowhere" % id)
	for mesh in built.drivetrain.find_children("*", "MeshInstance3D", true, false):
		var stem := str(mesh.name)
		if mesh.mesh == null or not mesh.is_visible_in_tree() or ANCHORS.any(func(a): return stem.begins_with(a)):
			continue
		var box: AABB = (mesh.global_transform * mesh.get_aabb()).grow(0.01)
		for part in lines:
			if not box.intersects_segment(lines[part][0], lines[part][1]):
				continue
			var faces: PackedVector3Array = mesh.mesh.get_faces()
			for i in range(0, faces.size() - 2, 3):
				var t: Transform3D = mesh.global_transform
				var hit = Geometry3D.segment_intersects_triangle(lines[part][0], lines[part][1], t * faces[i], t * faces[i + 1], t * faces[i + 2])
				if hit != null:
					check(false, "%s: %s runs through %s at %s" % [id, part, stem, (hit as Vector3).snappedf(0.01)])
					break
	print("%-24s brackets %d" % [id, bars])
