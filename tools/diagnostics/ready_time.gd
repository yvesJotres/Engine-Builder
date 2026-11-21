extends SceneTree

# Where the start-up time of the game scene goes: instantiate, _ready, and the first frames, with the 3D view off and then on.
#   godot --path . --windowed -s tools/diagnostics/ready_time.gd
func _init() -> void:
	await process_frame
	var t := Time.get_ticks_msec()
	var m: Node = load("res://scenes/main.tscn").instantiate()
	print("T instantiate ", Time.get_ticks_msec() - t, " ms")
	root.disable_3d = true
	t = Time.get_ticks_msec()
	root.add_child(m)
	print("T add_child (ready) ", Time.get_ticks_msec() - t, " ms")
	if OS.get_environment("NOPROC") == "main":
		m.set_process(false)
	elif OS.get_environment("NOPROC") == "all":
		m.process_mode = Node.PROCESS_MODE_DISABLED
	if OS.get_environment("LIST") != "":
		for i in m.get_child_count():
			print("T child ", i, " ", m.get_child(i).name, " ", m.get_child(i).get_class(), " ", m.get_child(i).get_script().resource_path if m.get_child(i).get_script() else "")
	if OS.get_environment("OFF") != "":
		var parts := OS.get_environment("OFF").split("-")
		for i in range(int(parts[0]), int(parts[1]) + 1):
			m.get_child(i).process_mode = Node.PROCESS_MODE_DISABLED
	var hide := OS.get_environment("HIDE")
	for name in hide.split(",", false):
		var node: Variant = m.get(name)
		if node != null:
			node.visible = false
		print("T hid ", name)
	var last := Time.get_ticks_msec()
	for i in 8:
		await process_frame
		var now := Time.get_ticks_msec()
		print("T frame (3D off) ", i, ": ", now - last, " ms")
		last = now
	root.disable_3d = false
	for i in 6:
		await process_frame
		var now := Time.get_ticks_msec()
		print("T frame (3D on) ", i, ": ", now - last, " ms")
		last = now
	quit()
