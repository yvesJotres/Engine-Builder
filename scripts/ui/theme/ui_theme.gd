extends RefCounted

# The one place the game's look is defined: every colour, radius, size and font, and the Theme built from them. It mirrors the :root tokens of
# docs/ui_design/engine_builder_ui.html (names match, with - turned into _), so a change to the design is a change here and nowhere else.
# Loaded by preload, not a class_name: a patch cannot add a global class to an installed app. Use:
#     const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")
#     root_control.theme = UiTheme.build()
# Visual language: calm flat plates separated by tone and hairlines, no blur, glow or shadow. Two radii only (controls 6, plates 10).
# One hot colour for the needle, primary actions, the tab underline and "changed" marks; a selected option is a lighter fill, not an accent.

# ---- colour tokens ----
const INK_0 := Color("0a0c10") # page
const INK_00 := Color("0b0e13") # the LCD window
const INK_1 := Color("12151c") # plates
const INK_2 := Color("181c25") # fields, lamps
const INK_3 := Color("202530") # buttons, bar tracks
const INK_4 := Color("2b313e") # hover, selected
const LINE := Color("242a35")
const LINE_HI := Color("343c4a")
const EDGE := Color("6b7480") # control boundary: >= 3:1 on every plate (rule 1, WCAG 1.4.11). Enabled reads enabled.
const EDGE_HI := Color("7f8998") # the same boundary on a hover or pressed fill, which is darker against it
const CONTROL_LINE := Color("606a79") # quieter boundary for neutral controls
const SCROLL_THUMB := Color("586271")
const DANGER_BG := Color("3a1d1a") # the destructive button's fill: red without a thin outline that reads disabled
const TEXT := Color("eceef3")
const MUTED := Color("9aa4b6")
const FAINT := Color("8d97aa")
const HOT := Color("e8703a")
const HOT_HI := Color("ff8a54")
const HOT_INK := Color("1a0d06") # text on a hot button
const DATA_TORQUE := Color("62a6ff") # blue is data only
const DATA_POWER := Color("f3b13f")
const OK := Color("3cc069")
const OK_TEXT := Color("5ed185") # the brighter step of the same green: body-size status copy (R8 nit, sheet E)
const OK_DEEP := Color("17562c")
const KILL := Color("d9433a")
const KILL_LAMP := Color("c8372e")
const KILL_TEXT := Color("ff8d85")
const WARN := Color("f3b13f")
const ZONE := Color("dfe3ec") # a gauge arc below the amber zone
const TICK := Color("7d8798") # gauge ticks: 5.3:1 on the LCD window, so the scale is readable
const BAND_AMBER := Color("96732f") # gauge zone bands: >= 3:1 on the LCD, not near-black decorative fills
const BAND_RED := Color("a64537")
const FLASH := Color("ffffff")
const PLATE_BG := Color(0.0705882, 0.0823529, 0.109804, 1.0) # plates are solid ink: scene text must not bleed through them (F15/F20/F30)
const PAD_BG := Color(0.0705882, 0.0823529, 0.109804, 0.72) # touch pads
const SCRIM := Color(0.0235294, 0.027451, 0.0392157, 0.55) # behind a dialog: 55% dim, the modal band

# ---- shape and size tokens ----
const R_CTL := 6 # controls
const R_PLATE := 10 # plates and cards
const R_CARD := 8 # list rows, charts
const FONT_UI := 15 # body text
const FONT_SMALL := 13
const FONT_HEAD := 21 # dialog title
const FONT_TITLE := 26
# One spacing scale (rule 6): every gap and pad in the UI comes from these, not from eyeballed numbers.
const SP_1 := 4
const SP_2 := 8
const SP_3 := 12
const SP_4 := 16
const SP_5 := 24
const SP_6 := 32
const GAP := SP_2 # kept: existing call sites read GAP and PAD
const PAD := 14 # plate padding
const TOUCH_MIN := 44 # the smallest touch target in the game, in px (rule 2)
const TOP_BAND := 64 # R1: the top safe area. The perf strip owns y 8..58; nothing below it may start above this.


