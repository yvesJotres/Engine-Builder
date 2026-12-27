extends SceneTree

# Gamepad UI navigation: Engine setup's focus rules, the row buttons PanelBuilds creates later, the pause plate's
# Engine setup command and Calibrate controller button, the title screen's calibration button, and the tutorial's
# pad completion (A = Next on a reading card). The panel's focus sweep is the contract: while riding A is the brake so
# every button must be FOCUS_NONE; in setup mode the game is paused and the same buttons are FOCUS_ALL.
# Run: godot --headless --path . -s tests/unit/controls/gamepad_panel_nav_test.gd (prints PASS or FAIL)

const Tutorial := preload("res://scripts/tutorial/tutorial.gd")
const CALIBRATION_GROUP := "gamepad_calibration"
const ONSCREEN_KEYBOARD_GROUP := "onscreen_keyboard"
const SETTINGS_PATH := "user://gamepad_panel_nav_test_settings.cfg"

var _fails := 0


# The tutorial only needs the paused flag, sound flag and launch_assist for the reading-card path this test drives.
class FakeMain extends Node:
	var _paused := false
	var _sound_on := true
	var launch_assist := false
	var _panel = null
	var _sim = null


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		_fails += 1


func _init() -> void:
	await process_frame
	Gamepad._reset_bindings() # a clean default profile, whatever else ran before
	Gamepad.refresh_ui_mapping()
	await _test_panel_focus()
	await _test_spinbox_pad()
	await _test_panel_builds_rows()
	await _test_pause_menu()
	await _test_main_menu_calibration()
	await _test_tutorial_pad_next()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	print("RESULT: " + ("PASS" if _fails == 0 else "FAIL (%d)" % _fails))
	quit(1 if _fails > 0 else 0)


# Every BaseButton under a node, so the whole panel can be checked at once.
func _base_buttons(node: Node, out: Array) -> Array:
	if node is BaseButton:
		out.append(node)
	for child in node.get_children():
		_base_buttons(child, out)
	return out


func _all_focus_mode(buttons: Array, mode: Control.FocusMode) -> bool:
	for button in buttons:
		if (button as BaseButton).focus_mode != mode:
			return false
	return true


func _find_button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text == text:
		return node as Button
	for child in node.get_children():
		var found := _find_button(child, text)
		if found != null:
			return found
	return null


func _in_group(group: String) -> Array:
	return get_nodes_in_group(group)


