extends SceneTree
# temporary smoke test: instantiate the game, set a camera, hold for N frames (--quit-after ends the run).

func _init() -> void:
	await process_frame
	get_root().set_meta("start_mode", "continue")
	var main = load("res://scenes/main.tscn").instantiate()
	get_root().add_child(main)
	for i in range(10):
		await process_frame
	var orbit = main._orbit
	if orbit != null:
		orbit.yaw = -PI / 2.0 + 0.38
		orbit.pitch = 0.28
		orbit.target = Vector3(0.0, 2.0, -2.0)
		orbit.distance = 18.0
	print("DEMO_TEST ready orbit=", orbit != null, " frame=", main._frame)
	# keep the scene alive; --quit-after ends the run