# The one thousands convention (rule 9): a space groups thousands — 8 600 rpm, 12 345 MB — everywhere the game prints a big number.
static func thousands(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += " "
		out += digits[i]
	return ("-" if value < 0 else "") + out


# An rpm readout in the one convention, rounded to the nearest 10 the way the gauges already do.
static func rpm_text(rpm: float) -> String:
	return thousands(roundi(rpm / 10.0) * 10)

# ---- fonts: Barlow for text, Barlow Condensed for gauge numerals, IBM Plex Mono for readouts (OFL, assets/fonts) ----
enum Face { UI, NUM, MONO }
const _FILES := {
	Face.UI: {400: "Barlow-Regular", 500: "Barlow-Medium", 600: "Barlow-SemiBold", 700: "Barlow-SemiBold"},
	Face.NUM: {400: "BarlowCondensed-Medium", 500: "BarlowCondensed-Medium", 600: "BarlowCondensed-SemiBold", 700: "BarlowCondensed-Bold"},
	Face.MONO: {400: "IBMPlexMono-Regular", 500: "IBMPlexMono-Medium", 600: "IBMPlexMono-Medium", 700: "IBMPlexMono-Medium"},
}
static var _font_cache := {}


# A font face at a CSS-style weight (400, 500, 600, 700); the engine's font when a file is missing, so a patch without the assets still draws text.
static func font(face: int = Face.UI, weight: int = 500) -> Font:
	var key := face * 1000 + weight
	if not _font_cache.has(key):
		var path := "res://assets/fonts/%s.ttf" % _FILES[face][weight]
		_font_cache[key] = load(path) if ResourceLoader.exists(path) else ThemeDB.fallback_font
	return _font_cache[key]


# ---- boxes ----
static func box(fill: Color, radius := R_CTL, margin_h := 14, margin_v := 9, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin_h
	s.content_margin_right = margin_h
	s.content_margin_top = margin_v
	s.content_margin_bottom = margin_v
	if border.a > 0.0:
		s.set_border_width_all(1)
		s.border_color = border
	return s


# A plate (panel, card, tag, cluster backdrop): the translucent ink, a hairline edge, no shadow.
static func plate(radius := R_PLATE, pad_h := PAD, pad_v := PAD, fill := PLATE_BG) -> StyleBoxFlat:
	return box(fill, radius, pad_h, pad_v, LINE)


# The selected look for a tab (not a button): a hot underline, no fill. Underline means "the tab you are on", and nothing else (rule 4).
static func selected_box() -> StyleBoxFlat:
	var s := box(INK_4)
	s.border_width_bottom = 2
	s.border_color = HOT
	return s


# The toggled-on look for a button: a pressed-in lighter fill with a bright boundary. No underline: that grammar is the tabs'.
static func pressed_box() -> StyleBoxFlat:
	return box(INK_4, R_CTL, 14, 9, EDGE_HI)


static func focus_box() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.set_corner_radius_all(R_CTL)
	s.set_border_width_all(2)
	s.border_color = FLASH
	# R10: the ring is drawn 2 px INSIDE the control, not on its rect. A flush ring ate the gap between
	# HOLD TO START and its neighbours; with the inset, every ring keeps the container separation as clearance.
	s.expand_margin_left = 2.0
	s.expand_margin_top = 2.0
	s.expand_margin_right = 2.0
	s.expand_margin_bottom = 2.0
	return s


# One button's states for a fill: normal, hover, pressed, hover over pressed, keyboard focus, disabled.
# A neutral fill (dark) gets the EDGE boundary so an enabled control reads as a control, never as a disabled block.
# A coloured fill (HOT, the kill green/red) already clears 3:1 on its own and needs no border.
static func button_states(fill := INK_3, hover := INK_4, _text_ink := TEXT, outline := Color.TRANSPARENT) -> Dictionary:
	var neutral := fill.get_luminance() < 0.06 and outline.a == 0.0 and fill != HOT
	var edge := outline if outline.a > 0.0 else (CONTROL_LINE if neutral else Color.TRANSPARENT)
	var hover_edge := EDGE_HI if neutral and outline.a == 0.0 else outline
	return {
		"normal": box(fill, R_CTL, 14, 9, edge),
		"hover": box(hover, R_CTL, 14, 9, hover_edge),
		"pressed": pressed_box() if neutral else box(hover, R_CTL, 14, 9, outline),
		"hover_pressed": pressed_box() if neutral else box(hover, R_CTL, 14, 9, outline),
		"focus": focus_box(),
		"disabled": box(Color(fill, 0.4), R_CTL, 14, 9, Color(edge, 0.35)),
	}


static func _style_button_type(t: Theme, type: String, states: Dictionary, ink: Color, ink_hover: Color) -> void:
	for state in states:
		t.set_stylebox(state, type, states[state])
	t.set_color("font_color", type, ink)
	t.set_color("font_hover_color", type, ink_hover)
	t.set_color("font_pressed_color", type, TEXT)
	t.set_color("font_hover_pressed_color", type, TEXT)
	t.set_color("font_focus_color", type, ink_hover) # focus must never fall back to the engine default, whatever colour it is
	t.set_color("font_disabled_color", type, Color(MUTED, 0.7))


# The Theme for a whole screen. Variations: "PrimaryButton" (hot), "DangerButton" (outlined red), "RunButton" (green), "KilledButton" (red),
# "PlateBox" (PanelContainer), "TagBox", "Heading", "Muted", "Mono".
static func build(font_size := FONT_UI) -> Theme:
	var t := Theme.new()
	t.default_font = font(Face.UI, 500)
	t.default_font_size = font_size
	t.set_color("font_color", "Label", TEXT)
	t.set_font("font", "Label", font(Face.UI, 500))

	var states := button_states()
	for type in ["Button", "OptionButton", "CheckButton", "MenuButton"]:
		_style_button_type(t, type, states, TEXT, Color.WHITE)
		t.set_font("font", type, font(Face.UI, 500))
		# Rule 2, set once instead of per screen: a button is a target before it is a label, so the theme's own minimum
		# height is the touch floor. Anything that only needed 40 px now gets 44 without a per-file override.
		t.set_constant("minimum_height", type, TOUCH_MIN)

	t.add_type("PrimaryButton")
	t.set_type_variation("PrimaryButton", "Button")
	var primary := button_states(HOT, HOT_HI)
	primary["pressed"] = box(HOT_HI)
	primary["hover_pressed"] = box(HOT_HI)
	_style_button_type(t, "PrimaryButton", primary, HOT_INK, HOT_INK)
	t.set_font("font", "PrimaryButton", font(Face.UI, 600))
	t.set_color("font_pressed_color", "PrimaryButton", HOT_INK)

	t.add_type("DangerButton")
	t.set_type_variation("DangerButton", "Button")
	# a filled dark-red button with a red edge and bright red label: legible, destructive, and never mistaken for a disabled block (F4)
	_style_button_type(t, "DangerButton", button_states(DANGER_BG, DANGER_BG.lightened(0.12), TEXT, KILL_LAMP), KILL_TEXT, KILL_TEXT)

	t.add_type("RunButton")
	t.set_type_variation("RunButton", "Button")
	_style_button_type(t, "RunButton", button_states(OK_DEEP, OK_DEEP.lightened(0.1), TEXT, OK), TEXT, TEXT)

	t.add_type("KilledButton")
	t.set_type_variation("KilledButton", "Button")
	_style_button_type(t, "KilledButton", button_states(KILL_LAMP, KILL_LAMP.lightened(0.1)), FLASH, FLASH)

	# fields (and the one inside a spin box): an ink-2 well with a boundary you can see, and the focus ring grammar
	t.set_stylebox("normal", "LineEdit", box(INK_2, R_CTL, 11, 9, CONTROL_LINE))
	t.set_stylebox("focus", "LineEdit", box(INK_2, R_CTL, 11, 9, FLASH))
	t.set_stylebox("read_only", "LineEdit", box(INK_1, R_CTL, 11, 9, LINE))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", FAINT)
	t.set_color("caret_color", "LineEdit", HOT)
	t.set_color("selection_color", "LineEdit", Color(HOT, 0.35))
	t.set_font("font", "LineEdit", font(Face.MONO, 500))

	# pop-up lists and tooltips
	var popup := box(INK_1, R_PLATE, 6, 6, LINE_HI)
	t.set_stylebox("panel", "PopupMenu", popup)
	t.set_stylebox("panel", "PopupPanel", popup)
	t.set_stylebox("hover", "PopupMenu", box(INK_4, R_CTL, 8, 4))
	t.set_constant("v_separation", "PopupMenu", 8)
	t.set_stylebox("panel", "TooltipPanel", box(INK_2, R_CTL, 10, 6, LINE_HI))
	t.set_color("font_color", "TooltipLabel", TEXT)

	# plates
	t.set_stylebox("panel", "PanelContainer", plate())
	t.set_stylebox("panel", "Panel", plate())
	t.add_type("TagBox")
	t.set_type_variation("TagBox", "PanelContainer")
	t.set_stylebox("panel", "TagBox", plate(R_CTL, 12, 6))
	t.add_type("PlateBox")
	t.set_type_variation("PlateBox", "PanelContainer")
	t.set_stylebox("panel", "PlateBox", plate())
	t.add_type("CardBox")
	t.set_type_variation("CardBox", "PanelContainer")
	t.set_stylebox("panel", "CardBox", box(INK_2, R_CARD, 12, 10, LINE))

	# tabs: text with a hot underline on the selected one
	var tab_sel := box(Color.TRANSPARENT, 0, 0, 8)
	tab_sel.border_width_bottom = 2
	tab_sel.border_color = HOT
	var tab_idle := box(Color.TRANSPARENT, 0, 0, 8)
	t.set_stylebox("tab_selected", "TabContainer", tab_sel)
	t.set_stylebox("tab_unselected", "TabContainer", tab_idle)
	t.set_stylebox("tab_hovered", "TabContainer", tab_idle)
	t.set_stylebox("panel", "TabContainer", box(Color.TRANSPARENT, 0, 0, 0))
	t.set_color("font_selected_color", "TabContainer", TEXT)
	t.set_color("font_unselected_color", "TabContainer", MUTED)
	t.set_color("font_hovered_color", "TabContainer", TEXT)

	# a tab: flat text; the selected one is bright with a hot underline. The underline is the tab's grammar only (rule 4).
	t.add_type("TabButton")
	t.set_type_variation("TabButton", "Button")
	var tab_flat := box(Color.TRANSPARENT, 0, 6, 7)
	var tab_on := box(Color.TRANSPARENT, 0, 6, 7)
	tab_on.border_width_bottom = 2
	tab_on.border_color = HOT
	for state in ["normal", "disabled"]:
		t.set_stylebox(state, "TabButton", tab_flat)
	for state in ["pressed", "hover_pressed"]:
		t.set_stylebox(state, "TabButton", tab_on)
	t.set_stylebox("hover", "TabButton", tab_flat)
	t.set_stylebox("focus", "TabButton", focus_box()) # a tab you can move to must show it
	t.set_color("font_color", "TabButton", MUTED)
	t.set_color("font_hover_color", "TabButton", TEXT)
	t.set_color("font_pressed_color", "TabButton", TEXT)
	t.set_color("font_hover_pressed_color", "TabButton", TEXT)
	t.set_font("font", "TabButton", font(Face.UI, 500))

	# a segmented choice (docs: .seg): buttons in an ink-2 tray; the chosen one is a lighter fill with bold text
	t.add_type("SegButton")
	t.set_type_variation("SegButton", "Button")
	var seg_flat := box(Color.TRANSPARENT, 4, 10, 7)
	var seg_on := box(INK_4, 4, 10, 7, EDGE_HI) # the chosen one: pressed fill with a visible boundary (the tray is dark, fill alone is not enough)
	for state in ["normal", "disabled"]:
		t.set_stylebox(state, "SegButton", seg_flat)
	t.set_stylebox("hover", "SegButton", box(Color(INK_4, 0.5), 4, 10, 7))
	for state in ["pressed", "hover_pressed"]:
		t.set_stylebox(state, "SegButton", seg_on)
	t.set_stylebox("focus", "SegButton", StyleBoxEmpty.new())
	t.set_color("font_color", "SegButton", MUTED)
	t.set_color("font_hover_color", "SegButton", TEXT)
	t.set_color("font_pressed_color", "SegButton", TEXT)
	t.set_color("font_hover_pressed_color", "SegButton", TEXT)
	t.set_font("font", "SegButton", font(Face.UI, 500))

	# type variations for text
	t.add_type("Heading")
	t.set_type_variation("Heading", "Label")
	t.set_font("font", "Heading", font(Face.UI, 600))
	t.set_font_size("font_size", "Heading", FONT_HEAD)
	t.add_type("Muted")
	t.set_type_variation("Muted", "Label")
	t.set_color("font_color", "Muted", MUTED)
	t.add_type("Mono")
	t.set_type_variation("Mono", "Label")
	t.set_font("font", "Mono", font(Face.MONO, 500))

	# progress bar: a track with a boundary you can see and a hot fill (heights are set per widget, not here)
	var track := box(INK_3, 3, 0, 0, EDGE)
	var fill := box(HOT, 3, 0, 0)
	t.set_stylebox("background", "ProgressBar", track)
	t.set_stylebox("fill", "ProgressBar", fill)
	t.set_constant("outline_size", "ProgressBar", 0)

	# Keep the track quiet and give the thumb a slim, rounded profile.
	var scroll := box(Color.TRANSPARENT, 4, 4, 4)
	for type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, scroll)
		t.set_stylebox("grabber", type, _grabber(SCROLL_THUMB))
		t.set_stylebox("grabber_highlight", type, _grabber(EDGE_HI))
		t.set_stylebox("grabber_pressed", type, _grabber(HOT))

	# Match both slider orientations to the orange progress treatment.
	for type in ["HSlider", "VSlider"]:
		t.set_stylebox("slider", type, box(INK_3, 4, 3, 3))
		t.set_stylebox("grabber_area", type, box(HOT, 4, 3, 3))
		t.set_stylebox("grabber_area_highlight", type, box(HOT_HI, 4, 3, 3))

	var sep := StyleBoxFlat.new()
	sep.bg_color = LINE
	sep.content_margin_top = 1
	sep.content_margin_bottom = 1
	t.set_stylebox("separator", "HSeparator", sep)
	t.set_constant("separation", "HSeparator", GAP)
	return t


# A segmented choice as a control: a tray of toggle buttons, one chosen. on_select is called with the index when the choice changes by a tap.
# Returns the tray; its buttons are its HBox's children, and select(i) changes the choice without calling on_select.
# The big menu button the title screen and the pause menu share: 60 px tall, left-aligned label in a single column,
# a clear focus ring (F26), vivid hot fill with dark ink for the primary one (F2), and a filled dark-red destructive (F4).
static func menu_button(button: Button, variation: String) -> void:
	button.custom_minimum_size = Vector2(0, 60)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT # one alignment per region (rule 6): the column reads left to right
	button.add_theme_font_size_override("font_size", 22 if variation == "PrimaryButton" else 20)
	if variation != "":
		button.theme_type_variation = variation
	if variation == "PrimaryButton":
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(key, HOT_INK) # dark ink on vivid hot: the primary action, 6.2:1 (F2, F9)
		button.add_theme_stylebox_override("normal", _menu_box(HOT, HOT))
		button.add_theme_stylebox_override("hover", _menu_box(HOT_HI, HOT_HI))
		button.add_theme_stylebox_override("pressed", _menu_box(HOT_HI, HOT_INK))
	elif variation == "DangerButton":
		button.add_theme_color_override("font_color", KILL_TEXT)
		button.add_theme_color_override("font_hover_color", FLASH)
		button.add_theme_stylebox_override("normal", _menu_box(DANGER_BG, KILL_LAMP))
		button.add_theme_stylebox_override("hover", _menu_box(DANGER_BG.lightened(0.12), KILL))
		button.add_theme_stylebox_override("pressed", _menu_box(DANGER_BG.lightened(0.12), KILL))
	else:
		button.add_theme_color_override("font_color", TEXT)
		button.add_theme_color_override("font_hover_color", TEXT)
		button.add_theme_stylebox_override("normal", _menu_box(INK_3, EDGE))
		button.add_theme_stylebox_override("hover", _menu_box(INK_4, EDGE_HI))
		button.add_theme_stylebox_override("pressed", _menu_box(INK_4, EDGE_HI))
	button.add_theme_stylebox_override("focus", focus_box())


static func _menu_box(fill: Color, edge: Color, border := 2) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = edge
	b.set_border_width_all(border)
	b.set_corner_radius_all(6)
	b.content_margin_left = 16
	b.content_margin_right = 16
	return b


static func segmented(items: Array, selected: int, on_select: Callable) -> PanelContainer:
	var tray := PanelContainer.new()
	tray.add_theme_stylebox_override("panel", box(INK_2, R_CTL, 2, 2, LINE_HI))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	tray.add_child(row)
	var group := ButtonGroup.new()
	for i in items.size():
		var b := Button.new()
		b.text = str(items[i])
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.theme_type_variation = "SegButton"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.button_pressed = i == selected
		b.pressed.connect(func() -> void: on_select.call(i))
		row.add_child(b)
	return tray


# Chooses one button of a tray from segmented() without calling its callback.
static func segmented_select(tray: Control, index: int) -> void:
	var buttons := tray.get_child(0).get_children()
	if index >= 0 and index < buttons.size():
		(buttons[index] as Button).set_pressed_no_signal(true)


static func _grabber(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(4)
	s.content_margin_left = 4
	s.content_margin_right = 4
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s