func _test_panel_focus() -> void:
	var panel := ControlPanel.new()
	root.add_child(panel)
	await process_frame
	await process_frame
	check(not panel.pad_navigation, "the panel starts in riding mode (pad navigation off)")
	var buttons := _base_buttons(panel, [])
	check(not buttons.is_empty(), "the panel has buttons to focus (%d)" % buttons.size())
	check(_all_focus_mode(buttons, Control.FOCUS_NONE), "riding mode: every panel button is FOCUS_NONE (A is the brake)")
	check(panel._search.focus_mode != Control.FOCUS_NONE and panel._firing_order.focus_mode != Control.FOCUS_NONE,
		"riding mode: text fields stay reachable")

	# On: every button can take focus, and focus lands on the section selector. Re-applying re-grabs the current page.
	panel.set_pad_navigation(true)
	await process_frame
	check(panel.pad_navigation, "set_pad_navigation(true) turns pad navigation on")
	check(_all_focus_mode(buttons, Control.FOCUS_ALL), "setup mode: every panel button is FOCUS_ALL")
	check(panel._category_selector.has_focus(), "setup mode: focus lands on the section selector")
	check(panel._search.focus_mode != Control.FOCUS_NONE and panel._build_name.focus_mode != Control.FOCUS_NONE \
			and panel._firing_order.focus_mode != Control.FOCUS_NONE, "setup mode: the text fields stay reachable")
	panel._select_category(2)
	panel.set_pad_navigation(true)
	await process_frame
	check(panel._category_selector.has_focus() and panel._category_selector.selected == 2, "re-entering setup focuses the selector for the page on screen")

	# The on-screen keyboard hook: focusing a text field with the pad opens the overlay, and closing it hands focus
	# back without immediately reopening (the panel hook's guard).
	panel._search.grab_focus()
	await process_frame
	check(not _in_group(ONSCREEN_KEYBOARD_GROUP).is_empty(), "focusing a text field with pad navigation on opens the on-screen keyboard")
	var keyboards := _in_group(ONSCREEN_KEYBOARD_GROUP)
	for keyboard in keyboards:
		keyboard._close()
	for i in 3:
		await process_frame
	check(_in_group(ONSCREEN_KEYBOARD_GROUP).is_empty(), "the on-screen keyboard closes")
	check(panel._search.has_focus(), "closing the keyboard hands focus back to the text field")
	await process_frame
	check(_in_group(ONSCREEN_KEYBOARD_GROUP).is_empty(), "the focus hand-back does not reopen the on-screen keyboard")
	check(not panel._search.is_editing(), "after the keyboard closes the field is not left in caret mode, so d-pad left/right keeps moving")
	await _tap_pad(JOY_BUTTON_DPAD_DOWN)
	check(root.gui_get_focus_owner() != panel._search, "d-pad navigation leaves the text field after the keyboard closes")

	# Off: every button goes back to FOCUS_NONE and focus leaves the panel.
	panel.set_pad_navigation(false)
	await process_frame
	check(not panel.pad_navigation, "set_pad_navigation(false) turns it off")
	check(_all_focus_mode(buttons, Control.FOCUS_NONE), "riding mode again: every panel button is FOCUS_NONE")
	var owner := root.gui_get_focus_owner()
	check(owner == null or not panel.is_ancestor_of(owner), "riding mode again: focus is released from inside the panel")

	# Setup is entered while the panel is visible (main._open_setup sets visible first). If it is hidden at the time,
	# focus is taken when it is shown instead.
	panel.visible = false
	panel.set_pad_navigation(true)
	await process_frame
	owner = root.gui_get_focus_owner()
	check(owner == null or not panel.is_ancestor_of(owner), "no focus is taken while the panel is hidden")
	panel.visible = true
	await process_frame
	await process_frame
	check(panel._category_selector.has_focus(), "showing a hidden panel with pad navigation on focuses its section selector")
	panel.set_pad_navigation(false)
	await process_frame

	panel.queue_free()
	await process_frame


# Sends one pressed pad button and waits a frame, then releases it. Used to drive the real InputMap like a pad would.
func _tap_pad(button: int) -> void:
	var down := InputEventJoypadButton.new()
	down.button_index = button
	down.pressed = true
	Input.parse_input_event(down)
	await process_frame
	var up := InputEventJoypadButton.new()
	up.button_index = button
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame


