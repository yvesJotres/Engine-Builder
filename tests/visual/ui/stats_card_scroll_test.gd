extends SceneTree

# t_4d731989 guard: the ENGINE STATS card may not collapse its scroll viewport to 0 px on a short window.
# The 720x400 sheet rig measured `stats scroll: box 0 content 672` — the fixed toggle row (plate padding 28
# + toggle 44 + separation 8 = 80 px) exactly filled the card's anchor rect and the readout was unreachable.
# engine_stats.gd now folds the toggle into the scroll when the unfolded viewport drops under FOLD_BELOW,
# and the viewport carries a MIN_VIEWPORT floor, so this file asserts: box > 0 at every shape the panel
# sheet rig shoots (desktop, phone landscape, phone sheet) plus one short desktop window; the fold lands
# exactly where the old layout produced 0 and nowhere else (the 960x540 sheet must keep its fixed header);
# and a collapse/expand round trip at the folded shape still returns a live viewport.
# Run: godot --headless --path . -s res://tests/visual/ui/stats_card_scroll_test.gd

const PanelTheme := preload("res://scripts/ui/panel/panel_theme.gd")
const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")
var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _init() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(10)
	var saved_engine: String = PanelPresets.last_engine()
	var stats = main._stats
	# the three shapes panel_screens.gd shoots, plus one shorter stress shape (still the sheet width) where
	# band + dash + folded card no longer fit and the MIN_VIEWPORT floor is what keeps the readout alive.
	# [size, must_fold]: fold is owed exactly to the shapes the fixed header crushed.
	for shape in [[Vector2i(1920, 1080), false], [Vector2i(960, 540), false], [Vector2i(720, 400), true], [Vector2i(720, 370), true]]:
		var size: Vector2i = shape[0]
		var must_fold: bool = shape[1]
		root.size = size
		await _frames(10)
		if not stats._scroll.visible:
			stats._toggle_stats()
			await _frames(4)
		var box: float = stats._scroll.size.y
		var folded: bool = stats._toggle.get_parent() == stats._content
		check(box > 0.0, "stats scroll box is live at %s: %.0f px" % [str(size), box])
		check(box >= stats.MIN_VIEWPORT - 0.01, "stats scroll box keeps the touch-row floor at %s: %.0f < %.0f" % [str(size), box, stats.MIN_VIEWPORT])
		check(folded == must_fold, "the toggle is %s at %s: %s" % ["folded into the scroll" if must_fold else "the fixed header", str(size), str(folded)])
		check(stats._toggle.visible and stats._toggle.size.y >= UiTheme.TOUCH_MIN - 0.01,
			"the toggle stays a full touch row at %s: %.0f px" % [str(size), stats._toggle.size.y])
		check(not stats._toggle.get_global_rect().position.is_equal_approx(Vector2.ZERO),
			"the toggle is laid out inside the card at %s: %s" % [str(size), str(stats._toggle.get_global_rect())])
		# While the window still fits band + dash + the smallest legal card, the card must not eat the
		# dash reserve: the fold alone (no overflow) is what fixes the 720x400 sheet. Below that the
		# floor may extend the card over the reserve — that shape has no unreserved height to give.
		var limit: float = float(size.y) - stats.bottom_reserve + 1.0
		var fits_min_card: bool = float(size.y) >= float(UiTheme.TOP_BAND) + stats.bottom_reserve + 2.0 * UiTheme.PAD + stats.MIN_VIEWPORT - 0.5
		if fits_min_card:
			check(stats._panel.get_global_rect().end.y <= limit,
				"the card stops above the dash reserve at %s: bottom %.0f limit %.0f" % [str(size), stats._panel.get_global_rect().end.y, limit])
		# collapse/expand round trip: the header plate owns the toggle while collapsed, the fold is back after.
		stats._toggle_stats()
		await _frames(4)
		check(not stats._scroll.visible and stats._toggle.get_parent() != stats._content,
			"collapse returns the toggle to the header plate at %s" % str(size))
		stats._toggle_stats()
		await _frames(4)
		check(stats._scroll.visible and stats._scroll.size.y > 0.0,
			"re-expanding restores a live scroll box at %s: %.0f px" % [str(size), stats._scroll.size.y])
		check((stats._toggle.get_parent() == stats._content) == must_fold,
			"re-expanding restores the fold state at %s" % str(size))
		print("  stats@%s box %.0f folded=%s panel %s reserve %.0f" % [str(size), stats._scroll.size.y, str(folded), str(stats._panel.get_global_rect()), stats.bottom_reserve])
	if saved_engine.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PanelPresets.LAST_ENGINE_FILE))
	else:
		PanelPresets.remember_engine(saved_engine)
	print("PASS stats_card_scroll_test" if _fails == 0 else "FAIL stats_card_scroll_test %d" % _fails)
	quit(1 if _fails > 0 else 0)
