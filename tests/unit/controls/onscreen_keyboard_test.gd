extends SceneTree

# The on-screen keyboard for pad-driven text entry: the pure text rules (append / backspace / clear / Shift), and the
# overlay lifecycle a controller-only player depends on - open on the root without stacking, a key focused, d-pad moves
# through the calibrated ui_* actions, A/Enter types, B/Escape closes and hands focus back to the field.
# Run: godot --headless --path . -s tests/unit/controls/onscreen_keyboard_test.gd (prints PASS or FAIL)

const OnScreenKeyboard := preload("res://scripts/ui/onscreen_keyboard.gd")
const GROUP := "onscreen_keyboard"
const HINT := "D-pad/stick: move  A: select  B: back"
var _fails := 0


func _init() -> void:
	await process_frame

	# --- pure text editing: what each key does to a text, with no scene needed
	check(OnScreenKeyboard.apply_key("Rev", "a") == "Reva", "a letter appends")
	check(OnScreenKeyboard.apply_key("Rev", "A") == "RevA", "an uppercase letter appends as given")
	check(OnScreenKeyboard.apply_key("Rev", "7") == "Rev7", "a digit appends")
	check(OnScreenKeyboard.apply_key("Rev", " ") == "Rev ", "space appends")
	check(OnScreenKeyboard.apply_key("Rev", "-") == "Rev-", "dash appends (firing orders)")
	check(OnScreenKeyboard.apply_key("Rev", "_") == "Rev_", "underscore appends")
	check(OnScreenKeyboard.apply_key("Rev", ".") == "Rev.", "period appends")
	check(OnScreenKeyboard.apply_key("Rev", "backspace") == "Re", "backspace drops the last character")
	check(OnScreenKeyboard.apply_key("", "backspace") == "", "backspace on empty text stays empty")
	check(OnScreenKeyboard.apply_key("Rev", "clear") == "", "clear empties the text")
	check(OnScreenKeyboard.apply_key("", "clear") == "", "clear on empty text stays empty")
	check(OnScreenKeyboard.apply_key("Rev", "shift") == "Rev", "shift does not edit text")
	check(OnScreenKeyboard.apply_key("Rev", "done") == "Rev", "done does not edit text")
	check(OnScreenKeyboard.apply_key("Rev", "cancel") == "Rev", "cancel does not edit text")
	check(OnScreenKeyboard.apply_key("Rev", "") == "Rev" and OnScreenKeyboard.apply_key("Rev", "nope") == "Rev", "unknown keys leave text alone")
	check(OnScreenKeyboard.apply_key("", "a") == "a", "typing into an empty field starts from nothing")
	check(OnScreenKeyboard.char_for("a", true) == "A", "shift capitalises a letter")
	check(OnScreenKeyboard.char_for("a", false) == "a", "unshifted letter stays lowercase")
	check(OnScreenKeyboard.char_for("7", true) == "7" and OnScreenKeyboard.char_for("-", true) == "-", "shift leaves digits and punctuation alone")
	check(OnScreenKeyboard.char_for(" ", true) == " ", "shift leaves space alone")
	check(OnScreenKeyboard.char_for("backspace", true) == "backspace", "shift does not rename control keys")

	# --- the overlay, headless: no pad is connected, the events are the calibrated InputMap actions
	Gamepad.refresh_ui_mapping()
	var field := LineEdit.new()
	field.placeholder_text = "Build name"
	root.add_child(field)
	field.text = "Rev"
	await process_frame
	field.grab_focus()
	await process_frame
	check(root.gui_get_focus_owner() == field, "setup: the field starts focused")

	OnScreenKeyboard.open(self, field)
	await process_frame
	await process_frame
	var keyboard := get_first_node_in_group(GROUP) as CanvasLayer
	check(keyboard != null, "open adds the overlay to the root in the onscreen_keyboard group")
	if keyboard == null:
		_finish()
		return
	check(keyboard.layer == 220, "the overlay draws on layer 220 (got %d)" % keyboard.layer)
	check(keyboard.get_parent() == root, "the overlay is a child of the scene root")
	check(keyboard.find_child("Preview", true, false) != null and _preview(keyboard) == "Rev", "the preview shows the current text: %s" % _preview(keyboard))
	var hint := keyboard.find_child("Hint", true, false) as Label
	check(hint != null and hint.text == HINT, "the hint names the pad controls: %s" % (hint.text if hint != null else "<missing>"))
	check(not field.has_focus(), "opening takes the focus off the field")
	check(_focus_key() == "a", "the first key takes focus when the overlay opens (focused: %s)" % _focus_key())

	# every character a build name, search or firing order needs has a focusable button
	for ch in "abcdefghijklmnopqrstuvwxyz0123456789-_. ":
		var b := _key(keyboard, ch)
		check(b != null and b.focus_mode == Control.FOCUS_ALL, "there is a focusable key for '%s'" % ch)
	for action in ["shift", "backspace", "clear", "done", "cancel"]:
		check(_key(keyboard, action) != null, "there is a %s key" % action)

	# one keyboard at a time
	OnScreenKeyboard.open(self, field)
	OnScreenKeyboard.open(self, field)
	await process_frame
	check(get_nodes_in_group(GROUP).size() == 1, "a second open does not stack another overlay")

	# d-pad navigation rides ui_left/ui_right, which Gamepad.refresh_ui_mapping points at the calibrated pad
	await _tap(Gamepad.DPAD_LEFT_BUTTON)
	check(_focus_key() == "j", "d-pad left on the first key wraps to the end of its row (focused: %s)" % _focus_key())
	await _tap(Gamepad.DPAD_RIGHT_BUTTON)
	check(_focus_key() == "a", "d-pad right wraps back to the first key (focused: %s)" % _focus_key())

	# A is ui_accept: it presses the focused key and the field updates at once, as does the preview and text_changed
	var changes := []
	field.text_changed.connect(func(t: String) -> void: changes.append(t))
	await _tap(Gamepad.UI_ACCEPT_BUTTON)
	check(field.text == "Reva", "A on the focused key types into the field: %s" % field.text)
	check(_preview(keyboard) == "Reva", "the preview follows the typed text: %s" % _preview(keyboard))
	check(changes == ["Reva"], "typing emits the field's text_changed (the search box filters live): %s" % [changes])

	# Enter activates the focused key too; move right first
	await _tap(Gamepad.DPAD_RIGHT_BUTTON)
	check(_focus_key() == "b", "d-pad right moves to the next key (focused: %s)" % _focus_key())
	await _press_key(KEY_ENTER)
	check(field.text == "Revab", "Enter activates the focused key: %s" % field.text)

	# B is ui_cancel: close, keep the text, and hand focus back to the field so the panel has a focus owner again
	await _tap(Gamepad.UI_CANCEL_BUTTON)
	check(get_nodes_in_group(GROUP).is_empty(), "B closes the overlay")
	check(field.text == "Revab", "B leaves the typed text as it was")
	check(root.gui_get_focus_owner() == field, "closing hands focus back to the field")

	# --- Shift, space, punctuation, backspace, clear, Done
	keyboard = await _open(field)
	if keyboard == null:
		_finish()
		return
	check(_focus_key() == "a", "reopening focuses the first key again")
	var shift := _key(keyboard, "shift")
	shift.grab_focus()
	await process_frame
	await _tap(Gamepad.UI_ACCEPT_BUTTON)
	check(shift.button_pressed, "A on Shift toggles it on")
	check(_key(keyboard, "a").text == "A", "Shift relabels the letter keys to capitals")
	_key(keyboard, "a").pressed.emit()
	_key(keyboard, " ").pressed.emit()
	_key(keyboard, "-").pressed.emit()
	_key(keyboard, "_").pressed.emit()
	_key(keyboard, ".").pressed.emit()
	_key(keyboard, "0").pressed.emit()
	_key(keyboard, "9").pressed.emit()
	check(field.text == "RevabA -_.09", "Shift, space, punctuation and digits all type: %s" % field.text)
	_key(keyboard, "backspace").pressed.emit()
	check(field.text == "RevabA -_.0", "Backspace drops the last character: %s" % field.text)
	_key(keyboard, "clear").pressed.emit()
	check(field.text == "" and _preview(keyboard) == "(empty)", "Clear empties the field and the preview says so")
	_key(keyboard, "a").pressed.emit()
	_key(keyboard, "b").pressed.emit()
	check(field.text == "AB", "upper case still applies after Clear: %s" % field.text)
	_key(keyboard, "done").pressed.emit()
	await process_frame
	check(get_nodes_in_group(GROUP).is_empty(), "Done closes the overlay")
	check(field.text == "AB", "Done keeps the typed text")
	check(root.gui_get_focus_owner() == field, "Done hands focus back to the field")

	# --- Escape cancels (ui_cancel on the keyboard) and a physical key still types while the overlay is up
	keyboard = await _open(field)
	if keyboard == null:
		_finish()
		return
	await _press_key(KEY_Q, "q")
	check(field.text == "ABq", "a physical letter types while the overlay is open: %s" % field.text)
	check(_preview(keyboard) == "ABq", "the preview follows a physical key: %s" % _preview(keyboard))
	await _press_key(KEY_ESCAPE)
	check(get_nodes_in_group(GROUP).is_empty(), "Escape cancels the overlay")
	check(field.text == "ABq", "Escape keeps the text as typed")
	check(root.gui_get_focus_owner() == field, "Escape hands focus back to the field")

	# a field that went away while the keyboard was open must not crash the close path
	var gone := LineEdit.new()
	root.add_child(gone)
	await process_frame
	keyboard = await _open(gone)
	if keyboard != null:
		gone.queue_free()
		await process_frame
		_key(keyboard, "a").pressed.emit()
		check(_preview(keyboard) == "a", "the preview still works if the field is freed underneath: %s" % _preview(keyboard))
		_key(keyboard, "cancel").pressed.emit()
		await process_frame
		check(get_nodes_in_group(GROUP).is_empty(), "Cancel closes even when the field is gone")
	keyboard = null

	_finish()