# The tutorial tells a pad user to raise a value like Bore in Engine setup. In Godot 4.7 a SpinBox's arrows are drawn
# (not focusable buttons) and its inner LineEdit cannot change the value on its own, so the panel steps a focused
# SpinBox on d-pad up/down (consumed before focus navigation), with hold-to-repeat. Left/right still leaves the field.
func _test_spinbox_pad() -> void:
	var panel := ControlPanel.new()
	root.add_child(panel)
	await process_frame
	await process_frame
	panel.set_pad_navigation(true)
	await process_frame
	var cyl: SpinBox = panel._controls["cyl"]
	var cyl_edit := cyl.get_line_edit()
	var bore: SpinBox = panel._controls["bore"]
	var edit := bore.get_line_edit()
	var bore_before := bore.value

	# A pad user starts on the section selector and has to be able to reach a number field with the d-pad and change it
	# with up/down, then move to the next field with left/right (up/down own the value, so left/right walk the rows).
	check(root.gui_get_focus_owner() == panel._category_selector, "setup focus starts on the section selector before navigating")
	var reached := false
	for i in 6:
		await _tap_pad(JOY_BUTTON_DPAD_DOWN)
		if root.gui_get_focus_owner() == cyl_edit:
			reached = true
			break
	check(reached, "d-pad down from the selector reaches the Cylinders SpinBox field")
	var cyl_before := cyl.value
	await _tap_pad(JOY_BUTTON_DPAD_UP)
	check(is_equal_approx(cyl.value, cyl_before + cyl.step) and root.gui_get_focus_owner() == cyl_edit,
		"d-pad up on the reached SpinBox raises it and keeps the focus (%.0f -> %.0f)" % [cyl_before, cyl.value])
	await process_frame
	await process_frame # let the row-visibility change re-wire the left/right neighbours
	await _tap_pad(JOY_BUTTON_DPAD_RIGHT)
	check(root.gui_get_focus_owner() == edit, "d-pad right walks from Cylinders to the Bore field")
	await _tap_pad(JOY_BUTTON_DPAD_UP)
	check(is_equal_approx(bore.value, bore_before + bore.step), "d-pad up on Bore raises it one step (%.2f -> %.2f)" % [bore_before, bore.value])
	await _tap_pad(JOY_BUTTON_DPAD_LEFT)
	check(root.gui_get_focus_owner() == cyl_edit, "d-pad left walks back to the Cylinders field")
	await _tap_pad(JOY_BUTTON_DPAD_DOWN) # Cylinders back to 1: the rest of the test starts from the default engine
	await process_frame
	await process_frame

	# The inner LineEdit is what the pad can focus (the SpinBox itself is FOCUS_NONE in 4.7).
	var before := bore.value
	edit.grab_focus()
	await process_frame
	edit.unedit() # as when focus arrives by arrow navigation: the field is focused but not editing
	await process_frame
	check(root.gui_get_focus_owner() == edit, "a SpinBox's LineEdit can hold the focus in setup mode")

	# One tap of d-pad up steps the value once and keeps the focus on the field.
	await _tap_pad(JOY_BUTTON_DPAD_UP)
	check(is_equal_approx(bore.value, before + bore.step), "d-pad up on a focused SpinBox raises it one step (%.2f -> %.2f)" % [before, bore.value])
	check(root.gui_get_focus_owner() == edit, "stepping the SpinBox keeps the focus on its field")
	await _tap_pad(JOY_BUTTON_DPAD_DOWN)
	check(is_equal_approx(bore.value, before), "d-pad down lowers it one step again (%.2f)" % bore.value)

	# Holding d-pad down repeats, so a 0.1 mm Bore step is quick to move.
	var hold := InputEventJoypadButton.new()
	hold.button_index = JOY_BUTTON_DPAD_DOWN
	hold.pressed = true
	Input.parse_input_event(hold)
	await process_frame
	var after_tap := bore.value
	panel._process(1.0) # let the hold repeat timer expire without waiting a real second
	check(bore.value < after_tap, "holding d-pad down repeats the step (%.2f -> %.2f)" % [after_tap, bore.value])
	var release := InputEventJoypadButton.new()
	release.button_index = JOY_BUTTON_DPAD_DOWN
	release.pressed = false
	Input.parse_input_event(release)
	await process_frame
	await process_frame
	var held_end := bore.value
	await process_frame
	await process_frame
	check(is_equal_approx(bore.value, held_end), "releasing the d-pad stops the SpinBox stepping")

	# Left/right still leaves the field, so up/down can own the value without trapping the player.
	edit.grab_focus()
	await process_frame
	edit.unedit()
	await process_frame
	await _tap_pad(JOY_BUTTON_DPAD_LEFT)
	check(root.gui_get_focus_owner() != edit, "d-pad left moves focus out of the SpinBox field")

	panel.set_pad_navigation(false)
	panel.queue_free()
	await process_frame


