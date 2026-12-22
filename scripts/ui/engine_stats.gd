extends CanvasLayer

const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")

var _panel: PanelContainer
var _box: VBoxContainer
var _scroll: ScrollContainer
var _toggle: Button
var _engine_data: Label
var _sensors: Label
var _content: VBoxContainer
var bottom_reserve := 266.0 # px kept clear under the panel for the dash
var _folded := false # true while the toggle row lives inside the scroll content (see _fit)

# t_4d731989: a window short enough to crush the card left the scroll viewport at 0 px (720x400 sheet: the
# anchor rect is exactly the 80 px of chrome — plate padding 28 + toggle 44 + separation 8 — so the readout
# was unreachable and only the header plate remained). Two floors, mirroring ControlPanel._fit_page_area:
# below FOLD_BELOW of unfolded viewport the fixed toggle folds into the scroll content; and the viewport
# carries a hard MIN_VIEWPORT minimum, paid for by growing the card past the reserve only when the window no
# longer fits band + dash + card (at 720x400 the fold alone leaves 52 px, so the card never grows there).
const FOLD_BELOW := 48.0 # unfolded viewport under one touch row + margin: fold the toggle into the scroll
const MIN_VIEWPORT := 44.0 # one touch row of live readout, always


func _ready() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_panel.offset_left = -396
	_panel.offset_right = -16
	_panel.offset_top = UiTheme.TOP_BAND # R1: the perf strip owns the top band; the card starts below it
	_panel.offset_bottom = -bottom_reserve
	_panel.theme = UiTheme.build()
	_panel.theme_type_variation = "PlateBox"
	add_child(_panel)
	var box := VBoxContainer.new()
	_box = box
	box.add_theme_constant_override("separation", UiTheme.SP_2)
	_panel.add_child(box)
	_toggle = Button.new()
	_toggle.text = "ENGINE STATS  ▾"
	_toggle.tooltip_text = "Show or hide live engine statistics"
	_toggle.custom_minimum_size.y = UiTheme.TOUCH_MIN # F18: the toggle is a legal touch target too
	_toggle.focus_mode = Control.FOCUS_NONE
	_toggle.pressed.connect(_toggle_stats)
	box.add_child(_toggle)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.custom_minimum_size.y = MIN_VIEWPORT # t_4d731989 floor 2: the viewport is never smaller than a touch row
	_afford_scroll(_scroll, UiTheme.PLATE_BG) # R11: grabber strip + cut-edge fade; a fresh Theme gives the bar no width otherwise
	box.add_child(_scroll)
	var content := VBoxContainer.new()
	_content = content
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", UiTheme.SP_2)
	_scroll.add_child(content)
	# F36: the dump is grouped under section heads; F15: and the foot spacer means the last line is never
	# sliced mid-glyph by the panel bottom again.
	content.add_child(_heading("TELEMETRY"))
	_engine_data = _label(content, UiTheme.TEXT)
	content.add_child(_heading("TEMPERATURE & MIXTURE"))
	_sensors = _label(content, UiTheme.TEXT)
	var foot := Control.new()
	foot.custom_minimum_size = Vector2(0, UiTheme.SP_3)
	content.add_child(foot)
	if OS.has_feature("mobile"):
		_toggle_stats()
	_panel.resized.connect(_fit) # t_4d731989: refit every time the card's rect lands (resize, reserve change, expand)
	_fit.call_deferred() # the first sort runs before main.gd parents the DYNO CELL control; refit once it has


# t_4d731989 floor 1, mirroring ControlPanel._fit_page_area: on a short card the fixed toggle row alone
# fills it and the scroll viewport lands at 0 px, so the toggle folds into the top of the scroll content
# and the readout scrolls under it. avail is the viewport size either way it stays unfolded.
func _fit() -> void:
	if _panel == null or _scroll == null or not _scroll.visible:
		return # collapsed: the toggle must be on the header plate, and _fit runs again on expand
	var avail := _panel.size.y - (2.0 * UiTheme.PAD + UiTheme.SP_2 + UiTheme.TOUCH_MIN)
	if _folded:
		if avail >= FOLD_BELOW:
			_content.remove_child(_toggle)
			_box.add_child(_toggle)
			_box.move_child(_toggle, 0)
			_folded = false
	elif avail < FOLD_BELOW:
		_box.remove_child(_toggle)
		_content.add_child(_toggle)
		_content.move_child(_toggle, 0)
		_folded = true


