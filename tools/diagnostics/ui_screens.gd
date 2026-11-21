extends SceneTree

# Screenshots of the real window for every restyled screen, to compare with docs/ui_design: play with a toast, the setup panel, the pause menu,
# the dyno screen and the launcher. Needs a window. Run: godot --path . -s res://tools/diagnostics/ui_screens.gd
# Writes tools/diagnostics/out/ui_<name>.png

var _main: Node
const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await _frames(6)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/diagnostics/out"))
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://tools/diagnostics/out/ui_%s.png" % name))
	print("shot ", name)


func _init() -> void:
	root.size = Vector2i(1920, 1080)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await _frames(12)
	_main._hud.flash("TANK FILLED")
	await _shot("play_toast")
	var panel: ControlPanel = _main._panel
	panel.builds_path = "user://ui_shot_builds.cfg" # not the player's own builds
	DirAccess.remove_absolute(ProjectSettings.globalize_path(panel.builds_path))
	for n in ["Street 250", "Track day"]:
		panel._build_name.text = n
		panel._save_build()
	for b in panel.find_children("*", "Button", true, false):
		if b.text == "Builds":
			b.button_pressed = true
	await _shot("setup_builds")
	_main._show_render_progress(true)
	_main._on_render_progress(0.64)
	await _shot("render")
	_main._on_render_finished(true, "C:\\Users\\Yves Caesario\\Downloads\\engine_render.wav") # F69: the terminal state gets a shot too
	await _shot("render_done")
	_main._on_render_finished(false, "Could not write to that folder.")
	await _shot("render_failed")
	_main._show_render_progress(false)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(panel.builds_path))
	_main._set_paused(true)
	await _shot("pause")
	_main._set_paused(false)
	_main._on_dyno_pressed()
	await create_timer(40.0).timeout # a real run: the curve fills in as the pull goes on
	# R11 items 3-4, measured instead of eyeballed: is there a full-rect SCRIM under the dialog, does the
	# result column have a real grabber strip inside its own bounds, and does the PER GEAR block keep a gap
	# (SP_2) from the column's bottom edge instead of ending flush at the dialog edge?
	var dv = _main._dyno_view
	var dlg: Rect2 = dv._panel.get_global_rect()
	var scrim := ""
	for child in dv._root.get_children():
		if child is ColorRect:
			var cr: ColorRect = child
			scrim = "%s color=%s rect=%s full_rect=%s mouse=%s" % [
				cr.get_class(), str(cr.color), str(cr.get_global_rect()),
				str(cr.get_global_rect().size == Vector2(root.size)), str(cr.mouse_filter)]
	print("dyno scrim: ", scrim)
	# The PER GEAR block lives INSIDE a ScrollContainer, so its own rect is content-space and can read
	# outside the dialog even when nothing is wrong. What matters is (a) the column really scrolls, (b) the
	# head keeps its inset from the plate's left border, (c) a SP_2 spacer sits under the table.
	var head_node: Label = null
	for n in dv._panel.find_children("*", "Label", true, false):
		if (n as Label).text == "PER GEAR":
			head_node = n as Label
	var head_rect: Rect2 = head_node.get_global_rect() if head_node != null else Rect2()
	var col: ScrollContainer = dv._panel.find_children("*", "ScrollContainer", true, false)[0]
	var col_rect := col.get_global_rect()
	var bar := col.get_v_scroll_bar()
	var content: Control = col.get_child(0)
	var content_h: float = content.get_combined_minimum_size().y if content != null else 0.0
	var holder = dv._grid.get_parent()
	var pad_node = null
	if holder != null and dv._grid.get_index() + 1 < holder.get_child_count():
		pad_node = holder.get_child(dv._grid.get_index() + 1)
	print("dyno dialog %s | PER GEAR head %s inset_from_dialog_left %.0f head_in_column_viewport=%s" % [
		str(dlg), str(head_rect), head_rect.position.x - dlg.position.x,
		str(head_rect.position.x >= col_rect.position.x and head_rect.end.x <= col_rect.end.x)])
	print("dyno column scroll: box %.0f content %.0f overflow=%s vbar visible=%s bar %s inside_dialog=%s" % [
		col.size.y, content_h, str(content_h > col.size.y), str(bar.visible), str(bar.get_global_rect()),
		str(dlg.encloses(bar.get_global_rect().grow(0.5)))])
	print("dyno PER GEAR spacer: next sibling %s min_height %.0f (UiTheme.SP_2 = %d)" % [
		pad_node.get_class() if pad_node != null else "none",
		pad_node.get_combined_minimum_size().y if pad_node != null else -1.0, UiTheme.SP_2])
	await _shot("dyno")
	# ...and the same dialog with the column scrolled to its end: the only way to see whether the table's
	# bottom actually stops short of the plate edge (item 4) when the run's own focus moves the column.
	col.scroll_vertical = 1 << 24
	await _frames(6)
	var grid_after: Rect2 = dv._grid.get_global_rect()
	var col_after := col.get_global_rect()
	print("dyno column at end: scroll %d grid %s viewport %s gap_grid_to_viewport_bottom %.0f head_visible=%s" % [
		col.scroll_vertical, str(grid_after), str(col_after), col_after.end.y - grid_after.end.y,
		str(head_node.get_global_rect().intersects(col_after)) if head_node != null else "n/a"])
	await _shot("dyno_end")
	col.scroll_vertical = 0
	_main._dyno_view._root.visible = false
	var launcher: Node = load("res://scenes/launcher.tscn").instantiate()
	root.add_child(launcher)
	await _frames(10)
	launcher._show_play("✓ Up to date · stable") # F10: the channel word, not the internal build number the old shot leaked
	_main.queue_free()
	await _shot("launcher")
	quit(0)