func _test_panel_builds_rows() -> void:
	var panel := ControlPanel.new()
	panel.builds_path = "user://gamepad_panel_nav_test_builds.cfg" # never read the player's own saved builds
	root.add_child(panel)
	await process_frame
	await process_frame
	panel.set_pad_navigation(true)
	await process_frame
	# Rows are built by PanelBuilds after the panel's own focus sweep has run, so they follow pad_navigation themselves.
	PanelBuilds._rows(panel, ConfigFile.new(), ["Nav test"])
	var row_buttons := _base_buttons(panel._build_list, [])
	check(row_buttons.size() == 3, "a saved build row has Load, Rename and Delete (%d buttons)" % row_buttons.size())
	var labels: Array = []
	for button in row_buttons:
		labels.append(String((button as Button).text))
	check(labels.has("Load") and labels.has("Rename") and labels.has("Delete"), "the row buttons are Load, Rename and Delete (%s)" % [", ".join(labels)])
	check(_all_focus_mode(row_buttons, Control.FOCUS_ALL), "row buttons created while pad navigation is on are focusable")
	panel.set_pad_navigation(false)
	await process_frame
	check(_all_focus_mode(row_buttons, Control.FOCUS_NONE), "turning pad navigation off strips focus from the row buttons too")
	panel.set_pad_navigation(true)
	await process_frame
	check(_all_focus_mode(row_buttons, Control.FOCUS_ALL), "turning it back on makes the row buttons focusable again")

	# The tutorial's save card: after the on-screen keyboard hands the Build name field back, d-pad right reaches Save.
	panel.builds_toggle.button_pressed = true
	await process_frame
	await process_frame
	panel._build_name.grab_focus()
	await process_frame
	check(not _in_group(ONSCREEN_KEYBOARD_GROUP).is_empty(), "focusing the Build name field opens the on-screen keyboard")
	for keyboard in _in_group(ONSCREEN_KEYBOARD_GROUP):
		keyboard._close() # Done: hand focus back to the field
	for i in 3:
		await process_frame
	check(panel._build_name.has_focus(), "Done hands focus back to the Build name field")
	await _tap_pad(JOY_BUTTON_DPAD_RIGHT)
	check(root.gui_get_focus_owner() == panel._save_button, "d-pad right moves from the Build name field to Save")
	panel.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://gamepad_panel_nav_test_builds.cfg"))


func _test_pause_menu() -> void:
	var menu := PauseMenu.new()
	menu.settings_path = SETTINGS_PATH
	root.add_child(menu)
	await process_frame
	await process_frame
	check(menu.setup_button != null and menu.setup_button.text == "Engine setup", "the pause plate has an Engine setup button")
	check(menu.setup_button.get_parent() != menu._nav_box,
		"Engine setup sits on the plate, not inside the Menu block the pause navigation test indexes")
	check(menu.setup_button.focus_mode != Control.FOCUS_NONE, "Engine setup is focusable")
	var setup_fired := [false]
	menu.setup_requested.connect(func() -> void: setup_fired[0] = true)
	menu.setup_button.pressed.emit()
	await process_frame
	check(setup_fired[0], "pressing Engine setup emits setup_requested")

	# The hint must match what main really handles: Esc, Start or Back resumes on desktop.
	var hint_want := "Tap Resume to continue" if OS.has_feature("mobile") else "Esc, Start or Back to resume"
	var hint_text := ""
	for node in menu._plate.find_children("*", "Label", true, false):
		if String((node as Label).text) == hint_want or String((node as Label).text).contains("resume"):
			hint_text = String((node as Label).text)
	check(hint_text == hint_want, "the pause hint matches the real resume keys (%s)" % hint_text)

	# The plate focuses Resume when it becomes visible again (closing Engine setup returns to it).
	menu.visible = true
	await process_frame
	await process_frame
	check(menu._resume_button.has_focus(), "showing the pause plate focuses Resume (Enter or A resumes)")

	# Calibrate controller lives under Options and opens the calibration overlay; closing it returns focus there.
	check(menu._calibrate_button != null and menu._calibrate_button.text == "Calibrate controller", "Options has a Calibrate controller button")
	check(not menu._calibrate_button.is_visible_in_tree(), "Calibrate controller is hidden while Options is collapsed")
	var options := _find_button(menu._plate, "Options")
	check(options != null, "the plate has an Options button")
	options.pressed.emit()
	await process_frame
	check(menu._calibrate_button.is_visible_in_tree(), "Options opens the Calibrate controller button")
	menu._calibrate_button.pressed.emit()
	await process_frame
	check(not _in_group(CALIBRATION_GROUP).is_empty(), "Calibrate controller opens the calibration overlay")
	for node in _in_group(CALIBRATION_GROUP):
		node.queue_free()
	for i in 3:
		await process_frame
	check(_in_group(CALIBRATION_GROUP).is_empty(), "the calibration overlay closes")
	check(menu._calibrate_button.has_focus(), "focus returns to Calibrate controller after the overlay closes")
	menu.queue_free()
	await process_frame


