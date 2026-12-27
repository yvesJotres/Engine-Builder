extends CanvasLayer

# Wide workbench. Reuse the panel's actual buttons so shortcuts, drawers and
# the tutorial still refer to the same controls after a window resize.
const UI := preload("res://scripts/ui/theme/ui_theme.gd")
const MIN_WIDTH := 1280.0
signal menu_requested

var _setup: ControlPanel
var _stats: CanvasLayer
var _bar: HBoxContainer
var _home: VBoxContainer
var _slot: int
var _focus_button: Button
var _prior_visibility := Vector2i.ONE
var _docked := false
var _allowed := true
var _camera := "Vehicle"


func build(panel: ControlPanel, stats: CanvasLayer) -> void:
	layer = 2
	_setup = panel
	_stats = stats
	_home = panel.workspace_rows[0].get_parent()
	_slot = panel.workspace_rows[0].get_index()
	_bar = HBoxContainer.new()
	_bar.theme = UI.build(16)
	_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_bar.offset_left = 16
	_bar.offset_right = -216
	_bar.offset_top = 10
	_bar.offset_bottom = 54
	_bar.add_theme_constant_override("separation", 12)
	add_child(_bar)
	var mark := Control.new()
	mark.custom_minimum_size.x = 34
	mark.draw.connect(func() -> void:
		for i in 3:
			var x := 2.0 + i * 9
			mark.draw_colored_polygon(PackedVector2Array([Vector2(x, 32), Vector2(x+7, 12),
				Vector2(x+13, 12), Vector2(x+6, 32)]), UI.HOT if i == 2 else UI.TEXT))
	_bar.add_child(mark)
	var title := Label.new()
	title.text = "ENGINE BUILDER"
	title.add_theme_font_override("font", UI.font(UI.Face.NUM, 700))
	title.add_theme_font_size_override("font_size", 24)
	_bar.add_child(title)
	_space()
	_space()
	_focus_button = _button("Focus", "Hide setup and statistics for a clear view")
	_focus_button.toggle_mode = true
	_focus_button.toggled.connect(_focus)
	_button("Menu", "Pause and open settings (Esc)").pressed.connect(func() -> void: menu_requested.emit())
	for drawer in [panel.builds_toggle, panel.parts_toggle]:
		drawer.toggled.connect(_show_drawer)
	get_viewport().size_changed.connect(layout)
	layout()


func _space() -> void:
	var space := Control.new()
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.add_child(space)


func _button(caption: String, hint: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.tooltip_text = hint
	button.custom_minimum_size = Vector2(82, UI.TOUCH_MIN)
	button.focus_mode = Control.FOCUS_NONE
	_bar.add_child(button)
	return button


func _show_drawer(open: bool) -> void:
	if open and _docked:
		_focus_button.button_pressed = false
		_setup.show()


func find_setting() -> void:
	_focus_button.button_pressed = false
	_setup.show()
	_setup._search.grab_focus()
	_setup._search.select_all()


func _focus(on: bool) -> void:
	if on:
		_prior_visibility = Vector2i(int(_setup.visible), int(_stats.visible))
	_setup.visible = not on and _prior_visibility.x != 0
	_stats.visible = not on and _prior_visibility.y != 0
	_focus_button.text = "Restore" if on else "Focus"


func select_camera(view: String) -> void:
	_camera = view
	for i in 2:
		var button: Button = _setup.workspace_rows[1].get_child(i)
		if _docked and button.text == view + " view":
			button.add_theme_color_override("font_color", UI.HOT_HI)
		else:
			button.remove_theme_color_override("font_color")


func set_available(allowed: bool) -> void:
	_allowed = allowed
	layout()


func layout() -> void:
	var wide := _allowed and get_viewport().get_visible_rect().size.x >= MIN_WIDTH
	visible = wide
	if wide:
		_setup._frame.offset_top = UI.TOP_BAND
	if wide == _docked:
		return
	_docked = wide
	if not wide:
		_focus_button.button_pressed = false
		_setup._apply_geometry()
	for i in 2:
		var row := _setup.workspace_rows[i]
		row.reparent(_bar if wide else _home, false)
		row.get_parent().move_child(row, 3 if wide else _slot + i)
		row.custom_minimum_size.x = ([176, 416][i] if wide else 0)
	select_camera(_camera)
	_setup._fit_page_area.call_deferred()
