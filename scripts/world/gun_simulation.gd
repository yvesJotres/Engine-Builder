extends Control

const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")
const CannonRange := preload("res://scripts/world/cannon_range.gd")
const NAPOLEON := preload("res://assets/gun_simulation/m1857_napoleon.jpg")
const MAIN_MENU := "res://scenes/main_menu.tscn"

var _range: CannonRange
var _launch: Button
var _inspect: Button
var _status: Label


func _ready() -> void:
	theme = UiTheme.build()
	var background := ColorRect.new()
	background.color = UiTheme.INK_0
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, UiTheme.SP_5)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", UiTheme.SP_4)
	margin.add_child(page)

	var header := HBoxContainer.new()
	page.add_child(header)
	var title := _label("Gun simulation", 34)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var back := Button.new()
	back.text = "Back to main menu"
	back.pressed.connect(_back)
	header.add_child(back)

	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", UiTheme.SP_5)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(content)
	_build_exhibit(content)

	var frame := AspectRatioContainer.new()
	frame.ratio = float(CannonRange.VIEW_SIZE.x) / CannonRange.VIEW_SIZE.y
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(frame)
	var viewport := SubViewport.new()
	viewport.size = CannonRange.VIEW_SIZE
	viewport.own_world_3d = true
	viewport.audio_listener_enable_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_range = CannonRange.new()
	viewport.add_child(_range)
	var screen := TextureRect.new()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(viewport)
	screen.texture = viewport.get_texture()
	frame.add_child(screen)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", UiTheme.SP_3)
	page.add_child(actions)
	_launch = Button.new()
	_launch.name = "LaunchButton"
	_launch.theme_type_variation = "PrimaryButton"
	_launch.pressed.connect(_fire)
	actions.add_child(_launch)
	var reset := Button.new()
	reset.name = "ResetButton"
	reset.text = "Reset range"
	reset.pressed.connect(_range.reset)
	actions.add_child(reset)
	_inspect = Button.new()
	_inspect.name = "InspectButton"
	_inspect.text = "Inspect cannon"
	_inspect.toggle_mode = true
	_inspect.toggled.connect(_inspect_cannon)
	actions.add_child(_inspect)
	_status = _label("", 20)
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_status)

	_range.status_changed.connect(_update_status)
	_range.reset()
	_launch.grab_focus()


func _build_exhibit(content: HBoxContainer) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 0.44
	card.add_theme_stylebox_override("panel", UiTheme.plate())
	content.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTheme.SP_3)
	card.add_child(column)
	column.add_child(_label("M1857 Napoleon", 26))
	column.add_child(_label("American Civil War field cannon", 17, UiTheme.MUTED))

	var photo := TextureRect.new()
	photo.texture = NAPOLEON
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(photo)
	column.add_child(_label("Museum photograph by Dsdugan · CC0", 14, UiTheme.MUTED))
	column.add_child(_label("Firing audio uses Engine Builder’s backfire effect.", 16))


func _label(value: String, font_size: int, color := UiTheme.TEXT) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _update_status(flying: bool, has_launched: bool, contacts: int) -> void:
	if flying:
		_launch.text = "In motion…"
	elif has_launched:
		_launch.text = "Launch again"
	else:
		_launch.text = "Launch"
	_status.text = "Blocks hit: %d / %d" % [contacts, CannonRange.BLOCK_COUNT]


func _fire() -> void:
	_inspect.button_pressed = false
	_range.launch()


func _inspect_cannon(active: bool) -> void:
	_inspect.text = "Return to range" if active else "Inspect cannon"
	_range.set_inspection(active)


func _back() -> void:
	get_tree().change_scene_to_file(MAIN_MENU)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()
