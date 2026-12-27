extends CanvasLayer

const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")

var _panel: PanelContainer
var _box: VBoxContainer
var _scroll: ScrollContainer
var _toggle: Button
var _engine_data: Label
var _sensors: Label
var _content: VBoxContainer
var _metrics: PanelContainer
var _rpm: Label
var _torque: Label
var _power: Label
var _dyno_body: VBoxContainer
var _dyno_toggle: Button
var _readings: VBoxContainer
var _sensor_rows: VBoxContainer
var _last_engine_text := ""
var _last_sensor_text := ""
var _engine_rows: Array[Label] = []
var _sensor_values: Array[Label] = []
var _engine_names: Array = []
var _sensor_names: Array = []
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
	_toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var header_style := UiTheme.box(UiTheme.INK_3, UiTheme.R_CTL, UiTheme.SP_3, UiTheme.SP_1, UiTheme.LINE_HI)
	header_style.set_border_width_all(0)
	header_style.border_width_left = 3
	header_style.border_color = UiTheme.HOT
	_toggle.add_theme_stylebox_override("normal", header_style)
	_toggle.add_theme_font_override("font", UiTheme.font(UiTheme.Face.UI, 600))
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
	content.add_child(_heading("TELEMETRY", true))
	_metrics = PanelContainer.new()
	_metrics.add_theme_stylebox_override("panel", UiTheme.plate(UiTheme.R_CARD, UiTheme.SP_3, UiTheme.SP_2, UiTheme.INK_2))
	content.add_child(_metrics)
	var metrics_row := HBoxContainer.new()
	metrics_row.add_theme_constant_override("separation", UiTheme.SP_2)
	_metrics.add_child(metrics_row)
	_rpm = _metric(metrics_row, "RPM")
	_torque = _metric(metrics_row, "TORQUE · N·m")
	_power = _metric(metrics_row, "POWER · hp")
	_metrics.visible = false
	_dyno_toggle = Button.new()
	_dyno_toggle.text = "Dyno cell  ▸"
	_dyno_toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_dyno_toggle.custom_minimum_size.y = UiTheme.TOUCH_MIN
	_dyno_toggle.pressed.connect(_toggle_dyno)
	content.add_child(_dyno_toggle)
	_dyno_body = VBoxContainer.new()
	_dyno_body.visible = false
	content.add_child(_dyno_body)
	content.add_child(_heading("ENGINE READINGS"))
	_readings = VBoxContainer.new()
	_readings.add_theme_constant_override("separation", 1)
	content.add_child(_readings)
	_engine_data = _label(content, UiTheme.TEXT)
	_engine_data.visible = false
	content.add_child(_heading("TEMPERATURE & MIXTURE"))
	_sensor_rows = VBoxContainer.new()
	_sensor_rows.add_theme_constant_override("separation", 1)
	content.add_child(_sensor_rows)
	_sensors = _label(content, UiTheme.TEXT)
	_sensors.visible = false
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
	_dyno_body.add_child(control)

func _toggle_dyno() -> void:
	_dyno_body.visible = not _dyno_body.visible
	_dyno_toggle.text = "Dyno cell  ▾" if _dyno_body.visible else "Dyno cell  ▸"


# A section head: smaller, bolder, muted — below a plate title, above a row label.
func _heading(text: String, accent := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UiTheme.font(UiTheme.Face.UI, 600))
	label.add_theme_font_size_override("font_size", UiTheme.FONT_SMALL)
	label.add_theme_color_override("font_color", UiTheme.HOT_HI if accent else UiTheme.MUTED)
	return label

func _metric(parent: Control, caption: String) -> Label:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 0)
	parent.add_child(column)
	var title := Label.new()
	title.text = caption
	title.add_theme_font_override("font", UiTheme.font(UiTheme.Face.UI, 600))
	title.add_theme_font_size_override("font_size", UiTheme.FONT_SMALL)
	title.add_theme_color_override("font_color", UiTheme.MUTED)
	column.add_child(title)
	var value := Label.new()
	value.text = "—"
	value.add_theme_font_override("font", UiTheme.font(UiTheme.Face.NUM, 600))
	value.add_theme_font_size_override("font_size", UiTheme.FONT_HEAD)
	value.add_theme_color_override("font_color", UiTheme.TEXT)
	column.add_child(value)
	return value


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
	# Keep the public text interface and retain unrecognized readouts verbatim.
	var lines := text.split("\n")
	var parts := lines[0].split("   ") if not lines.is_empty() else PackedStringArray()
	var has_metrics := lines.size() >= 2 and parts.size() == 2 and parts[0].begins_with("RPM ") and parts[1].begins_with("Instant crank torque ") and lines[1].begins_with("Instant power ")
	_metrics.visible = has_metrics
	if has_metrics:
		_rpm.text = parts[0].trim_prefix("RPM ")
		_torque.text = parts[1].trim_prefix("Instant crank torque ").trim_suffix(" N·m")
		_power.text = lines[1].trim_prefix("Instant power ").trim_suffix(" hp")
		_engine_data.text = "\n".join(lines.slice(2))
	else:
		_engine_data.text = text


