extends RefCounted

# The control panel's placement (a left column on a wide screen, a bottom sheet on a narrow window) and the thin hooks the
# panel uses to apply the game's look. The look itself (colours, radii, fonts, the Theme) lives in ui_theme.gd, the one place it is defined.
# Loaded by preload, not a class_name: a patch cannot add a global class to an installed app.

const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")
const HEADING := UiTheme.TEXT # blue is torque data only (rule 4); section headings are plain ink

const COMPACT_WIDTH := 760.0 # a viewport narrower than this gets the bottom sheet
const SHEET_HEIGHT_SHARE := 0.74 # the bottom sheet's share of the screen height: the fixed controls take about 340 px, the rest scrolls
const WIDE_SCREEN := 1280.0 # from this width the HUD and the column no longer overlap
const COLUMN_SHARE := 0.30 # the left column's share of a wide screen
const COLUMN_MIN := 420.0 # the widest any page asks for (ControlPanel.PANEL_WIDTH), so the column is never narrower than its content
const COLUMN_MAX := 460.0


# The panel plate: ink with a hairline edge, no shadow.
static func panel_box() -> StyleBoxFlat:
	return UiTheme.plate(UiTheme.R_PLATE, 14, 12)


static func build(font_size: int) -> Theme:
	return UiTheme.build(font_size)


# Sets the button states on one button as overrides (a tab, the kill switch and the starter each want their own fill). A fill that
# differs from the neutral button is a state colour (the kill switch's green or red); the pressed look stays the shared selected box.
static func style_button(b: Button, fill := UiTheme.INK_3, lit := UiTheme.INK_4) -> void:
	var states := UiTheme.button_states(fill, fill.lightened(0.12))
	if lit != UiTheme.INK_4:
		states["pressed"] = UiTheme.box(lit)
		states["hover_pressed"] = UiTheme.box(lit.lightened(0.1))
	for state in states:
		b.add_theme_stylebox_override(state, states[state])


# True when the screen wants the bottom sheet: a window narrower than COMPACT_WIDTH. The phone is
# landscape-only (display/window/handheld/orientation), so there is no upright shape to detect here
# and no aspect test in this rule: a tall window is a tall window.
static func is_compact(viewport: Vector2) -> bool:
	return viewport.x < COMPACT_WIDTH


# The panel's rectangle in the viewport as {left, top, right, bottom} anchor offsets (preset LEFT_WIDE for the column, BOTTOM_WIDE for the sheet).
static func geometry(viewport: Vector2, margin: float) -> Dictionary:
	if is_compact(viewport):
		var top := -maxf(viewport.y * SHEET_HEIGHT_SHARE, 280.0)
		return {"compact": true, "left": margin * 0.5, "right": -margin * 0.5, "top": top, "bottom": -margin * 0.5}
	var width := clampf(viewport.x * COLUMN_SHARE, COLUMN_MIN, COLUMN_MAX)
	return {"compact": false, "left": margin, "right": margin + width, "top": margin, "bottom": -margin}
