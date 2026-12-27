extends SceneTree

const PATH := "user://graphics_menu_test.cfg"
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		print("FAIL ",message)
		failures += 1

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var menu := load("res://scenes/main_menu.tscn").instantiate() as Control
	root.add_child(menu)
	await process_frame
	menu.options_button.pressed.emit()
	var g = menu.graphics
	g._path = PATH
	for item in menu.options_dialog.find_children("*","Button",true,false):
		if item.text == "Graphics":
			item.pressed.emit()
			break
	await process_frame
	check(g.visible and not menu.options_dialog.visible,"title screen opens graphics")
	g.pages.current_tab = 1
	check(g.effects.visible and not g.display.visible,"effects page")
	g.quality.item_selected.emit(2)
	check(g.values.ao == 1 and g.values.ssr == 1 and g.values.mirror == 0,"balanced")
	g.fields.ssr.item_selected.emit(0)
	check(g.values.ao == 1 and g.quality.selected == 3,"independent SSR and AO")
	g.fields.shutter.item_selected.emit(2)
	g.cap.select(3)
	g.cap.item_selected.emit(3)
	g.hide()
	await process_frame
	await process_frame
	check(menu.options_dialog.visible,"Done returns to title options")
	menu.free()
	var pause := PauseMenu.new()
	pause.settings_path = PATH
	root.add_child(pause)
	await process_frame
	g = pause.graphics
	check(g.quality.selected == 3 and g.values.ssr == 0 and g.values.ao == 1,"custom settings restored in pause")
	check(g.values.shutter == 2 and PauseMenu.FPS_CAPS[g.cap.selected] == 120,"shutter and frame rate persisted")
	check(g.fields.ssr.disabled == (not g.forward),"renderer support")
	g.quality.item_selected.emit(1)
	check(g.values.ssr == 2 and g.values.ao == 2,"High restores both")
	pause.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	print("graphics_menu_test ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures else 0)
