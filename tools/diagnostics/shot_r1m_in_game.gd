extends SceneTree

# The R1M in the real game scene, both sides. Run windowed: godot --path . -s res://tools/diagnostics/shot_r1m_in_game.gd -- <out_dir>


func _init() -> void:
	root.size = Vector2i(1920, 1080)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	main._panel._on_preset_selected(main._panel._preset_ids.find("yamaha_yzf_r1m"))
	main.flush_rebuild()
	var cam := Camera3D.new()
	cam.fov = 24.0
	root.add_child(cam)
	for layer in main.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	for shot: Array in [["right", Vector3(-46, 6, 8)], ["left", Vector3(46, 6, 8)]]:
		for i in 25:
			cam.global_position = shot[1]
			cam.look_at(Vector3(0, 2.6, -1.0))
			cam.current = true
			await process_frame
		root.get_texture().get_image().save_png("%s/r1m_game_%s.png" % [OS.get_cmdline_user_args()[0], shot[0]])
	print("SHOT saved, new mounts: ", main.find_child("EngineLowerLug1", true, false) != null, main.find_child("FrameUpperBolt-1", true, false) != null)
	quit()
