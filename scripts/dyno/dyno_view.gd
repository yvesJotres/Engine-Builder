class_name DynoView
extends CanvasLayer

# The dyno test's screen. It sits in the top right and stops above the dashboard, so the engine and the speed cluster stay visible.
# Stop ends a running test; Close hides the screen once the test is over.

signal stop_requested
signal closed
signal brake_load_changed(fraction: float) # the dyno cell's drum load, 0 to 1

const BRAKE_LOADS := [0.25, 0.5, 0.75, 1.0]

const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")
const DIM := UiTheme.MUTED
const TORQUE_COLOUR := UiTheme.DATA_TORQUE
const POWER_COLOUR := UiTheme.DATA_POWER
const HP_PER_KW := 1.341 # hp per kW: power in hp and kW from the same number
const PANEL_WIDTH := 1100.0 # the chart on the left, the result column (SIDE_WIDTH) on the right
const SIDE_WIDTH := 330.0
const ABOVE_DASH := 266.0 # the dashboard's height plus a gap; main.gd sets the real figure (set_bottom_reserve) when the dash changes size
const GEAR_ROWS := 10
const DYNO_GRAPH_SCRIPT := preload("res://scripts/dyno/dyno_graph.gd")
const ONLINE_DYNO := preload("res://scripts/dyno/online_dyno.gd")
# Inside the app's own data folder. It used to be one developer's Downloads folder, which only exists on that PC:
# on every other machine and on every phone the graph could not be written, and the screen said "Could not save".
const GRAPH_FOLDER := "user://dyno_graphs"

var _root: Control
var _panel: PanelContainer
var _status: Label
var _peaks: Label
var _empty: Label
var _grid: GridContainer
var _rows: Array = []
var _graph
var _button: Button
var _running := false
var _wrote := false
var _reference: Array = []
var _latest_curve: Array = []
var _reference_button: Button
var _save_button: Button
var _save_status: Label
var _legend_row: HBoxContainer
var _reference_status: Label
var reference_path := "user://dyno_reference.json"
var _reference_id := ""
var _online: Dictionary = {}
var _basis: OptionButton
var _online_status: Label
var _last_result: Dictionary = {}
var _display_redline := 10000.0
var _gear_view := 0 # 0 shows the whole run; n shows gear n's own pull
var _gear_tray: Control
var _gear_count := -1
var _gear_holder: VBoxContainer
var _brake_tray: Control


