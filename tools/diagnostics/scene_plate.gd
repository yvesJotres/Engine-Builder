extends SceneTree

# A clean frame of the real 3D view with every UI layer hidden, used as the backdrop of the UI design mockup (docs/ui_design).
# Needs a window. Run: godot --path . -s res://tools/diagnostics/scene_plate.gd
# Writes tools/diagnostics/out/scene_plate.jpg (1280 x 720)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _init() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	root.size = Vector2i(1280, 720)
	await _frames(30)
	for child in main.get_children():
		if child is CanvasLayer:
			child.visible = false
	for child in root.get_children():
		if child is CanvasLayer:
			child.visible = false
	await _frames(10)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/diagnostics/out"))
	var img := root.get_texture().get_image()
	img.save_jpg(ProjectSettings.globalize_path("res://tools/diagnostics/out/scene_plate.jpg"), 0.8)
	print("plate %s" % str(img.get_size()))
	quit(0)
