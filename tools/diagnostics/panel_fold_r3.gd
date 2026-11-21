extends SceneTree

# t_bd20d7e2 one-shot capture: the ENGINE SETUP panel at the LANDSCAPE shapes the phone ships with — a
# landscape phone (960x540) and a narrow landscape window (720x400, the bottom sheet) — plus the desktop
# reference (1920x1080), printing the geometry that says which layout each size actually got.
# Writes tools/diagnostics/out/panel_<name>.png. Needs a window.
#   Run: godot --path . -s res://tools/diagnostics/panel_fold_r3.gd
# This file was the R3 upright-fold capture (the cut-edge fade over a portrait sheet). The phone is
# landscape-only now, that fade went with it, and this rig shoots what replaced it. The file name stays:
# deleting files is not this card's authority.
# Deliberately NOT panel_screens.gd: that rig re-shoots every sheet and drives the stall sequence, and this
# is one focused render (STOP CONDITION). Nothing here mutates saved state.

const SIZES := [["desktop", Vector2i(1920, 1080)], ["phone_landscape", Vector2i(960, 540)],
	["phone_narrow_landscape", Vector2i(720, 400)]]
var _main: Node


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _init() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await _frames(10)
	# Same determinism note as the t_fe5e25f3 rig: a tutorial left running by the last boot owns the
	# camera and the panel pages, and must not leak into the sheet.
	var tutorial_up: bool = _main._tutorial != null and is_instance_valid(_main._tutorial)
	if tutorial_up:
		_main._tutorial.queue_free()
		_main._tutorial = null
	_main.launch_assist = false
	print("landscape rig: preset=%s tutorial_was_up=%s" % [PanelPresets.last_engine(), str(tutorial_up)])
	for entry in SIZES:
		root.size = entry[1]
		await _frames(15)
		await _shot(entry[0])
	quit(0)


# One size: the line that says which layout the panel actually picked (compact = the bottom sheet),
# whether the page area overflows it, then the PNG.
func _shot(name: String) -> void:
	await _frames(8)
	var panel: ControlPanel = _main._panel
	var sc: ScrollContainer = panel._scroll
	var view := sc.get_global_rect()
	var need := panel._pages_box.get_combined_minimum_size().y
	var bar := sc.get_v_scroll_bar()
	print("shot %s: window %s compact=%s header_in_scroll=%s panel %s" % [
		name, str(root.size), str(panel.compact), str(panel._header_in_scroll),
		str(panel._frame.get_global_rect())])
	print("shot %s: scroll %s content %.0f overflow=%s bar %.0f/%.0f" % [
		name, str(view), need, str(need > view.size.y + 0.5), bar.value, bar.max_value])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/diagnostics/out"))
	var img := root.get_texture().get_image()
	var out := ProjectSettings.globalize_path("res://tools/diagnostics/out/panel_%s.png" % name)
	var err := img.save_png(out)
	print("shot %s: saved %s err=%d size=%s" % [name, out, err, str(img.get_size())])