func _ready() -> void:
	layer = 20
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE # clicks outside the panel reach the engine
	_root.visible = false
	add_child(_root)
	# R11: the dyno dialog dims the scene behind it like the pause menu (pause_menu.gd:64) and the render
	# dialog (main.gd:1260) do — same SCRIM token, same full-rect ColorRect grammar. It stays click-through
	# on purpose: this screen is not a modal, the rider can still work behind it.
	var dim := ColorRect.new()
	dim.color = UiTheme.SCRIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	_panel = PanelContainer.new()
	_panel.theme = UiTheme.build()
	_panel.add_theme_stylebox_override("panel", UiTheme.plate(UiTheme.R_PLATE, 14, 14, UiTheme.INK_0)) # opaque: the readouts behind must not show through the chart
	_panel.anchor_left = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_right = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -PANEL_WIDTH
	_panel.custom_minimum_size.x = 0.0
	_panel.offset_top = 16.0
	_panel.offset_right = -16.0
	_panel.offset_bottom = -ABOVE_DASH
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_root.add_child(_panel)

	# the layout of docs/ui_design: a title, then the chart on a plate (left) and the result column (right)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	_panel.add_child(outer)
	var title := Label.new()
	title.text = "Dyno test"
	title.theme_type_variation = "Heading"
	outer.add_child(title)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(body)
	var chart_plate := PanelContainer.new()
	chart_plate.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.INK_1, UiTheme.R_CARD, 14, 14, UiTheme.LINE))
	chart_plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(chart_plate)
	var chart_col := VBoxContainer.new()
	chart_col.add_theme_constant_override("separation", 8)
	chart_plate.add_child(chart_col)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.x = SIDE_WIDTH
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_afford_scroll(scroll, UiTheme.INK_0) # R11: grabber strip + cut-edge fade on the result column
	body.add_child(scroll)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)
	var result_label := Label.new()
	result_label.text = "Result"
	result_label.theme_type_variation = "Muted"
	col.add_child(result_label)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_status)
	var brake_label := Label.new()
	brake_label.text = "Brake load (live dyno cell)"
	brake_label.theme_type_variation = "Muted"
	col.add_child(brake_label)
	_brake_tray = UiTheme.segmented(["25", "50", "75", "100 %"], 1, func(i: int) -> void: brake_load_changed.emit(BRAKE_LOADS[i]))
	col.add_child(_brake_tray)
	var gear_label := Label.new()
	gear_label.text = "Gear shown"
	gear_label.theme_type_variation = "Muted"
	col.add_child(gear_label)
	_gear_holder = VBoxContainer.new()
	col.add_child(_gear_holder)
	# F55: the legend is drawn swatches plus words, not colour-name prose; a dashed sample tells reference from run
	# F56: the reference entry appears only when there is a reference plotted — no phantom grey series
	_legend_row = HBoxContainer.new()
	_legend_row.add_theme_constant_override("separation", UiTheme.SP_1)
	chart_col.add_child(_legend_row)
	_reference_status = Label.new()
	_reference_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reference_status.add_theme_font_size_override("font_size", 13)
	_reference_status.add_theme_color_override("font_color", UiTheme.TEXT) # nit 7: the fine print under the chart lifted a step
	_reference_status.visible = false
	chart_col.add_child(_reference_status)
	_basis = OptionButton.new()
	_basis.add_item("Crankshaft")
	_basis.add_item("Estimated rear wheel · Online dyno comparison")
	_basis.custom_minimum_size.y = 36.0
	_basis.visible = false
	_basis.item_selected.connect(func(_index: int) -> void: _display(_last_result))
	col.add_child(_basis)
	_online_status = Label.new()
	_online_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_online_status.add_theme_font_size_override("font_size", 13)
	_online_status.visible = false
	col.add_child(_online_status)
	_graph = DYNO_GRAPH_SCRIPT.new()
	chart_col.add_child(_graph)
	_peaks = Label.new()
	_peaks.add_theme_font_size_override("font_size", 15)
	_peaks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_head("PEAK RESULTS")) # F63: the result column has a heading per block
	col.add_child(_peaks)
	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 2)
	col.add_child(_head("PER GEAR")) # F63
	col.add_child(_grid)
	# R11: SP_2 under the table so the block keeps a gap from the column's bottom edge; with the strip's
	# cut-edge fade below, a mid-run column that ends at the viewport reads as "continues", not jammed.
	var grid_pad := Control.new()
	grid_pad.custom_minimum_size.y = UiTheme.SP_2
	col.add_child(grid_pad)
	for heading in ["Gear", "N·m", "rpm", "hp", "rpm", "km/h"]:
		var cell := _cell(heading, DIM)
		_grid.add_child(cell)
	for _i in GEAR_ROWS:
		var row: Array = []
		for _c in 6:
			var cell := _cell("", UiTheme.TEXT)
			cell.visible = false
			_grid.add_child(cell)
			row.append(cell)
		_rows.append(row)
	_empty = Label.new()
	_empty.text = "No readings yet."
	_empty.add_theme_color_override("font_color", UiTheme.TEXT) # nit 7: fine print lifted a step (was DIM)
	col.add_child(_empty)
	_reference_button = Button.new()
	_reference_button.text = "Set this run as reference (replaces previous)"
	_reference_button.pressed.connect(_save_reference)
	_style_button(_reference_button)
	col.add_child(_reference_button)
	_save_button = Button.new()
	_save_button.text = "Save dyno graph (PNG)"
	_save_button.pressed.connect(_save_graph)
	_style_button(_save_button)
	_save_button.visible = false
	col.add_child(_save_button)
	# its own label, not rewritten by refresh: first the folder the graph saves to, then the exact file after a save
	_save_status = Label.new()
	_save_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_save_status.add_theme_font_size_override("font_size", 13)
	_save_status.add_theme_color_override("font_color", UiTheme.TEXT) # nit 7: fine print lifted a step (was DIM)
	_save_status.text = "Saves to: %s" % ProjectSettings.globalize_path(GRAPH_FOLDER)
	_save_status.visible = false
	col.add_child(_save_status)
	_reference = _load_reference()
	_button = Button.new()
	_button.custom_minimum_size = Vector2(0, 44)
	_button.focus_mode = Control.FOCUS_NONE
	_style_button(_button)
	_button.pressed.connect(_on_button)
	col.add_child(_button)
	var foot := Control.new() # F61: the column ends above its own bottom: no row is sliced by the panel edge
	foot.custom_minimum_size = Vector2(0, UiTheme.SP_3)
	col.add_child(foot)


# F63: a block heading: small, semibold, muted — one level above body copy without stealing its weight.
func _head(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UiTheme.font(UiTheme.Face.UI, 600))
	label.add_theme_font_size_override("font_size", UiTheme.FONT_SMALL)
	label.add_theme_color_override("font_color", UiTheme.MUTED)
	return label


