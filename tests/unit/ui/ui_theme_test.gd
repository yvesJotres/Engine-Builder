extends SceneTree

# The game's look is defined once, in scripts/ui/theme/ui_theme.gd, and mirrors the :root tokens of docs/ui_design/engine_builder_ui.html.
#  1. Every colour token in the design file equals the matching UiTheme constant (so the two cannot drift apart).
#  2. build() makes a Theme with the button variations and a font for every face and weight.
# Run: godot --headless --path . -s res://tests/unit/ui/ui_theme_test.gd

const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")
var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	var html := FileAccess.get_file_as_string("res://docs/ui_design/engine_builder_ui.html")
	var re := RegEx.create_from_string("--([a-z0-9-]+): *(#[0-9a-fA-F]{6})")
	var seen := 0
	for m in re.search_all(html.substr(0, html.find("* { box-sizing"))):
		var name: String = m.get_string(1).replace("-", "_").to_upper()
		if name == "TEXT_COLOUR":
			continue
		var constants: Dictionary = (UiTheme as Script).get_script_constant_map()
		if constants.has(name):
			seen += 1
			check(constants[name].is_equal_approx(Color(m.get_string(2))), "token %s: %s vs %s" % [name, constants[name].to_html(false), m.get_string(2)])
	check(seen >= 24, "compared %d tokens" % seen)
	for face in [UiTheme.Face.UI, UiTheme.Face.NUM, UiTheme.Face.MONO]:
		for weight in [400, 500, 600, 700]:
			check(UiTheme.font(face, weight) != ThemeDB.fallback_font, "font file for face %d weight %d" % [face, weight])
	var t := UiTheme.build()
	for variation in ["PrimaryButton", "DangerButton", "RunButton", "KilledButton", "PlateBox", "TagBox", "Heading", "Muted", "Mono"]:
		check(t.get_type_variation_base(variation) != &"", "variation " + variation)
	check(t.has_stylebox("normal", "PrimaryButton"), "primary button style")
	print("PASS ui_theme_test" if _fails == 0 else "FAIL ui_theme_test %d" % _fails)
	quit(1 if _fails > 0 else 0)