func _test_main_menu_calibration() -> void:
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	for i in 3:
		await process_frame
	check(menu.play_button.has_focus(), "the title screen focuses Play")
	check(_find_button(menu.options_dialog, "Calibrate controller") != null, "the Options dialog has a Calibrate controller button")
	menu.options_button.pressed.emit()
	await process_frame
	check(menu.options_dialog.visible, "Options opens the dialog")
	var calibrate := _find_button(menu.options_dialog, "Calibrate controller")
	calibrate.pressed.emit()
	await process_frame
	check(not menu.options_dialog.visible, "opening calibration closes the embedded Options dialog (embedded windows draw above CanvasLayers)")
	check(not _in_group(CALIBRATION_GROUP).is_empty(), "the title screen opens the calibration overlay")
	for node in _in_group(CALIBRATION_GROUP):
		node.queue_free()
	for i in 3:
		await process_frame
	check(_in_group(CALIBRATION_GROUP).is_empty(), "the calibration overlay closes")
	check(menu.play_button.has_focus(), "focus returns to Play after the calibration overlay closes")
	menu.queue_free()
	await process_frame
	# Closing a plain dialog (Esc or OK) also returns focus to Play, so the pad can keep moving.
	var menu2: Control = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu2)
	for i in 3:
		await process_frame
	menu2.options_button.pressed.emit()
	await process_frame
	menu2.options_dialog.hide()
	await process_frame
	await process_frame
	check(menu2.play_button.has_focus(), "closing the Options dialog returns focus to Play")
	menu2.queue_free()
	await process_frame


func _test_tutorial_pad_next() -> void:
	var fake := FakeMain.new()
	root.add_child(fake)
	var tut: Node = Tutorial.new()
	tut._main = fake
	tut._steps = [
		{"id": "read", "section": "Read", "text": "First reading card.", "next": true},
		{"id": "read2", "section": "Read", "text": "Second reading card.", "next": true},
	]
	root.add_child(tut)
	tut.set_process(false) # this test drives the tutorial by hand; the idle loop must not also advance it
	tut._voice = AudioStreamPlayer.new()
	tut.add_child(tut._voice)
	tut._build_ui()
	tut._go(0)
	await process_frame
	check(tut.step_index() == 0 and tut._finish.visible, "the tutorial sits on a reading card with its Next button showing")
	check(tut._text.text == "First reading card.", "the card shows the first reading card (%s)" % tut._text.text)

	var other := InputEventJoypadButton.new()
	other.button_index = JOY_BUTTON_B
	other.pressed = true
	tut._input(other)
	check(tut.step_index() == 0, "a non-accept pad button leaves the reading card alone")

	var press := InputEventJoypadButton.new()
	press.button_index = Gamepad.UI_ACCEPT_BUTTON
	press.pressed = true
	tut._input(press)
	await process_frame
	check(tut.step_index() == 1, "A on a reading card advances to the next card")
	check(tut._text.text == "Second reading card.", "the next card is now showing (%s)" % tut._text.text)

	var release := InputEventJoypadButton.new()
	release.button_index = Gamepad.UI_ACCEPT_BUTTON
	release.pressed = false
	tut._input(release)
	check(tut.step_index() == 1, "releasing A does not advance again")

	# While paused the pause menu / Engine setup owns the pad: A must not advance the card underneath.
	fake._paused = true
	var paused_press := InputEventJoypadButton.new()
	paused_press.button_index = Gamepad.UI_ACCEPT_BUTTON
	paused_press.pressed = true
	tut._input(paused_press)
	check(tut.step_index() == 1, "A does nothing on the card while the game is paused")

	tut.queue_free()
	fake.queue_free()
	await process_frame
