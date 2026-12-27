extends SceneTree

var _failures := 0


func _init() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child.call_deferred(game)
	await process_frame
	for id: String in ["kawasaki_zx25r", "kawasaki_zx25r_se"]:
		_select(game, id)
		var layout: ExhaustLayout = game._reroute_exhaust()
		var exhaust: Exhaust = game._exhaust
		var lip := exhaust.get_node_or_null("ZX25ROutletLip") as MeshInstance3D
		_check(lip != null, id + " loads the dedicated outlet")
		_check(exhaust.has_node("ZX25RHeatShield"), id + " loads the dedicated shield")
		_check(exhaust.part_count() == layout.pipes.size(), id + " preserves the existing thermal sections")
		if lip != null and not game._outlets.outlets.is_empty():
			var tail: ExhaustLayout.Pipe = layout.pipes.back()
			var generic := exhaust.get_node("Pipe_" + tail.name.replace(" ", "")) as MeshInstance3D
			var mouth := lip.to_global(lip.get_aabb().get_center())
			_check(not generic.visible, id + " displays one outlet")
			_check(mouth.is_equal_approx(game._tail_tip), id + " points the SPL rig at the visible outlet")
			_check(game._outlets.outlets[0].flame.global_position.is_equal_approx(mouth + game._tail_dir * 0.012),
				id + " places the flame at the visible outlet")
			_check(game._outlets.outlets[0].fume.global_position.is_equal_approx(mouth + game._tail_dir * 0.02),
				id + " places the plume at the visible outlet")
			var original: ExhaustLayout = game._build_exhaust_layout()
			_check(tail.pts == original.pipes[-1].pts, id + " preserves the simulated tail and route")
			_check(_clears_rear_tyres(game._drivetrain, exhaust), id + " clears the rear tyre over 116 mm of compression")
		game.spec.muffler_style = "sport"
		game._reroute_exhaust()
		_check(not exhaust.has_node("ZX25ROutletLip"), id + " sport exhaust uses its existing renderer")
	_select(game, "kawasaki_ninja_300")
	_check(not game._exhaust.has_node("ZX25ROutletLip"), "the Ninja 300 retains its existing stock model")
	print("ZX-25R stock exhaust: %s" % ("PASS" if _failures == 0 else "FAIL"))
	quit(0 if _failures == 0 else 1)


func _select(game: Node, id: String) -> void:
	var index: int = game._panel._preset_ids.find(id)
	game._panel._preset_button.select(index)
	game._panel._on_preset_selected(index)
	game.flush_rebuild()


func _clears_rear_tyres(bike: Drivetrain, exhaust: Exhaust) -> bool:
	var pivot := bike.get_node("Chassis/SwingarmPivot") as Node3D
	var axle := bike.to_global(bike.rear_axle)
	var arm_length := Vector2(axle.y - pivot.global_position.y, axle.z - pivot.global_position.z).length()
	var samples := PackedVector2Array()
	for child in exhaust.get_children():
		if not child is MeshInstance3D or not str(child.name).contains("ZX25R"):
			continue
		for vertex in child.mesh.get_faces():
			var point: Vector3 = child.to_global(vertex)
			if absf(point.x - axle.x) <= bike._rear_half:
				samples.append(Vector2(point.y, point.z))
	for millimetres in range(0, 117, 4):
		var y := axle.y + millimetres * Units.MM_TO_SCENE
		var delta_y := y - pivot.global_position.y
		var z := pivot.global_position.z - sqrt(arm_length * arm_length - delta_y * delta_y)
		var centre := Vector2(y, z)
		for point in samples:
			if point.distance_to(centre) < bike._rear_tire_radius:
				return false
	return not samples.is_empty()


func _check(ok: bool, detail: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL ", detail)
