class_name ToggleSwitch
extends Control

const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")

# An on/off switch for the control panel: a pill with a sliding knob and its state written beside it. It keeps the dropdown's
# interface, so the panel's code does not change: selected is 0 (Off) or 1 (On), select() changes it without a signal, and
# item_selected fires when the rider taps it.

signal item_selected(index: int)

const TRACK_W := 46.0
const TRACK_H := 24.0
const KNOB_INSET := 3.0
const TRACK_OFF := UiTheme.INK_4
const TRACK_ON := UiTheme.HOT
const KNOB := UiTheme.TEXT
const TEXT_ON := UiTheme.TEXT
const TEXT_OFF := UiTheme.MUTED
const TEXT_SIZE := 16

var _items: Array[String] = []
var _selected := 0

# A locked switch shows its state dimmed and ignores taps (used for aids that are not built yet).
var disabled := false:
	set(value):
		disabled = value
		modulate = Color(1.0, 1.0, 1.0, 0.45 if value else 1.0)
		mouse_default_cursor_shape = Control.CURSOR_ARROW if value else Control.CURSOR_POINTING_HAND
		queue_redraw()


var selected: int:
	get:
		return _selected
	set(value):
		_selected = clampi(value, 0, maxi(_items.size() - 1, 0))
		queue_redraw()


var item_count: int:
	get:
		return _items.size()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	# Rule 2: the hit box is the touch floor, not the visual track — the 24 px pill stays 24 px and centres in 44.
	custom_minimum_size = Vector2(TRACK_W + 80.0, maxf(TRACK_H + 12.0, float(UiTheme.TOUCH_MIN)))


func add_item(text: String) -> void:
	_items.append(text)
	queue_redraw()


func get_item_text(index: int) -> String:
	return _items[index] if index >= 0 and index < _items.size() else ""


func select(index: int) -> void:
	selected = index


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	# Taps reach here as mouse events too (touch is emulated as mouse), so only the mouse button and the accept key count.
	var tapped: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if tapped or event.is_action_pressed("ui_accept"):
		_toggle()
		accept_event()


func _toggle() -> void:
	if _items.size() < 2:
		return
	selected = (_selected + 1) % _items.size()
	item_selected.emit(_selected)


func _draw() -> void:
	var on := _selected == 1
	var top := (size.y - TRACK_H) * 0.5
	var track := StyleBoxFlat.new()
	track.bg_color = TRACK_ON if on else TRACK_OFF
	track.set_corner_radius_all(int(TRACK_H * 0.5))
	draw_style_box(track, Rect2(0.0, top, TRACK_W, TRACK_H))
	var knob_r := TRACK_H * 0.5 - KNOB_INSET
	var knob_x := TRACK_W - KNOB_INSET - knob_r if on else KNOB_INSET + knob_r
	draw_circle(Vector2(knob_x, size.y * 0.5), knob_r, KNOB)
	var text := get_item_text(_selected)
	var colour := TEXT_ON if on else TEXT_OFF
	draw_string(UiTheme.font(UiTheme.Face.UI, 500), Vector2(TRACK_W + 10.0, size.y * 0.5 + TEXT_SIZE * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, colour)
	if has_focus():
		draw_rect(Rect2(Vector2.ZERO, size), UiTheme.FLASH, false, 2.0) # the shared focus grammar: a white ring (rule 5)
