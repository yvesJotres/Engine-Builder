extends SceneTree

# The title screen: its buttons exist, Credits shows the shared credits text, Play opens the game without the tutorial once it is done, New engine always starts it,
# and Tutorial opens the game with the tutorial running. The tutorial flag file and the remembered engine are put back afterwards.
# Run: godot --headless --path . -s tests/integration/game/main_menu_test.gd (exit code 1 on failure)

const Tutorial := preload("res://scripts/tutorial/tutorial.gd")
const Credits := preload("res://scripts/ui/credits.gd")
const LAST := "user://last_engine.cfg"

var _fails := 0


func check(ok: bool, msg: String) -> void:
	print(("ok   " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1


# Waits (up to 15 s) for the loading screen to bring the game up and go away again.
func _wait_for_game() -> void:
	var waited := 0
	while waited < 900:
		await process_frame
		waited += 1
		if current_scene != null and current_scene.scene_file_path == "res://scenes/main.tscn" and get_nodes_in_group("loading_screen").is_empty():
			return


func _init() -> void:
	var had_last := FileAccess.file_exists(LAST)
	var saved_last := FileAccess.get_file_as_string(LAST) if had_last else ""
	Tutorial.FLAG_PATH = "user://main_menu_test_flag.cfg"
	Tutorial.VOICE_ENABLED = false
	Tutorial.mark_done() # a returning player: only the Tutorial button starts it
	PanelPresets.remember_engine("kawasaki_ninja_300")
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	for i in 3:
		await process_frame
	check(menu.play_button.text == "Continue" and menu.play_caption.text.contains("Ninja"), "the first button continues, and names the last engine under it (%s / %s)" % [menu.play_button.text, menu.play_caption.text])
	check(menu.new_button.text == "New engine" and menu.tutorial_button.text == "Tutorial" and menu.options_button.text == "Options" and menu.credits_button.text == "Credits", "and the menu has New engine, Tutorial, Options and Credits")
	check(menu.quit_button != null and menu.quit_button.text == "Quit", "and Quit")
	check(menu.play_button.has_focus(), "Play has the focus, so Enter starts the game")
	check(menu.credits_dialog.dialog_text == Credits.TEXT, "Credits shows the shared credits text")
	menu.credits_button.pressed.emit()
	await process_frame
	check(menu.credits_dialog.visible, "the Credits button opens the dialog")
	check(menu._close_dialogs() and not menu.credits_dialog.visible, "Esc or Back closes the dialog that is open")
	check(not menu._close_dialogs(), "and with none open does nothing more")
	menu.options_button.pressed.emit()
	await process_frame
	check(menu.options_dialog.visible, "the Options button opens the options")
	menu.options_dialog.hide()
	check(menu._backdrop != null, "the title screen has its picture")

	menu.play_button.pressed.emit()
	await process_frame
	await process_frame
	check(not get_nodes_in_group("loading_screen").is_empty(), "Play puts the loading screen up")
	menu.play_button.pressed.emit() # a second click while loading does nothing
	await _wait_for_game()
	check(get_nodes_in_group("loading_screen").is_empty(), "and it goes away once the game has built its engine")
	var game: Node = current_scene
	check(game != null and game.scene_file_path == "res://scenes/main.tscn", "Play opens the game scene")
	check(game != null and game._tutorial == null, "and a returning player gets no tutorial")
	check(not root.has_meta("start_tutorial"), "no tutorial request is left on the root")
	# from the game back to the title screen: the pause menu's Main menu button, two taps
	var cr: SpinBox = game._panel._controls["cr"]
	cr.value = cr.value + 1.0 # an edit that is not saved
	await process_frame
	await process_frame
	check(game._panel.has_unsaved_edits(), "a changed engine counts as unsaved")
	game._panel.builds_path = "user://main_menu_test_builds.cfg"
	game._panel._build_name.text = "Menu test"
	PanelBuilds.save_build(game._panel)
	check(not game._panel.has_unsaved_edits(), "and no longer once it is saved as a build")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game._panel.builds_path))
	cr.value = cr.value + 1.0
	await process_frame
	await process_frame
	game._set_paused(true)
	game._pause.menu_button.pressed.emit()
	await process_frame
	check(current_scene == game and game._pause.menu_button.text.contains("Unsaved"), "with unsaved edits the first tap on Main menu asks again, and says what is lost")
	game._set_paused(false)
	game._set_paused(true)
	check(game._pause.menu_button.text == "Main menu", "closing and reopening the pause menu puts the button back")
	game._pause.menu_button.pressed.emit()
	game._pause.menu_button.pressed.emit()
	for i in 30:
		await process_frame
	check(current_scene != null and current_scene.scene_file_path == "res://scenes/main_menu.tscn", "the second tap goes back to the title screen")
	menu = current_scene
	menu.new_button.pressed.emit()
	await _wait_for_game()
	game = current_scene
	for i in 30:
		await process_frame
	check(game.scene_file_path == "res://scenes/main.tscn" and game.spec.cylinders == 1, "New engine opens the game on the blank engine (%d cylinder)" % game.spec.cylinders)
	check(game._tutorial != null and is_instance_valid(game._tutorial), "and starts the tutorial, even for a returning player")
	game._tutorial._end(false)
	await process_frame
	game._return_to_menu()
	for i in 30:
		await process_frame
	menu = current_scene
	menu.tutorial_button.pressed.emit()
	await _wait_for_game()
	for i in 30:
		await process_frame
	game = current_scene
	check(game != null and game._tutorial != null and is_instance_valid(game._tutorial), "Tutorial opens the game with the tutorial running")
	check(not root.has_meta("start_tutorial"), "and the request is cleared")
	if game != null and game._tutorial != null and is_instance_valid(game._tutorial):
		game._tutorial._end(false)
	await process_frame

	# ---- a player who has never been offered the tutorial: Continue offers it once; New engine always starts it ----
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.FLAG_PATH))
	check(not Tutorial.is_offered(), "(a fresh player has not been offered the tutorial)")
	game._return_to_menu()
	for i in 30:
		await process_frame
	menu = current_scene
	menu.play_button.pressed.emit()
	await _wait_for_game()
	for i in 30:
		await process_frame
	game = current_scene
	check(game._tutorial != null and is_instance_valid(game._tutorial) and Tutorial.is_offered() and not Tutorial.is_done(), "Continue offers it the first time (started, not finished)")
	game._return_to_menu()
	for i in 30:
		await process_frame
	menu = current_scene
	menu.play_button.pressed.emit()
	await _wait_for_game()
	for i in 30:
		await process_frame
	game = current_scene
	check(game._tutorial == null, "and not again at the next Continue, even though it was never finished")
	game._return_to_menu()
	for i in 30:
		await process_frame
	menu = current_scene
	menu.new_button.pressed.emit()
	await _wait_for_game()
	for i in 30:
		await process_frame
	game = current_scene
	check(game._tutorial != null and is_instance_valid(game._tutorial), "New engine starts it every time")
	game._tutorial._end(false)
	await process_frame

	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.FLAG_PATH))
	if had_last:
		var f := FileAccess.open(LAST, FileAccess.WRITE)
		f.store_string(saved_last)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LAST))
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)
