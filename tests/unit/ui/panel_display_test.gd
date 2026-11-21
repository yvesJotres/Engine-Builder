extends SceneTree

# F33 guard: the setup panel is allowed to show player words ("Four-stroke") while the build keeps storing the enum
# ("four_stroke"). That only holds if the display mapping round-trips exactly and leaves anything unmapped alone,
# because panel_spec.gd reads a control back through PanelSchema.raw(item_text). If this test fails, a label change
# on screen has started to change the stored value — the one thing a rename must never do.
#   godot --headless --path . -s res://tests/unit/ui/panel_display_test.gd

const PanelSchema := preload("res://scripts/ui/panel/panel_schema.gd")
var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	var maps: Dictionary = PanelSchema.DISPLAY_ITEMS
	check(maps.size() > 0, "DISPLAY_ITEMS has at least one mapped key")
	var pairs := 0
	for key in maps:
		var map: Dictionary = maps[key]
		for raw_value in map:
			pairs += 1
			var shown: String = PanelSchema.display(key, raw_value)
			check(shown != raw_value, "%s: %s should read as a word, not the enum" % [key, raw_value])
			check(PanelSchema.raw(key, shown) == raw_value, "%s: %s round-trips back to %s (got %s)" % [key, shown, raw_value, PanelSchema.raw(key, shown)])
			check(PanelSchema.display_of_raw(raw_value) == shown, "%s: display_of_raw(%s) == %s" % [key, raw_value, shown])
			check(PanelSchema.raw_of_display(shown) == raw_value, "%s: raw_of_display(%s) == %s" % [key, shown, raw_value])
		# a value the design has no word for must survive unchanged, in both directions
		check(PanelSchema.display(key, "future_value") == "future_value", "%s: unmapped value passes through" % key)
		check(PanelSchema.raw(key, "future_value") == "future_value", "%s: unmapped word is not swallowed" % key)
		check(PanelSchema.raw_of_display("future_value") == "future_value", "%s: unmapped word survives the keyless matcher" % key)
		# and never resolves to a different real enum member
		for raw_value in map:
			check(PanelSchema.raw(key, str(raw_value)) == raw_value, "%s: the stored value itself still reads as itself" % key)
	print("checked %d mapped value(s)" % pairs)
	print("PASS panel_display_test" if _fails == 0 else "FAIL panel_display_test %d" % _fails)
	quit(1 if _fails > 0 else 0)