# F55: rebuild the legend from entries {t: name, c: colour, dashed: bool}. Colour is never the only carrier: the
# words name the series and the sample shows its shape (solid for this run, dashed for a reference).
func _legend(entries: Array) -> void:
	for child in _legend_row.get_children():
		child.queue_free()
	for e in entries:
		var sample := Control.new()
		sample.custom_minimum_size = Vector2(18, 14)
		var c: Color = e["c"]
		var dashed: bool = bool(e.get("dashed", false))
		sample.draw.connect(func() -> void: _legend_sample(sample, c, dashed))
		var word := Label.new()
		word.text = String(e["t"])
		word.add_theme_font_size_override("font_size", 13)
		word.add_theme_color_override("font_color", UiTheme.TEXT)
		_legend_row.add_child(sample)
		_legend_row.add_child(word)
		var gap := Control.new()
		gap.custom_minimum_size.x = UiTheme.SP_2
		_legend_row.add_child(gap)


func _legend_sample(s: Control, c: Color, dashed: bool) -> void:
	var y := s.size.y * 0.5
	if dashed:
		s.draw_line(Vector2(0, y), Vector2(7, y), c, 2.0)
		s.draw_line(Vector2(11, y), Vector2(18, y), c, 2.0)
	else:
		s.draw_line(Vector2(0, y), Vector2(18, y), c, 3.0)


func open() -> void:
	_root.visible = true


func is_open() -> bool:
	return _root.visible


# Shows the test as it stands: its status, the curve and the peaks so far.
func refresh(dyno) -> void:
	if _reference_id != dyno.reference_id:
		_reference_id = dyno.reference_id
		_reference = _load_reference()
		_online = ONLINE_DYNO.for_preset(_reference_id)
		_basis.visible = not _online.is_empty()
		_basis.select(1 if not _online.is_empty() else 0)
		_basis.tooltip_text = str(_online.get("source_url", ""))
	_running = dyno.active()
	_button.text = "Stop test" if _running else "Close"
	var r: Dictionary = dyno.result()
	_latest_curve = r.curve
	_last_result = r
	_save_button.visible = not _running and not r.curve.is_empty()
	_save_status.visible = _save_button.visible
	_status.text = ("IN PROGRESS · " if _running else ("COMPLETE · " if r.ok else "INCOMPLETE · ")) + _group_rpm(dyno.status_text())
	_status.add_theme_color_override("font_color", UiTheme.TEXT if r.ok else UiTheme.KILL_TEXT)
	_display_redline = dyno.redline()
	if _running:
		_wrote = false
	elif not _wrote and not r.curve.is_empty():
		_wrote = true
		DynoTest.write_result(r, "user://dyno_last")
	_display(r)


func _display(r: Dictionary) -> void:
	if r.is_empty():
		return
	var wheel := _basis.selected == 1 and not _online.is_empty()
	_reference_button.disabled = wheel or _running or not r.ok or r.curve.is_empty()
	var normalization := ONLINE_DYNO.comparison_factor(_online)
	var shown: Dictionary = ONLINE_DYNO.wheel_result(r, normalization) if wheel else r
	var gear_factor := normalization * EngineSim.DRIVE_EFFICIENCY if wheel else 1.0
	_sync_gear_tray(shown.gears.size())
	if _gear_view > 0 and _gear_view <= shown.gears.size():
		var pull := []
		for p in shown.gears[_gear_view - 1].get("curve", []):
			pull.append({"rpm": p.rpm, "torque": float(p.torque) * gear_factor, "hp": float(p.hp) * gear_factor})
		_graph.set_curve(pull, _display_redline, [], 1.0)
	else:
		_graph.set_curve(shown.curve, _display_redline, shown.gears, gear_factor)
	_graph.set_reference(ONLINE_DYNO.reference_curve(_online) if wheel else _reference, wheel)
	# F55/F56: swatch legend; the reference entry only exists when a reference is actually plotted
	var legend: Array = [{"t": "Torque", "c": TORQUE_COLOUR}, {"t": "Power", "c": POWER_COLOUR}]
	var grey := Color("d8d8e2")
	if wheel and not ONLINE_DYNO.reference_curve(_online).is_empty():
		legend.append({"t": "Online reference (dashed)", "c": grey, "dashed": true})
	elif not _reference.is_empty():
		legend.append({"t": "Saved reference (dashed)", "c": grey, "dashed": true})
	_legend(legend)
	_online_status.visible = not _online.is_empty()
	if not _online.is_empty():
		_online_status.text = "%s · %.2f wheel hp / %.2f N·m · DIN\nWheel estimate: %.0f%% efficiency × %.4f DIN normalization (model air: 300 K, 101325 Pa). Approximate online curve; fourth-gear roller protocol not reproduced." % [
			_online.title, _online.peak_power_hp, ONLINE_DYNO.reference_peak_torque_nm(_online), EngineSim.DRIVE_EFFICIENCY * 100.0, normalization]
		var comparison: Dictionary = ONLINE_DYNO.compare(ONLINE_DYNO.wheel_estimate(r.curve, normalization), _online)
		if not comparison.is_empty():
			var matched: bool = comparison.power_pass and comparison.torque_pass and comparison.peak_rpm_pass and comparison.curve_pass
			_online_status.text += "\n%s · Peak error: power %+.1f%% · torque %+.1f%%" % ["WITHIN NUMERIC TARGETS" if matched else "NOT MATCHED", comparison.power_error * 100.0, comparison.torque_error * 100.0]
			if comparison.curve_power_rmse_fraction != null:
				_online_status.text += " · Curve RMS %.1f%% of peak" % (comparison.curve_power_rmse_fraction * 100.0)
	_fill(shown, wheel)


