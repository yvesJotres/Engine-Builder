extends SceneTree

# The Exhaust page: the pipe size box is what the engine uses, a muffler type brings its own size, and rows that change nothing are hidden.
# Run: godot --headless --path . -s res://tests/unit/controls/exhaust_panel_test.gd

var _fails := 0
var _main


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _load(id: String) -> ControlPanel:
	var panel: ControlPanel = _main._panel
	PanelPresets.select_preset(panel, panel._preset_ids.find(id), false)
	await _frames(8)
	_main.flush_rebuild()
	return panel


func _pick(panel: ControlPanel, key: String, index: int) -> void:
	panel._controls[key].select(index)
	panel._controls[key].item_selected.emit(index)
	await _frames(6)


func _shown(panel: ControlPanel, key: String) -> bool:
	return panel._controls[key].visible


func _init() -> void:
	await process_frame
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await _frames(8)
	var panel := await _load("honda_cbr1000rrr_sp")
	var pipe: SpinBox = panel._controls["header_primary_mm"]
	check(pipe.value == 39.0 and _main.spec.header_primary_mm == 39.0, "the box shows the bike's 39 mm, got %s" % pipe.value)
	pipe.value = 45.0
	await _frames(6)
	check(_main.spec.header_primary_mm == 45.0, "typing a pipe size reaches the engine, got %s" % _main.spec.header_primary_mm)
	check(_shown(panel, "header") and _shown(panel, "muffler_length_mm"), "a four shows header layout and muffler length")
	await _pick(panel, "muffler_style", 4) # straight-through
	check(_main.spec.muffler_length_mm == 0.0, "another muffler type starts from its own size, got %s" % _main.spec.muffler_length_mm)
	await _pick(panel, "muffler_style", 0)
	check(_main.spec.muffler_length_mm == 380.0, "the stock can takes the bike's size back, got %s" % _main.spec.muffler_length_mm)
	await _pick(panel, "catalytic_converter", 0)
	check(not _shown(panel, "catalyst_length_mm"), "no catalyst length once the catalyst is deleted")
	panel = await _load("yamaha_yzf_r1m")
	await _pick(panel, "exhaust_route", 2) # the Ducati box
	check(_main._build_exhaust_layout().pipes.any(func(p): return not p.box.is_empty()), "picking the Ducati box builds it on an inline four")
	check(_shown(panel, "muffler_style") and _shown(panel, "exhaust_route"), "the Ducati box keeps the modular selection visible")
	panel = await _load("harley_sportster_883")
	check(not _shown(panel, "header") and not _shown(panel, "collector_mm") and _shown(panel, "header_primary_mm"), "Sportster rows")
	panel = await _load("ducati_panigale_v4")
	check(not _shown(panel, "muffler_length_mm") and not _shown(panel, "muffler_diameter_mm"), "the Panigale's box has no size rows")
	panel = await _load("amg_m276_v6")
	check(not _shown(panel, "header") and _shown(panel, "muffler_length_mm"), "a car V6 has no header layout row")
	panel = await _load("yamaha_rd350")
	for key in ControlPanel.EXHAUST_ROWS:
		check(not _shown(panel, key), "two-stroke hides " + key)
	# the last bike's header must not carry over, whether the list holds this bike's own header or not
	for id in ["yamaha_yzf_r1m", "yamaha_rd350"]:
		await _load("ducati_panigale_v4")
		await _load(id)
		check(_main.spec.header == "stock", "%s after the Panigale has its own header, got %s" % [id, _main.spec.header])
	# the R1M exhaust is offered on every four-stroke bike and takes over the whole system
	for id in ["honda_cbr150r", "kawasaki_ninja_300", "harley_sportster_883", "ducati_panigale_v4"]:
		panel = await _load(id)
		check(_shown(panel, "exhaust_header_model"), "%s: the R1M exhaust row is offered" % id)
		panel._load_exhaust_system(2)
		await process_frame
		_main.flush_rebuild()
		await _frames(6)
		check(_main.spec.r1_exhaust, "%s: the R1M toggle reaches the spec" % id)
		check(_main.spec.exhaust_route == "side", "%s: the R1M system switches to the side route" % id)
		var built: ExhaustLayout = _main._build_exhaust_layout()
		check(built.r1, "%s: the R1M system is what gets built" % id)
		# the R1M's own pipe size and fixed collector station must not follow the donor bike: that is its engine gap
		check(is_equal_approx(_main.spec.header_primary_mm, ExhaustR1M.PRIMARY_MM),
			"%s: the R1M header keeps its %s mm primary, got %s" % [id, ExhaustR1M.PRIMARY_MM, _main.spec.header_primary_mm])
		for part in built.pipes:
			if part.kind == "primary":
				check(is_equal_approx(part.radii[0], ExhaustR1M.PRIMARY_MM * 0.005),
					"%s: %s keeps the R1M primary radius" % [id, part.name])
		var collector: ExhaustLayout.Pipe = built.pipes.filter(func(p): return p.kind == "collector")[0]
		check(collector.pts[0].is_equal_approx(_main._model.crank_position()
				+ ExhaustR1M.at(Vector3.ZERO, 0.0, ExhaustR1M.FACE, -190.0)),
			"%s: the R1M collector keeps its crank-relative station" % id)
		for key in ["header", "header_primary_mm", "collector_mm", "muffler_length_mm"]:
			check(not _shown(panel, key), "%s: %s is hidden with the R1M system" % [id, key])
	panel = await _load("yamaha_yzf_r1m")
	check(_shown(panel, "exhaust_header_model") and panel._controls["exhaust_header_model"].selected == 1, "the R1M preset comes with its exhaust on")
	panel = await _load("yamaha_rd350")
	check(not _shown(panel, "exhaust_header_model"), "a two-stroke has no R1M exhaust row")
	panel = await _load("bugatti_centodieci")
	check(not _shown(panel, "exhaust_header_model"), "a car has no R1M exhaust row")
	print("PASS exhaust_panel_test" if _fails == 0 else "FAIL exhaust_panel_test %d" % _fails)
	quit(1 if _fails > 0 else 0)
