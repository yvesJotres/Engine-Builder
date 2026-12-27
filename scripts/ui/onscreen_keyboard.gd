extends CanvasLayer

# The on-screen keyboard: a pad-driven overlay for the LineEdit fields (build name, search, firing order) when Engine
# setup is driven by a controller (control_panel.pad_navigation). A controller-only player cannot type into a field, so
# focusing one hands it to this overlay; Done and Cancel both hand focus back to the field that opened it.
#
# The keys are ordinary focusable Buttons, so the calibrated ui_* actions (Gamepad.refresh_ui_mapping) give d-pad/stick
# movement and A/Enter activation for free. This file only maps a key to text and B/Escape (ui_cancel) to closing the
# overlay. A physical keyboard can still type the same characters directly while the overlay is up.
#
#   static func open(tree: SceneTree, field: LineEdit) -> void
#   static func apply_key(text: String, key: String) -> String   # pure: append a character, backspace, clear
#   static func char_for(key: String, shift: bool) -> String     # pure: Shift capitalises letters only
# Run: godot --headless --path . -s tests/unit/controls/onscreen_keyboard_test.gd (prints PASS or FAIL)

const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")

# Loaded by preload in the panel, not a class_name: a patch cannot add a global class to an installed app. open() loads
# the script by this path to build its own instance without one.
const SCRIPT_PATH := "res://scripts/ui/onscreen_keyboard.gd"
const GROUP := "onscreen_keyboard"
const LAYER := 220

# Keys that are not literal characters. Every character key is its own key string ("a", "7", "-", " ", ...).
# K_ rather than KEY_: the Godot Key enum already owns KEY_BACKSPACE / KEY_CLEAR / KEY_SHIFT, and a file-level const
# would shadow them.
const K_BACKSPACE := "backspace"
const K_CLEAR := "clear"
const K_SHIFT := "shift"
const K_DONE := "done"
const K_CANCEL := "cancel"

# Four rows of ten keys: a-z, 0-9 and the punctuation build names and firing orders use (space is on the action row).
const ROWS := [
	["a", "b", "c", "d", "e", "f", "g", "h", "i", "j"],
	["k", "l", "m", "n", "o", "p", "q", "r", "s", "t"],
	["u", "v", "w", "x", "y", "z", "0", "1", "2", "3"],
	["4", "5", "6", "7", "8", "9", "-", "_", ".", K_BACKSPACE],
]
const KEY_SIZE := Vector2(58, 50) # every glyph button is at least this big: the key is a touch target first
const HINT := "D-pad/stick: move  A: select  B: back"
const EMPTY_PREVIEW := "(empty)"
const TYPED_CHARS := "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_. "

var _field: LineEdit # the field this keyboard was opened for; it may lose focus while the keys do
var _text := "" # mirror of the field's text, so the preview still works if the field goes away
var _shift := false
var _closed := false
var _panel: PanelContainer
var _preview: Label
var _shift_button: Button
var _letter_buttons: Dictionary = {} # "a".."z" -> Button, so Shift can relabel them
var _buttons: Dictionary = {} # key -> Button, in creation order
var _rows: Array = [] # each row's buttons, for the horizontal focus wrap


# --- pure text editing -------------------------------------------------------------------------------------------------

# One key press against a text: a single character appends it; "backspace" drops the last character; "clear" empties it.
# Any other key (shift, done, cancel, an unknown name) leaves the text alone.
static func apply_key(text: String, key: String) -> String:
	if key == K_CLEAR:
		return ""
	if key == K_BACKSPACE:
		return text.left(text.length() - 1) if text.length() > 0 else ""
	if key.length() == 1:
		return text + key
	return text


# Shift capitalises letters only; digits and punctuation are unchanged.
static func char_for(key: String, shift: bool) -> String:
	if shift and _is_lower_letter(key):
		return key.to_upper()
	return key


static func _is_lower_letter(key: String) -> bool:
	if key.length() != 1:
		return false
	var code := key.unicode_at(0)
	return code >= 97 and code <= 122 # a-z


# --- opening and closing -----------------------------------------------------------------------------------------------

# Opens the overlay on the root, bound to `field`. There is one keyboard at a time: a second open while one is up (or
# leaving) is ignored. The panel's focus hook owns reopening; this function never opens itself.
static func open(tree: SceneTree, field: LineEdit) -> void:
	if tree == null or tree.root == null or field == null or not is_instance_valid(field):
		return
	for node in tree.get_nodes_in_group(GROUP):
		if node != null and is_instance_valid(node) and not node.is_queued_for_deletion():
			return
	var script: GDScript = load(SCRIPT_PATH)
	if script == null:
		return
	var keyboard = script.new()
	keyboard.name = "OnScreenKeyboard"
	keyboard._field = field
	keyboard._text = field.text
	tree.root.add_child(keyboard)