# Saves the dyno graph, the part of the screen with the curves, as a PNG under user://dyno_graphs. Shows the saved path.
func _save_graph() -> void:
	var viewport := get_viewport()
	var image := viewport.get_texture().get_image()
	var pixel_scale := Vector2(image.get_width(), image.get_height()) / viewport.get_visible_rect().size
	var rect: Rect2 = _graph.get_global_rect()
	var region := Rect2i(Vector2i((rect.position * pixel_scale).round()), Vector2i((rect.size * pixel_scale).round()))
	var cropped := image.get_region(region)
	DirAccess.make_dir_recursive_absolute(GRAPH_FOLDER)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var file_stem := _reference_id if _reference_id != "" else "dyno"
	var path := "%s/%s_%s.png" % [GRAPH_FOLDER, file_stem, stamp]
	if cropped.save_png(path) == OK:
		_save_status.text = "Saved to: %s" % ProjectSettings.globalize_path(path)
	else:
		_save_status.text = "Could not save the graph to: %s" % ProjectSettings.globalize_path(GRAPH_FOLDER)


func _save_reference() -> void:
	if _reference_button.disabled:
		return
	var file := FileAccess.open(reference_path, FileAccess.WRITE)
	if file == null:
		_reference_status.text = "Could not save the reference run." # F56: an honest empty state, not a phantom series
		_reference_status.visible = true
		return
	file.store_string(JSON.stringify({"curve": _latest_curve, "reference_id": _reference_id}))
	file.close()
	_reference = _latest_curve.duplicate(true)
	_graph.set_reference(_reference)
	# F56: say what happened, once. The legend grows its reference entry by itself on the next display.
	_reference_status.text = "Reference saved."
	_reference_status.visible = true


func _on_button() -> void:
	if _running:
		_running = false # so the next press reads as Close, even before the next refresh
		_button.text = "Close"
		stop_requested.emit()
	else:
		_root.visible = false
		closed.emit()


# The pad's R3 on an open dyno: stop a running pull, or close the finished screen. main.gd routes it here while this
# screen is up, so a controller-only player is not stuck behind a mouse-only Stop/Close button.
func main_action() -> void:
	_on_button()


