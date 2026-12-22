extends SceneTree

# t_fe5e25f3 detector: the dead-start guidance must fit the screen it is on, at every shape the game ships
# with. t_bd20d7e2 made the phone landscape-only, so those shapes are a wide window (the left column) and
# the narrow window (the bottom sheet) — a hint clipped off a narrow sheet is the failure this guards.
# pixels come from tools/diagnostics/panel_screens.gd (ignition_off_hint / stall_toast shots).
# R1: it also guards OCCLUSION, not just bounds. The perf strip is an opaque plate on CanvasLayer 3, above the HUD,
# and clipped the tail off the stall toast on both sheets while this file only checked viewport bounds — a green
# test over clipped pixels. The toast must start below the reserved top band and miss the strip's laid-out rect.
# Run: godot --headless --path . -s res://tests/visual/ui/state_guidance_layout_test.gd

const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")
const PanelTheme := preload("res://scripts/ui/panel/panel_theme.gd")
var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(name: String, r: Rect2, vp: Vector2, frame: Rect2, expect_visible: bool) -> void:
	check(r.size.x > 0.0 and r.size.y > 0.0, "%s has a box (%s)" % [name, str(r.size)])
	check(r.end.x <= vp.x + 2.0 and r.end.y <= vp.y + 2.0 and r.position.x >= -2.0,
		"%s fits the %s viewport: rect %s" % [name, str(vp), str(r)])
	if frame.size.x > 0.0:
		check(frame.encloses(r.grow(2.0)), "%s stays inside its panel frame: rect %s in %s" % [name, str(r), str(frame)])
	if expect_visible:
		check(r.size.y > 12.0, "%s is tall enough to read: %.1f px" % [name, r.size.y])


# One flashed string, measured with the perf strip live. The strip is forced on because it is the occluder
# (user://settings.cfg decides whether it is up at boot, so the machine's saved "Show FPS" is not a test input),
# and a hidden or placeholder strip would make the intersection check vacuous — which is exactly how the previous
# version of this file stayed green over clipped pixels.
func _toast_clears(main: Node, text: String, size: Vector2i) -> void:
	main._fps.shown = true
	main._hud.flash(text)
	await _frames(6)
	var toast: Label = main._hud._toast_label
	var plate: Rect2 = main._hud._toast.get_global_rect()
	var strip: Rect2 = main._fps.label.get_global_rect()
	check(toast.visible, "the toast shows at %s: \"%s\"" % [str(size), text])
	_check("toast@%s" % str(size), toast.get_global_rect(), Vector2(size), Rect2(), false)
	check(main._fps.label.visible and strip.size.x > 0.0 and strip.size.y > 0.0,
		"the perf strip is live and laid out at %s: visible=%s rect %s" % [str(size), str(main._fps.label.visible), str(strip.size)])
	check(not main._fps.label.text.contains("n/a"), "the strip carries real numbers at %s: %s" % [str(size), main._fps.label.text])
	check(plate.position.y >= float(UiTheme.TOP_BAND) - 2.0,
		"the toast starts below the perf band at %s: top %.0f, band %d (hud.gd must not share it)" % [str(size), plate.position.y, UiTheme.TOP_BAND])
	check(not strip.intersects(plate), "the toast plate clears the perf strip at %s: strip %s plate %s" % [str(size), str(strip), str(plate)])
	check(not strip.intersects(toast.get_global_rect()), "the toast text clears the perf strip at %s: strip %s text %s" % [str(size), str(strip), str(toast.get_global_rect())])
	print("  toast@%s plate %s strip %s text %s" % [str(size), str(plate), str(strip), str(toast.get_global_rect())])