# Shared scroll layout owns both controls and readings, preventing overlays.
func add_controls(control: Control) -> void:
	_content.add_child(control)
	_content.move_child(control, 1 if _folded else 0) # a folded toggle keeps the top slot


# A section head: smaller, bolder, muted — below a plate title, above a row label.
func _heading(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UiTheme.font(UiTheme.Face.UI, 600))
	label.add_theme_font_size_override("font_size", UiTheme.FONT_SMALL)
	label.add_theme_color_override("font_color", UiTheme.MUTED)
	return label


func _label(parent: Control, colour: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_font_override("font", UiTheme.font(UiTheme.Face.MONO, 400))
	label.add_theme_color_override("font_color", colour)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _toggle_stats() -> void:
	var expand := not _scroll.visible
	if not expand and _folded:
		_content.remove_child(_toggle) # t_4d731989: collapsing must leave the toggle on the header plate
		_box.add_child(_toggle)
		_box.move_child(_toggle, 0)
		_folded = false
	_scroll.visible = expand
	_toggle.text = "ENGINE STATS  ▾" if expand else "ENGINE STATS  ▸"
	_panel.anchor_bottom = 1.0 if expand else 0.0
	_panel.offset_bottom = -bottom_reserve if expand else 118.0
	if expand:
		_fit.call_deferred() # t_4d731989: fold again at once if this card height wants the folded look


func set_engine_data(text: String) -> void:
	_engine_data.text = text


func set_sensors(text: String) -> void:
	_sensors.text = text


# The dash under the panel changes height with its style; the panel stops above it.
func set_bottom_reserve(px: float) -> void:
	bottom_reserve = px
	if _scroll.visible:
		_panel.offset_bottom = -px


# R11 (phone scroll affordance), the same local treatment as the control panel's scroll: a fresh Theme
# derives the VScrollBar width from the track stylebox minimum, which is empty, so the card cut its rows
# (the Drum on row mid-glyph at 960x540) with no grabber in sight. The strip gets 12 px from the track
# margins, the pill a 44 px minimum length from the grabber margins, in the theme's EDGE roles; the
# built-in scroll hints fade the cut edge. Colours are the unchanged tokens; no theme token is touched.
func _afford_scroll(scroll: ScrollContainer, plate: Color) -> void:
	var bar := scroll.get_v_scroll_bar()
	var track := StyleBoxFlat.new()
	track.content_margin_left = 6
	track.content_margin_right = 6
	bar.add_theme_stylebox_override("scroll", track)
	var roles := {"grabber": UiTheme.EDGE, "grabber_highlight": UiTheme.EDGE_HI, "grabber_pressed": UiTheme.HOT}
	for role in roles:
		var pill := StyleBoxFlat.new()
		pill.bg_color = roles[role]
		pill.set_corner_radius_all(4)
		pill.content_margin_left = 2
		pill.content_margin_right = 2
		pill.content_margin_top = UiTheme.TOUCH_MIN / 2.0
		pill.content_margin_bottom = UiTheme.TOUCH_MIN / 2.0
		bar.add_theme_stylebox_override(role, pill)
	var hint := GradientTexture2D.new()
	hint.width = 4
	hint.height = UiTheme.PAD
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	hint.gradient = grad
	hint.fill = GradientTexture2D.FILL_LINEAR
	hint.fill_from = Vector2(0.0, 0.0)
	hint.fill_to = Vector2(0.0, 1.0)
	scroll.add_theme_icon_override("scroll_hint_vertical", hint)
	scroll.add_theme_color_override("scroll_hint_vertical_color", plate)
	scroll.scroll_hint_mode = ScrollContainer.SCROLL_HINT_MODE_ALL
