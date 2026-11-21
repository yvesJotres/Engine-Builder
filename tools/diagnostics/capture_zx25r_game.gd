extends SceneTree


func _init() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child.call_deferred(main)
	await process_frame
	var panel: ControlPanel = main._panel
	var index: int = panel._preset_ids.find("kawasaki_zx25r")
	if index < 0:
		push_error("ZX-25R preset unavailable")
		quit(1)
		return
	panel._on_preset_selected(index)
	main.flush_rebuild()
	for i in 30:
		await process_frame
	var path := ProjectSettings.globalize_path("res://tools/diagnostics/out/zx25r_game.png")
	var error := root.get_texture().get_image().save_png(path)
	print("ZX-25R game screenshot %s: %d; selected %s; chain x %s" % [path, error, main._panel._preset_ids[index], main._drivetrain._chain_x])
	quit(error)
