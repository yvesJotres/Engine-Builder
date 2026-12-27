extends SceneTree

var failures := 0

func _init() -> void:
	await process_frame
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var panel: ControlPanel = main._panel
	PanelPresets.select_preset(panel, panel._preset_ids.find("yamaha_yzf_r1m"), false)
	await _settle()
	_check(panel._exhaust_system.selected == 2 and main.spec.exhaust_catalyst_model == "r1m"
		and main.spec.muffler_style == "r1m" and main.spec.r1_exhaust, "R1M starts with the stock kit")
	for id in ["yamaha_yzf_r1m", "yamaha_yzf_r6", "honda_cbr150r", "kawasaki_ninja_300", "ducati_panigale_v4", "harley_sportster_883"]:
		PanelPresets.select_preset(panel, panel._preset_ids.find(id), false)
		panel._load_exhaust_system(2)
		await _settle()
		main.flush_rebuild()
		var kit: ExhaustLayout = main._build_exhaust_layout()
		_check(kit.r1 and kit.r1_box and _has_can(kit, "r1m"), id + " loads the complete kit")
		_check(kit.pipes.filter(func(pipe): return pipe.cyl >= 0).size() == main.spec.cylinders, id + " kit connects each port")
		_pick(panel, "muffler_style", "sport")
		await _settle()
		var sport: ExhaustLayout = main._build_exhaust_layout()
		_check(sport.r1 and sport.r1_box and _has_can(sport, "sport"), id + " muffler swap")
		if id == "yamaha_yzf_r1m":
			_check_link_hardware(kit, true, true)
			_check_link_hardware(sport, true, false)
		_pick(panel, "exhaust_catalyst_model", "standard")
		await _settle()
		var headers: ExhaustLayout = main._build_exhaust_layout()
		_check(headers.r1 and not headers.r1_box and _has_can(headers, "sport"), id + " catalyst swap")
		if id == "yamaha_yzf_r1m":
			_check_link_hardware(headers, false, false)
		panel._load_exhaust_system(2)
		_pick(panel, "exhaust_header_model", "bike")
		await _settle()
		var box: ExhaustLayout = main._build_exhaust_layout()
		_check(not box.r1 and box.r1_box and _has_can(box, "r1m"), id + " header swap")
		panel._load_exhaust_system(1)
		_pick(panel, "exhaust_header_model", "bike")
		_pick(panel, "exhaust_route", "side")
		_pick(panel, "muffler_style", "r1m")
		await _settle()
		_check(_has_can(main._build_exhaust_layout(), "r1m"), id + " R1M muffler without the kit")
	print("Exhaust modular tests failed ", failures)
	quit(int(failures != 0))

func _pick(panel: ControlPanel, key: String, value: String) -> void:
	var option: OptionButton = panel._controls[key]
	panel._select_text(option, value)
	option.item_selected.emit(option.selected)

func _has_can(layout: ExhaustLayout, style: String) -> bool:
	return layout.pipes.any(func(pipe): return pipe.kind == "muffler" and pipe.box.is_empty() and pipe.style == style)

func _check_link_hardware(layout: ExhaustLayout, link: bool, stock_can: bool) -> void:
	var model := Exhaust.new()
	root.add_child(model)
	model.build(layout)
	for part in ["SilencerShieldLower", "SilencerShieldUpper", "ShieldBolt0",
			"SilencerClamp", "SilencerClampBolt", "SilencerClampLug"]:
		_check(model.has_node(part) == link, part + " belongs to the R1M link pipe")
	_check(model.has_node("SilencerSleeve") == stock_can, "the sleeve belongs to the selected can")
	_check(model.has_node("CapScrew") == stock_can, "the stock cap screws are removed with the can")
	model.free()

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _settle() -> void:
	for i in 8:
		await process_frame