func _fill(r: Dictionary, wheel := false) -> void:
	var gears: Array = r.gears
	var has_curve: bool = not r.curve.is_empty()
	_peaks.visible = has_curve
	_grid.visible = has_curve
	_empty.visible = not has_curve
	if not has_curve:
		return
	var pt: Dictionary = r.peak_torque
	var ph: Dictionary = r.peak_hp
	var top_gear := 0
	var top_kmh := 0.0
	for g in gears:
		if float(g.kmh) > top_kmh:
			top_kmh = float(g.kmh)
			top_gear = int(g.gear)
	var top_line := ""
	if top_kmh > 0.0:
		var speed_label := "Highest road speed"
		if r.get("speed_kind", "road") == "roller":
			speed_label = "Roller speed"
		elif r.get("speed_end_reason", "") in ["plateau", "limiter"] and top_gear == gears.size():
			speed_label = "Top road speed"
		top_line = "\n%s    %.0f km/h in gear %d" % [speed_label, top_kmh, top_gear]
	var sae_line := ""
	if r.has("sae_factor") and not wheel:
		sae_line = "\nSAE J1349    %.1f hp   torque ±%.2f N·m" % [ph.corrected, pt.stdev]
	_peaks.text = "%s\nPeak torque  %.1f N·m at %s rpm\nPeak power   %.1f hp (%.1f kW) at %s rpm%s%s" % [
		"Estimated rear-wheel results (DIN)" if wheel else "Cycle-averaged crank results", pt.torque, _rpm_text(pt.rpm), ph.hp, ph.hp / HP_PER_KW, _rpm_text(ph.rpm), top_line, sae_line]
	for i in _rows.size():
		var row: Array = _rows[i]
		var shown := i < gears.size()
		for cell in row:
			cell.visible = shown
		if not shown:
			continue
		var g: Dictionary = gears[i]
		row[0].text = str(g.gear)
		if g.samples <= 0.0 or g.torque <= 0.0:
			row[1].text = "—"
			row[2].text = "—"
			row[3].text = "—"
			row[4].text = "—"
			row[5].text = "—"
		else:
			row[1].text = "%.1f" % g.torque
			row[2].text = _rpm_text(g.torque_rpm)
			row[3].text = "%.1f" % g.hp
			row[4].text = _rpm_text(g.hp_rpm)
			row[5].text = "%.0f" % g.kmh
		row[1].add_theme_color_override("font_color", TORQUE_COLOUR)
		row[3].add_theme_color_override("font_color", POWER_COLOUR)


func _load_reference() -> Array:
	if not FileAccess.file_exists(reference_path):
		return []
	var text := FileAccess.get_file_as_string(reference_path)
	var parsed = JSON.parse_string(text)
	if parsed is Array:
		return parsed if _reference_id == "" else []
	if parsed is Dictionary and parsed.has("curve"):
		return parsed.curve if str(parsed.get("reference_id", "")) == _reference_id else []
	return []


func _rpm_text(rpm: float) -> String:
	return UiTheme.thousands(roundi(rpm)) # F62/rule 9: 8 600 on the gauge and 8 600 in the results, one convention


# R8 (rule 9, view side): the live pull status comes from scripts/dyno/dyno_test.gd as "%d rpm" — the view groups
# the number so no data file changes: "IN PROGRESS · 14317 rpm" reads "14 317 rpm" like every other big figure.
func _group_rpm(text: String) -> String:
	var rx := RegEx.create_from_string("\\d{4,}")
	var out := ""
	var last := 0
	var m := rx.search(text, last)
	while m != null:
		var s: int = m.get_start(0)
		var e: int = m.get_end(0)
		out += text.substr(last, s - last) + UiTheme.thousands(int(m.get_string(0)))
		last = e
		m = rx.search(text, last)
	return out + text.substr(last)


func _cell(text: String, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_font_override("font", UiTheme.font(UiTheme.Face.MONO, 400))
	label.add_theme_color_override("font_color", colour)
	label.custom_minimum_size = Vector2(44, 0)
	return label


# The shared theme styles every button; this only says the look it should have.
func _style_button(b: Button) -> void:
	b.theme_type_variation = ""


# The dash under the screen changes height with its style: the screen stops above it.
func set_bottom_reserve(px: float) -> void:
	if _panel != null:
		_panel.offset_bottom = -px


# The gear buttons follow the bike: All, then one per gear it has (rebuilt only when the count changes).
func _sync_gear_tray(count: int) -> void:
	if count == _gear_count:
		return
	_gear_count = count
	if _gear_tray != null:
		_gear_tray.queue_free()
	var items := ["All"]
	for g in count:
		items.append(str(g + 1))
	_gear_view = mini(_gear_view, count)
	_gear_tray = UiTheme.segmented(items, _gear_view, func(i: int) -> void:
		_gear_view = i
		_display(_last_result))
	_gear_holder.add_child(_gear_tray)


# Keeps the brake buttons in step with the drum load set elsewhere (the dyno cell's slider): the nearest of the four.
func set_brake_load(fraction: float) -> void:
	var best := 0
	for i in BRAKE_LOADS.size():
		if absf(BRAKE_LOADS[i] - fraction) < absf(BRAKE_LOADS[best] - fraction):
			best = i
	UiTheme.segmented_select(_brake_tray, best)


# R11 (scroll affordance), the same local treatment as the panel and the stats card: a fresh Theme derives
# the VScrollBar width from the minimum size of the "scroll" track stylebox, and the theme's transparent
# track has none, so the result column cut rows at its edge with no grabber in sight. The strip gets its
# 12 px from the track margins, the pill a 44 px minimum length from the grabber margins, in the theme's
# EDGE roles; the built-in scroll hints fade the cut edge. Token colours unchanged, no theme token edits.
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