func _init() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(10)
	var saved_engine: String = PanelPresets.last_engine()
	# t_bd20d7e2: the sheet is a WIDTH rule. A tall window must not ask for it any more — that half of
	# the old is_compact() test was the upright presentation, and the phone has no portrait mode.
	check(not PanelTheme.is_compact(Vector2(1080, 1920)), "a tall window is not the bottom sheet")
	check(not PanelTheme.is_compact(Vector2(960, 540)), "a landscape phone keeps the left column")
	check(PanelTheme.is_compact(Vector2(720, 400)), "a narrow landscape window gets the bottom sheet")
	for size in [Vector2i(1920, 1080), Vector2i(960, 540), Vector2i(720, 400)]:
		root.size = size
		await _frames(10)
		var panel = main._panel
		var sheet: bool = size.x < PanelTheme.COMPACT_WIDTH
		check(bool(panel.compact) == sheet, "the panel is %s at %s" % ["the bottom sheet" if sheet else "the left column", str(size)])
		panel.toggle_kill() # ignition OFF: the persistent hint must appear
		await _frames(6)
		var hint: Label = panel._ignition_hint
		check(hint.visible, "the hint shows at %s" % str(size))
		_check("hint@%s" % str(size), hint.get_global_rect(), Vector2(size), panel._frame.get_global_rect(), true)
		panel.toggle_kill()
		await _frames(4)
		check(not hint.visible, "the hint clears at %s" % str(size))
		# the stall toast: the longest of the new copy, flashed directly (the drive lives in the rig), plus the
		# widest flash the game ships — one plate, one rule.
		await _toast_clears(main, "ENGINE STALLED: HOLD START TO RESTART", size)
		await _toast_clears(main, "IGNITION IS OFF: SET IT TO RUN FOR THE DYNO TEST", size)
	# t_80a0f8c9: the real A56 canvas. The handset screen is 2340x1080 physical, window/stretch/scale.mobile=1.4
	# (project.godot b5f50a7) -> the game lays out on 1671x771 logical. On a phone an interlock refusal is the ONLY
	# answer a STARTER pad press ever gets (main.gd:729-732), and the desktop 16 px toast measured ~1.5 mm of glyph
	# there — a refused start looked like a dead button. A refusal on the phone must be legible: bigger copy, a
	# taller plate, a longer hold, and it must still keep the R1 clearance and fit the canvas.
	root.size = Vector2i(1671, 771)
	await _frames(10)
	main._hud._compact = true # the mobile HUD branch (OS.has_feature("mobile") on the handset)
	main._hud.set_style(main._hud.style)
	await _frames(6)
	for text in ["PULL CLUTCH OR SHIFT TO NEUTRAL TO START", "IGNITION IS OFF: SET IT TO RUN TO START"]:
		main._fps.shown = true
		main._hud.flash(text)
		await _frames(4)
		var lbl: Label = main._hud._toast_label
		var fs: int = lbl.get_theme_font_size("font_size")
		var plate: Rect2 = main._hud._toast.get_global_rect()
		check(fs >= 20, "the phone refusal toast is legible: %d px (16 px is ~1.5 mm on the A56)" % fs)
		check(plate.size.y >= 44.0, "the phone refusal plate is tall enough to notice: %.0f px" % plate.size.y)
		check(plate.position.x >= 0.0 and plate.end.x <= 1671.0 and plate.end.y <= 771.0,
			"the phone refusal toast fits the A56 canvas: %s" % str(plate))
		check(plate.position.y >= float(UiTheme.TOP_BAND) - 2.0,
			"the phone refusal toast stays below the perf band: %s" % str(plate))
		check(not main._fps.label.get_global_rect().intersects(plate),
			"the phone refusal toast clears the perf strip: strip %s plate %s" % [str(main._fps.label.get_global_rect()), str(plate)])
		# the hold: the pad press re-flashes every frame while held; after the finger lifts the refusal must
		# stay up long enough to be read (a 2.0 s tail while the eye is still on the pad was missed)
		check(main._hud._toast_time >= 2.8, "the phone refusal holds after release: %.1f s" % main._hud._toast_time)
	# the desktop copy stays byte-identical (the look gate): the same flash off the phone branch keeps 16 px and 2 s
	main._hud._compact = false
	main._hud.set_style(main._hud.style)
	main._hud.flash("PULL CLUTCH OR SHIFT TO NEUTRAL TO START")
	await _frames(2)
	check(main._hud._toast_label.get_theme_font_size("font_size") == 16, "the desktop toast keeps its 16 px")
	check(main._hud._toast_time >= 1.9, "the desktop toast keeps its 2.0 s hold: %.1f" % main._hud._toast_time)
	if saved_engine.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PanelPresets.LAST_ENGINE_FILE))
	else:
		PanelPresets.remember_engine(saved_engine)
	print("PASS state_guidance_layout_test" if _fails == 0 else "FAIL state_guidance_layout_test %d" % _fails)
	quit(1 if _fails > 0 else 0)
