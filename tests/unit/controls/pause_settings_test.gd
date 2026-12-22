extends SceneTree

const PATH := "user://pause_settings_test.cfg"


func _init() -> void:
	var menu := PauseMenu.new()
	menu.settings_path = PATH
	root.add_child(menu)
	await process_frame
	var credits_text := menu._nav_box.get_node_or_null("CreditsText") as Label
	var credits_button := menu._nav_box.get_child(3) as Button if menu._nav_box.get_child_count() > 3 else null
	var navigation_ok := menu.menu_button.get_parent() == menu._nav_box
	navigation_ok = navigation_ok and credits_button != null and credits_button.text == "Credits"
	navigation_ok = navigation_ok and credits_text != null and not credits_text.visible
	if navigation_ok:
		credits_button.pressed.emit()
		navigation_ok = credits_text.visible
		credits_button.pressed.emit()
		navigation_ok = navigation_ok and not credits_text.visible
	menu._quality.item_selected.emit(0)
	menu._accuracy.item_selected.emit(3)
	menu._blur_box.button_pressed = true
	menu._sound_box.button_pressed = false
	menu._fps_box.button_pressed = true
	menu._hud_mode.item_selected.emit(1)
	menu.set_fullscreen_checked(false)
	menu.free()
	var restored := PauseMenu.new()
	restored.settings_path = PATH
	root.add_child(restored)
	var ok := restored._quality.selected == 0 and restored._accuracy.selected == 3
	ok = ok and restored._blur_box.button_pressed and not restored._sound_box.button_pressed
	ok = ok and restored._fps_box.button_pressed and not restored._fullscreen_box.button_pressed
	ok = ok and restored._hud_mode.selected == 1
	var applied := [false, false]
	restored.accuracy_changed.connect(func(index: int) -> void: applied[0] = index == 3)
	restored.sound_toggled.connect(func(on: bool) -> void: applied[1] = not on)
	restored.apply_settings()
	ok = ok and applied[0] and applied[1]
	# Custom physics steps in PauseMenu (shared settings file with MainMenu)
	var custom_idx := PauseMenu.PHYSICS_RATES.size()
	restored._accuracy.item_selected.emit(custom_idx)
	restored._custom_accuracy.value = 5000
	restored.free()
	var restored_custom := PauseMenu.new()
	restored_custom.settings_path = PATH
	root.add_child(restored_custom)
	ok = ok and restored_custom._accuracy.selected == custom_idx and restored_custom._custom_accuracy.visible
	ok = ok and restored_custom.physics_rate() == 5000
	restored_custom._custom_accuracy.value = 1
	ok = ok and restored_custom.physics_rate() == 1
	restored_custom.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	print("PASS settings saved, restored and applied" if ok else "FAIL settings persistence")
	print("PASS pause navigation and credits" if navigation_ok else "FAIL pause navigation and credits")
	quit(0 if ok and navigation_ok else 1)