func _finish() -> void:
	print("RESULT: " + ("PASS" if _fails == 0 else "FAIL (%d)" % _fails))
	quit(1 if _fails > 0 else 0)


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		_fails += 1


# Opens the overlay and lets the deferred focus grab land; returns the CanvasLayer in the group.
func _open(field: LineEdit) -> CanvasLayer:
	OnScreenKeyboard.open(self, field)
	await process_frame
	await process_frame
	return get_first_node_in_group(GROUP) as CanvasLayer


# Sends one calibrated pad button press and release, a frame apart, like a tap on the real controller.
func _tap(button_index: int) -> void:
	_joy(button_index, true)
	await process_frame
	_joy(button_index, false)
	await process_frame


func _joy(button_index: int, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button_index
	event.pressed = pressed
	event.device = 0
	Input.parse_input_event(event)


# Sends one physical key press and release, a frame apart. `unicode` is the character the key produces, if any.
func _press_key(keycode: int, unicode := "") -> void:
	var down := InputEventKey.new()
	down.keycode = keycode
	down.physical_keycode = keycode
	down.unicode = unicode.unicode_at(0) if unicode != "" else 0
	down.pressed = true
	Input.parse_input_event(down)
	await process_frame
	var up := InputEventKey.new()
	up.keycode = keycode
	up.physical_keycode = keycode
	up.unicode = down.unicode
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame


func _key(keyboard: Node, key: String) -> Button:
	for node in keyboard.find_children("*", "Button", true, false):
		if String(node.get_meta("osk_key", "")) == key:
			return node as Button
	return null


func _focus_key() -> String:
	var owner := root.gui_get_focus_owner()
	return str(owner.get_meta("osk_key", "")) if owner != null else ""


func _preview(keyboard: Node) -> String:
	var label := keyboard.find_child("Preview", true, false) as Label
	return label.text if label != null else "<missing>"