func set_sensors(text: String) -> void:
	_sensors.text = text

# The caller may append the optional compressor reading to _engine_data after
# set_engine_data. Refresh from the final text once per frame to include it.
func _process(_delta: float) -> void:
	if _engine_data == null:
		return
	if _last_engine_text != _engine_data.text:
		_last_engine_text = _engine_data.text
		_render_rows(_readings, _engine_rows, _engine_names, _last_engine_text)
	if _last_sensor_text != _sensors.text:
		_last_sensor_text = _sensors.text
		_render_rows(_sensor_rows, _sensor_values, _sensor_names, _last_sensor_text)

const READING_PREFIXES := [
	["BMEP ", "BMEP"], ["IMEP ", "IMEP"], ["ηm ", "Mechanical efficiency"],
	["VE ", "Volumetric efficiency"], ["BSFC ", "BSFC"], ["ηb ", "Brake efficiency"],
	["Pmax ", "Peak pressure"], ["CA50 ", "CA50"], ["10–90 ", "Burn duration 10–90"],
	["Intake ", "Intake pressure"], ["Air ", "Air temperature"], ["Throttle ", "Throttle"],
	["Clutch ", "Clutch"], ["Fuel ", "Fuel mass"], ["Mixture target ", "Mixture target"],
	["Timing ", "Timing"], ["Knocks ", "Knocks"], ["Audio ", "Audio"],
	["E-compressor: ", "E-compressor"], ["Battery ", "Battery (estimated)"],
	["Last-cycle chamber peak: mean ", "Chamber peak, mean"],
	["Hottest cylinder ", "Hottest cylinder"], ["Headers ", "Headers"],
	["Header ", "Header"], ["Exhaust ", "Exhaust"], ["O2 ", "O₂"],
]

func _reading_pairs(text: String) -> Array:
	var pairs := []
	# The optional compressor line uses two spaces between its readings.
	for line in text.replace("  Battery ", "   Battery ").split("\n", false):
		for field in line.split("   ", false):
			var found := false
			for prefix in READING_PREFIXES:
				if field.begins_with(prefix[0]):
					pairs.append([prefix[1], field.trim_prefix(prefix[0])])
					found = true
					break
			if not found:
				pairs.append(["Fuel flow" if field.ends_with(" g/s") else "", field])
	return pairs

func _render_rows(parent: VBoxContainer, values: Array[Label], names: Array, text: String) -> void:
	var pairs := _reading_pairs(text)
	var new_names := []
	for pair in pairs:
		new_names.append(pair[0])
	if names != new_names:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
		values.clear()
		names.assign(new_names)
		for i in pairs.size():
			var plate := PanelContainer.new()
			plate.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.INK_2 if i % 2 == 0 else UiTheme.PLATE_BG, 0, UiTheme.SP_2, UiTheme.SP_1))
			parent.add_child(plate)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", UiTheme.SP_2)
			plate.add_child(row)
			var caption := Label.new()
			caption.text = pairs[i][0]
			caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			caption.add_theme_color_override("font_color", UiTheme.MUTED)
			caption.add_theme_font_override("font", UiTheme.font(UiTheme.Face.UI, 500))
			row.add_child(caption)
			var value := Label.new()
			value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			value.add_theme_font_override("font", UiTheme.font(UiTheme.Face.MONO, 400))
			value.add_theme_font_size_override("font_size", UiTheme.FONT_SMALL + 1)
			value.add_theme_color_override("font_color", UiTheme.TEXT)
			row.add_child(value)
			values.append(value)
	for i in pairs.size():
		values[i].text = pairs[i][1]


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
	track.bg_color = UiTheme.INK_2
	track.content_margin_left = 6
	track.content_margin_right = 6
	bar.add_theme_stylebox_override("scroll", track)
	var roles := {"grabber": UiTheme.SCROLL_THUMB, "grabber_highlight": UiTheme.EDGE_HI, "grabber_pressed": UiTheme.HOT}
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
