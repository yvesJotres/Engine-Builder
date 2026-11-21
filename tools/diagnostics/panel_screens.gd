extends SceneTree

# Screenshots of the real game window with the control panel at a desktop size and at the two landscape phone sizes, plus the
# panel on a second tab, to check the adaptive layout (left column on a wide screen, bottom sheet on a narrow window).
# Needs a window. Run: godot --path . -s res://tools/diagnostics/panel_screens.gd
# Writes tools/diagnostics/out/panel_<name>.png

const SIZES := [["desktop", Vector2i(1920, 1080)], ["phone_landscape", Vector2i(960, 540)], ["phone_sheet", Vector2i(720, 400)]]
const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")
var _main: Node


func _frames(n: int) -> void:
	for i in n:
		await process_frame


# R11: scroll geometry dump — the sheets must show whether each scroll viewport actually overflows and
# whether its vertical scrollbar (the EDGE grabber affordance) is visible inside the panel's own bounds.
func _scroll_dump(hostc: Control, scroll: Control, host_name: String) -> void:
	if scroll == null:
		print("  %s: no scroll" % host_name)
		return
	var content := scroll.get_child(0) as Control
	var cmin := content.get_combined_minimum_size().y if content != null else 0.0
	var sc := scroll as ScrollContainer
	var bar := sc.get_v_scroll_bar()
	var brect := bar.get_global_rect()
	print("  %s scroll: box %.0f content %.0f overflow=%s vbar visible=%s value %.0f bar %s host_rect %s" % [
		host_name, scroll.size.y, cmin, str(cmin > scroll.size.y), str(bar.visible), bar.value,
		str(brect), str(hostc.get_global_rect()) if hostc != null else "n/a"])


# R11 items 1/2: edge clipping and reachability, measured on the live layout instead of inferred from a sheet.
# At rest no row control may stick out past the viewport's left or right edge (the sliced input box, the cut
# chevron). And a row below the fold must be bringable wholly into view: the probe scrolls the Compression row
# to the top of the viewport and requires all of it inside, then puts the scroll back at rest for the next dump.
func _reach_dump(panel: ControlPanel, tag: String) -> void:
	var sc: ScrollContainer = panel._scroll
	var view := sc.get_global_rect()
	var offenders: Array[String] = []
	for c in sc.find_children("*", "Control", true, false):
		if not (c is LineEdit or c is SpinBox or c is OptionButton or c is HSlider):
			continue
		var ctl := c as Control
		# Control.visible is the node's OWN flag: rows on a hidden page still report true. The effective
		# visibility is what the sheet can actually show, so the probe must use the tree state.
		if not ctl.is_visible_in_tree() or ctl.get_global_rect().size.x <= 0.0:
			continue
		var r := ctl.get_global_rect()
		if r.end.x > view.end.x + 0.5 or r.position.x < view.position.x - 0.5:
			offenders.append("%s %s" % [ctl.get_class(), str(r)])
	print("  %s at-rest clip: viewport %s header_in_scroll=%s sliced=%s %s" % [
		tag, str(view), str(panel._header_in_scroll), str(offenders.size()), "; ".join(offenders)])
	var cr: Control = panel._controls.get("cr")
	if cr == null or not cr.visible:
		print("  %s reach: no Compression row on this page" % tag)
		return
	var before := cr.get_global_rect()
	sc.scroll_vertical = int(sc.scroll_vertical + before.position.y - view.position.y)
	await _frames(3)
	var v2 := sc.get_global_rect()
	var got := cr.get_global_rect()
	print("  %s reach: Compression %s -> %s fully_in_view=%s" % [
		tag, str(before), str(got), str(got.position.y >= v2.position.y - 0.5 and got.end.y <= v2.end.y + 0.5)])
	sc.scroll_vertical = 0
	await _frames(2)


