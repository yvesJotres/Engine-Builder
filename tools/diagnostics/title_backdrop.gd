extends SceneTree

# Renders the picture behind the title screen: the Ninja 300 from the front three-quarter, no panel or dash.
#   godot --path . --windowed --resolution 1920x1080 -s tools/diagnostics/title_backdrop.gd -- res://assets/ui/title_backdrop.jpg
# Run it again when the bike's look changes. It leaves the player's remembered engine alone.

const LAST := "user://last_engine.cfg"


func _init() -> void:
	var had_last := FileAccess.file_exists(LAST)
	var saved_last := FileAccess.get_file_as_string(LAST) if had_last else ""
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://title_backdrop.jpg"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 30:
		await process_frame
	var panel = main._panel
	PanelPresets.select_preset(panel, panel._preset_ids.find("kawasaki_ninja_300"))
	main.flush_rebuild()
	for child in main.get_children():
		if child is CanvasLayer or child is Control:
			child.visible = false
	main._orbit.yaw = -2.3
	main._orbit.pitch = 0.16
	main._orbit.distance = 13.0
	for i in 90:
		await process_frame
	var image: Image = root.get_viewport().get_texture().get_image()
	image.save_jpg(out, 0.88)
	print("saved ", out, " ", image.get_size())
	if had_last:
		var f := FileAccess.open(LAST, FileAccess.WRITE)
		f.store_string(saved_last)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LAST))
	quit()
