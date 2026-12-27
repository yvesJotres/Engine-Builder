extends SceneTree
# The Exhaust page: catalytic delete reaches the spec, and route rows show only where they do something.
# Run: godot --headless --path . -s res://tests/unit/ui/exhaust_panel_test.gd


func _init() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var panel = main._panel
	PanelPresets.select_preset(panel, panel._preset_ids.find("honda_cbr250rr"), false)
	# start from an inline four, whichever bike the app happened to load
	var start_layout: OptionButton = panel._controls["layout"]
	panel._controls["cyl"].value = 4
	panel._controls["exhaust_outlets"].select(0) # a twin-silencer bike hides the route row
	for i in start_layout.item_count:
		if start_layout.get_item_text(i) == "inline":
			start_layout.select(i)
			start_layout.item_selected.emit(i)
	var cat = panel._controls["catalytic_converter"]
	assert(cat.get_item_text(1) == "Fitted" and cat.selected == 1)
	cat._toggle()
	await process_frame
	main._on_panel_changed()
	assert(cat.get_item_text(cat.selected) == "Deleted" and not main.spec.catalytic_converter)
	var muffler: OptionButton = panel._controls["muffler_style"]
	muffler.select(6) # no muffler
	muffler.item_selected.emit(6)
	main._on_panel_changed()
	assert(main.spec.muffler_style == "none")
	assert(panel._controls["exhaust_route"].visible and not panel._controls["underbody_joint"].visible)
	muffler.select(0)
	muffler.item_selected.emit(0)
	assert(panel._controls["exhaust_route"].visible)
	# the dimensions reach the spec, and a six can be given one silencer or two
	var values := {"collector_mm": 50.0, "collector_back_mm": 200.0, "catalyst_length_mm": 100.0,
		"muffler_length_mm": 400.0, "muffler_diameter_mm": 110.0, "exhaust_tail_mm": 40.0}
	for key in values:
		panel._controls[key].value = values[key]
	main._on_panel_changed()
	for key in values:
		assert(is_equal_approx(main.spec.get(key), values[key]), key)
	# the DB killer narrows the outlet bore, and its bore row only shows while it is fitted
	var killer = panel._controls["db_killer"]
	assert(killer.get_item_text(killer.selected) == "Removed" and not panel._controls["db_killer_mm"].visible)
	killer._toggle()
	await process_frame
	panel._controls["db_killer_mm"].value = 30.0
	main._on_panel_changed()
	var tail: ExhaustLayout.Pipe = ExhaustLayout.build(main.spec).pipes[-1]
	assert(main.spec.db_killer and panel._controls["db_killer_mm"].visible)
	assert(is_equal_approx(tail.radii[-1], 0.15) and tail.outer_radii()[-1] > tail.radii[-1])
	killer._toggle()
	await process_frame
	panel._controls["cyl"].value = 6
	var layout_box: OptionButton = panel._controls["layout"]
	for i in layout_box.item_count:
		if layout_box.get_item_text(i) == "inline":
			layout_box.select(i)
			layout_box.item_selected.emit(i)
	var outlets: OptionButton = panel._controls["exhaust_outlets"]
	outlets.item_selected.emit(0)
	main._on_panel_changed()
	assert(outlets.visible and ExhaustLayout.twin_outlets(main.spec))
	assert(panel._controls["exhaust_route"].visible)
	outlets.select(1)
	outlets.item_selected.emit(1)
	main._on_panel_changed()
	assert(main.spec.exhaust_outlets == "single" and not ExhaustLayout.twin_outlets(main.spec))
	# a V4 can choose its under-engine silencer; a V3 has none
	for i in layout_box.item_count:
		if layout_box.get_item_text(i) == "V":
			layout_box.select(i)
			layout_box.item_selected.emit(i)
	for cylinders in [4, 3]:
		panel._controls["cyl"].value = cylinders
		outlets.item_selected.emit(outlets.selected)
		assert(panel._controls["exhaust_route"].visible)
		assert(not panel._controls["underbody_joint"].visible)
	main.free()
	print("exhaust_panel_test: PASS")
	quit()