func _shot(name: String) -> void:
	await _frames(6)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/diagnostics/out"))
	var img := root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://tools/diagnostics/out/panel_%s.png" % name))
	_scroll_dump(_main._panel._frame, _main._panel._scroll, "panel")
	_scroll_dump(_main._stats._panel, _main._stats._scroll, "stats")
	var panel: ControlPanel = _main._panel
	await _reach_dump(panel, name)
	print("shot %s: viewport %s, compact %s, panel rect %s" % [name, str(root.get_visible_rect().size), str(panel.compact), str(panel._frame.get_global_rect())])
	# R1 geometry gate: the perf strip must not intersect the stats card, and the card starts below the band.
	var f: CanvasLayer = _main._fps
	if f != null and f.shown:
		var fr: Rect2 = f.label.get_global_rect()
		var sr: Rect2 = _main._stats._panel.get_global_rect()
		var pr: Rect2 = panel._frame.get_global_rect()
		print("  strip %s stats %s panel %s | strip-stats=%s strip-panel=%s | strip bottom %.0f in band(%.0f)=%s" % [
			str(fr), str(sr), str(pr), str(fr.intersects(sr)), str(fr.intersects(pr)), fr.end.y, UiTheme.TOP_BAND, str(fr.end.y <= UiTheme.TOP_BAND + 2.0)])
		print("  strip text: %s" % f.label.text) # item 2: proves the readout is real, not a stranded n/a
		# R1 occlusion class: the guidance toast must start below the band and clear the strip's laid-out rect.
		var hud: Hud = _main._hud
		if hud._toast.visible:
			var tr: Rect2 = hud._toast.get_global_rect()
			print("  toast %s strip-toast=%s below-band=%s text=\"%s\"" % [
				str(tr), str(fr.intersects(tr)), str(tr.position.y >= float(UiTheme.TOP_BAND) - 2.0), hud._toast_label.text])
	# item 3 (R1): which copy branch the sheet is in, and why. The phone sheets are shot by a DESKTOP build at phone
	# resolution, so OS.has_feature("mobile") is false there and the keyboard copy is the correct one — a resolution-only
	# rig cannot exercise the touch branch, only an Android build can. This line makes that auditable.
	print("  copy: mobile_feature=%s touchscreen=%s hint=\"%s\" button=\"%s\"" % [
		str(OS.has_feature("mobile")), str(DisplayServer.is_touchscreen_available()),
		panel._ignition_hint.text, panel._kill_button.text])
	# R2/R3 affordance: does the stats/panel content overflow its scroll box (then it must be scrollable, visible).
	var sc: Control = _main._stats._scroll
	if sc.visible:
		var need: float = _main._stats._content.get_combined_minimum_size().y
		print("  stats scroll: content %.0f vs box %.0f overflow=%s" % [need, sc.size.y, str(need > sc.size.y)])


func _init() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await _frames(10)
	var saved_engine := PanelPresets.last_engine()
	for entry in SIZES:
		root.size = entry[1]
		await _frames(10)
		await _shot(entry[0])
	root.size = SIZES[0][1]
	await _frames(10)
	_main._panel._select_category(3)
	await _shot("desktop_tab_valvetrain")
	root.size = SIZES[2][1]
	await _frames(10)
	_main._panel._select_category(7)
	await _shot("phone_sheet_tab_vehicle")
	# --- t_fe5e25f3 state guidance: the two dead-start states, as a player reaches them ---
	# The perf strip is forced on for these sheets: it is what clipped the toast's tail (R1), it draws on CanvasLayer 3
	# over the HUD, and whether it is live in play comes from user://settings.cfg — not something a sheet should depend on.
	_main._fps.shown = true
	# (a) ignition OFF: the persistent hint under the rider row, at a desktop and a phone-sheet size
	root.size = SIZES[0][1]
	await _frames(10)
	_main._panel.toggle_kill()
	await _frames(6)
	await _shot("ignition_off_hint")
	root.size = SIZES[2][1]
	await _frames(10)
	await _shot("phone_sheet_ignition_off_hint")
	_main._panel.toggle_kill() # back to RUN: the drive needs a live ignition
	# (b) the stall toast, off a real stall: start in neutral, engage first against the braked, stopped wheel
	for entry in SIZES:
		root.size = entry[1]
		await _frames(10)
		await _stall_and_shot(str(entry[0]))
		_main._reset_bike() # gear 0, stopped: ready to crank again for the next size
		_main._touch_brake = false
		await _frames(6)
	if saved_engine.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PanelPresets.LAST_ENGINE_FILE))
	else:
		PanelPresets.remember_engine(saved_engine)
	quit(0)