func _ready() -> void:
	add_to_group(GROUP) # open() is static: the duplicate guard and the panel's hook both look for this group
	layer = LAYER
	if _field != null and is_instance_valid(_field):
		_text = _field.text
	_build()
	_refresh_preview()
	# Deferred: the panel opens this from the field's focus_entered, so move focus only after that signal has settled.
	var start: Button = _buttons.get("a")
	if start != null:
		start.grab_focus.call_deferred()


# Done, Cancel, Escape and B all end here. Edits already went into the field live, so closing changes no text: the
# difference between Done and Cancel is only intent, and "Cancel" simply stops editing without another keystroke.
func _close() -> void:
	if _closed:
		return
	_closed = true
	# Give focus back to the field before the overlay leaves the tree. The panel's focus_entered hook is still guarded
	# while this node is in the tree and in the group, so this does not reopen the keyboard on the way out.
	if _field != null and is_instance_valid(_field) and _field.is_inside_tree() and _field.is_visible_in_tree():
		_field.grab_focus()
	queue_free()


# --- building the overlay ----------------------------------------------------------------------------------------------

func _build() -> void:
	# Full-screen dim: it stops taps and pad/GUI input reaching the panel underneath.
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = UiTheme.SCRIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	# A short screen scrolls to the focused key instead of cutting the bottom row off.
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.follow_focus = true
	add_child(scroll)

	var centre := CenterContainer.new()
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(centre)

	_panel = PanelContainer.new()
	_panel.name = "Plate"
	_panel.theme = UiTheme.build()
	_panel.add_theme_stylebox_override("panel", UiTheme.plate(UiTheme.R_PLATE, UiTheme.SP_5, UiTheme.SP_5))
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	centre.add_child(_panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTheme.SP_3)
	_panel.add_child(column)

	var title := Label.new()
	title.text = "ON-SCREEN KEYBOARD"
	title.theme_type_variation = "Heading"
	column.add_child(title)

	# The current text, shown in the LCD well so a long build name can be read back while typing.
	var preview_box := PanelContainer.new()
	preview_box.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.INK_00, UiTheme.R_CTL, 12, 10, UiTheme.LINE))
	column.add_child(preview_box)
	_preview = Label.new()
	_preview.name = "Preview"
	_preview.theme_type_variation = "Mono"
	_preview.add_theme_font_size_override("font_size", 18)
	_preview.clip_text = true
	_preview.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview.custom_minimum_size = Vector2(0, 26)
	preview_box.add_child(_preview)

	var keys := VBoxContainer.new()
	keys.name = "Keys"
	keys.add_theme_constant_override("separation", UiTheme.SP_2)
	column.add_child(keys)
	_build_grid(keys)
	_build_actions(keys)
	_wire_wrap()

	var hint := Label.new()
	hint.name = "Hint"
	hint.text = HINT
	hint.theme_type_variation = "Muted"
	hint.add_theme_font_size_override("font_size", UiTheme.FONT_SMALL)
	column.add_child(hint)