# Drives the live game to a real stall using only the player's own input states: crank in neutral until the engine
# sustains itself (what arms the stall), let go, select first with the clutch pulled, ride the clutch out against a
# braked stopped wheel. Prints every edge event so the log proves one toast per stall, then shoots the toast.
func _stall_and_shot(tag: String) -> void:
	var m = _main
	var sim = m._sim
	# Determinism (R1): the sheet must show the stall an unaided rider gets. A tutorial left running by whatever the
	# last boot did drives a throttle floor (main.launch_assist, main.gd:616) that exists precisely to prevent this
	# stall, and it owns the camera and the panel pages besides. Close it and clear the assist before loading the
	# engine down, and print both so the sheet says what state it was shot in.
	var tutorial_up: bool = m._tutorial != null and is_instance_valid(m._tutorial)
	if tutorial_up:
		m._tutorial.queue_free()
		m._tutorial = null
	m.launch_assist = false
	print("rig %s: start clean: tutorial_was_up=%s launch_assist=%s preset=%s pads=%s pad_throttle=%.2f" % [
		tag, str(tutorial_up), str(m.launch_assist), PanelPresets.last_engine(),
		str(Input.get_connected_joypads()), Gamepad.throttle(Gamepad.device())])
	print("rig %s: idle target %.0f, arming reference %.0f (idle x 0.8)" % [tag, m.spec.idle_target_rpm, m.spec.idle_target_rpm * 0.8])
	m._panel_starter = true
	var guard := 0
	while guard < 900 and not (sim.running and sim.rpm >= m.spec.idle_target_rpm * 0.8):
		await process_frame
		guard += 1
	print("rig %s: caught after %d frames, rpm %.0f, armed=%s" % [tag, guard, sim.rpm, str(m._stall_armed)])
	m._panel_starter = false
	# _digital_clutch/_brake_held are recomputed from the input sources every frame; the touch states are set only by
	# signals, so driving the lever and the brake there is what survives into the sim step.
	m._touch_clutch = 1.0
	await _frames(45)
	m._shift(false) # the drum: from neutral, first sits below
	guard = 0
	while guard < 150 and sim.gear.gear == 0:
		await process_frame # the preload timer wants 0.8 s with the clutch open
		guard += 1
	print("rig %s: gear %d after %d frames, clutch engage %.2f, riding it out against the brake" % [tag, sim.gear.gear, guard, sim.clutch_engage])
	m._touch_clutch = 0.0
	m._touch_brake = true
	var was_running: bool = sim.running
	var flashes := 0
	var last_toast := String(m._hud._toast_label.text)
	guard = 0
	while guard < 1200:
		await process_frame
		guard += 1
		# what is actually holding the revs up (or pulling them down) belongs in the log: the drive only stalls if the
		# wheel is braked, the clutch is coming out and the throttle is shut, and every one of those has another owner.
		if guard % 120 == 0:
			print("  drive %s f%d: throttle %.2f brake=%s clutch_pull %.2f engage %.2f gear %d rpm %.0f speed %.1f assist=%s" % [
				tag, guard, m._throttle, str(m._brake_held), sim.clutch_pull, sim.clutch_engage,
				sim.gear.gear, sim.rpm, sim.speed, str(m.launch_assist)])
		var toast := String(m._hud._toast_label.text)
		if toast != last_toast:
			last_toast = toast
			if toast.contains("STALLED"):
				flashes += 1
				print("edge %s t=%.2fs: flash \"%s\" (armed=%s running=%s rpm %.0f)" % [tag, guard / 60.0, toast, str(m._stall_armed), str(sim.running), sim.rpm])
		if sim.running != was_running:
			print("edge %s t=%.2fs: running %s -> %s, rpm %.0f, armed=%s" % [tag, guard / 60.0, str(was_running), str(sim.running), sim.rpm, str(m._stall_armed)])
			was_running = sim.running
		if not sim.running and not m._stall_armed:
			break
	print("rig %s: stopped=%s after %d frames, stall toasts %d" % [tag, str(not sim.running), guard, flashes])
	await _shot("%s_stall_toast" % tag)