func _build_grid(parent: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = 10 # one row per ROWS entry; ten columns keep every row aligned
	grid.add_theme_constant_override("h_separation", UiTheme.SP_2)
	grid.add_theme_constant_override("v_separation", UiTheme.SP_2)
	parent.add_child(grid)
	for row_keys in ROWS:
		var row: Array = []
		for key in row_keys:
			var label: String = "Bksp" if key == K_BACKSPACE else key
			var button := _make_key(key, label, KEY_SIZE.x)
			if key == K_BACKSPACE:
				button.tooltip_text = "Backspace"
			grid.add_child(button)
			row.append(button)
		_rows.append(row)


func _build_actions(parent: VBoxContainer) -> void:
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", UiTheme.SP_2)
	parent.add_child(actions)

	_shift_button = _make_key(K_SHIFT, "Shift", 0.0)
	_shift_button.toggle_mode = true
	_shift_button.tooltip_text = "Capital letters"
	_shift_button.toggled.connect(_on_shift_toggled)
	actions.add_child(_shift_button)

	var space := _make_key(" ", "Space", 0.0)
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(space)

	var clear := _make_key(K_CLEAR, "Clear", 0.0)
	actions.add_child(clear)

	var cancel := _make_key(K_CANCEL, "Cancel", 0.0)
	actions.add_child(cancel)

	var done := _make_key(K_DONE, "Done", 0.0)
	done.theme_type_variation = "PrimaryButton"
	actions.add_child(done)

	_rows.append([_shift_button, space, clear, cancel, done])


func _make_key(key: String, label: String, min_width: float) -> Button:
	var button := Button.new()
	button.text = label
	button.focus_mode = Control.FOCUS_ALL # d-pad/stick, Tab and mouse can all reach it
	button.custom_minimum_size = Vector2(min_width, KEY_SIZE.y)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.set_meta("osk_key", key)
	if key.length() == 1 and key != " ":
		button.add_theme_font_size_override("font_size", 20) # the glyph is the button's whole label: make it big
	elif key == K_BACKSPACE:
		button.add_theme_font_size_override("font_size", 14)
	button.pressed.connect(_on_key_pressed.bind(key))
	_buttons[key] = button
	if _is_lower_letter(key):
		_letter_buttons[key] = button
	return button


# Every row wraps left/right within itself (Godot's geometric search stops at the edge of a row). Up/down stay
# geometric: row 3 reaches the action row, and nothing traps the player at the top or bottom.
func _wire_wrap() -> void:
	for row in _rows:
		if row.size() < 2:
			continue
		var first: Button = row[0]
		var last: Button = row[row.size() - 1]
		first.focus_neighbor_left = first.get_path_to(last)
		last.focus_neighbor_right = last.get_path_to(first)


# --- typing and focus --------------------------------------------------------------------------------------------------

func _on_key_pressed(key: String) -> void:
	match key:
		K_DONE, K_CANCEL:
			_close()
		K_BACKSPACE, K_CLEAR:
			_type(key)
		K_SHIFT:
			pass # toggled() carries the state and relabels the letters
		_:
			_type(char_for(key, _shift))


func _on_shift_toggled(on: bool) -> void:
	_shift = on
	for key in _letter_buttons:
		(_letter_buttons[key] as Button).text = key.to_upper() if on else key


func _type(key: String) -> void:
	if _closed:
		return
	# The field is the source of truth when it is still alive: the overlay only edits its text.
	var base := _text
	if _field != null and is_instance_valid(_field):
		base = _field.text
	var next := apply_key(base, key)
	if next == base:
		return
	_text = next
	_push_text()


func _push_text() -> void:
	if _field != null and is_instance_valid(_field):
		if _field.text != _text:
			_field.text = _text
			# LineEdit's text setter does not emit text_changed, but the search box filters live on it.
			_field.text_changed.emit(_text)
		_text = _field.text # max_length may have cut what we set: keep the mirror and preview honest
		_field.caret_column = _text.length() # the keyboard appends, so the caret belongs at the end
	_refresh_preview()


func _refresh_preview() -> void:
	if _preview == null or not is_instance_valid(_preview):
		return
	var empty := _text.is_empty()
	_preview.text = EMPTY_PREVIEW if empty else _text
	_preview.add_theme_color_override("font_color", UiTheme.FAINT if empty else UiTheme.TEXT)


# --- input -------------------------------------------------------------------------------------------------------------

# Focused Buttons already handle ui_accept (A/Enter), ui_left/right/up/down (d-pad/stick/arrows) and mouse clicks.
# Only the two things a Button does not do are handled here: closing on ui_cancel (B/Escape), and letting a physical
# keyboard type/backspace the same characters while the overlay is up. Consuming ui_cancel matters: main.gd also
# listens for B and Escape while Engine setup is open, and the overlay must be the thing they close first.
func _unhandled_input(event: InputEvent) -> void:
	if _closed:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
		return
	# Start/Back close the keyboard before main.gd would read them as "leave Engine setup": the keyboard is the top
	# modal, so its own dismissal must win.
	if event is InputEventJoypadButton and event.pressed and (event.button_index == Gamepad.PAUSE_BUTTON or event.button_index == Gamepad.KILL_BUTTON):
		get_viewport().set_input_as_handled()
		_close()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_BACKSPACE:
			get_viewport().set_input_as_handled()
			_type(K_BACKSPACE)
			return
		if key.unicode > 0:
			var ch := char(key.unicode)
			if TYPED_CHARS.contains(ch):
				get_viewport().set_input_as_handled()
				_type(ch)
