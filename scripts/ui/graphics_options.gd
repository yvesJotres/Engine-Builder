extends AcceptDialog

const UI := preload("res://scripts/ui/theme/ui_theme.gd")
const LOW := {"scale": 1, "aa": 0, "shadows": 0, "ao": 0, "ssr": 0, "mirror": 0, "bloom": 0, "fog": 0, "atmosphere": 0}
const HIGH := {"scale": 2, "aa": 2, "shadows": 1, "ao": 2, "ssr": 2, "mirror": 1, "bloom": 1, "fog": 1, "atmosphere": 1}
const BALANCED := {"scale": 2, "aa": 1, "shadows": 1, "ao": 1, "ssr": 1, "mirror": 0, "bloom": 1, "fog": 0, "atmosphere": 0}
const PRESETS := [LOW, HIGH, BALANCED]
const SCALES := [0.67, 0.85, 1.0]
const SHUTTERS := [0.2, 0.4, 0.65]
const SWITCH := ["Off","On"]
signal changed
signal cap_changed(index: int)
var fullscreen := CheckBox.new()
var cap := OptionButton.new()
var pages := TabBar.new()
var display := VBoxContainer.new()
var effects := VBoxContainer.new()
var quality := OptionButton.new()
var blur := CheckBox.new()
var fields := {}
var values := {}
var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
var _box := display
var _config: ConfigFile
var _path: String
var _scroll := ScrollContainer.new()

func build(config: ConfigFile, path: String) -> void:
	_config = config
	_path = path
	title = "Graphics"
	theme = UI.build()
	ok_button_text = "Done"
	exclusive = true
	var border := UI.box(UI.INK_1, 8, 12, 10, UI.INK_4)
	border.expand_margin_top = 34
	theme.set_stylebox("embedded_border","Window",border)
	theme.set_stylebox("embedded_unfocused_border","Window",border)
	theme.set_stylebox("panel","AcceptDialog",UI.box(UI.INK_1,6,16,14))
	get_ok_button().theme_type_variation = "PrimaryButton"
	get_ok_button().custom_minimum_size = Vector2(136,44)
	var layout := VBoxContainer.new()
	add_child(layout)
	pages.add_tab("Display")
	pages.add_tab("Effects")
	pages.tab_alignment = TabBar.ALIGNMENT_CENTER
	pages.custom_minimum_size.y = 44
	pages.add_theme_stylebox_override("tab_selected",UI.box(UI.INK_4,6,24,10))
	pages.add_theme_stylebox_override("tab_unselected",UI.box(UI.INK_2,6,24,10))
	pages.add_theme_color_override("font_selected_color",UI.HOT_HI)
	layout.add_child(pages)
	_scroll.follow_focus = true
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(_scroll)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(stack)
	for page in [display,effects]:
		page.add_theme_constant_override("separation",6)
		stack.add_child(page)
	effects.hide()
	pages.tab_changed.connect(func(index: int) -> void:
		display.visible = index == 0
		effects.visible = index == 1
		_scroll.scroll_vertical = 0)
	_section("IMAGE QUALITY")
	for label in ["Low", "High", "Balanced", "Custom"]:
		quality.add_item(label)
	quality.set_item_disabled(3,true)
	_row("Preset", quality)
	quality.item_selected.connect(_preset)
	_option("scale","Render resolution",["67%","85%","100%"])
	_option("aa","Anti-aliasing",["Off","2× MSAA","4× MSAA"])
	_option("shadows","Shadows",SWITCH)
	_section("DISPLAY")
	for rate in ["60 fps","Unlimited","90 fps","120 fps","144 fps"]:
		cap.add_item(rate)
	cap.select(_read("fps_cap",0 if OS.has_feature("mobile") else 1,cap.item_count-1))
	cap.item_selected.connect(func(i: int) -> void:
		_config.set_value("options","fps_cap",i)
		_save()
		cap_changed.emit(i))
	_row("Frame rate limit",cap)
	fullscreen.text = "Fullscreen (F11)"
	fullscreen.custom_minimum_size.y = 44
	fullscreen.visible = not OS.has_feature("mobile")
	fullscreen.button_pressed = _flag("fullscreen",DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)
	fullscreen.toggled.connect(func(on: bool) -> void:
		_config.set_value("options","fullscreen",on)
		_save()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED))
	display.add_child(fullscreen)
	_box = effects
	_section("LIGHTING AND REFLECTIONS")
	if not forward:
		var info := Label.new()
		info.theme_type_variation = "Muted"
		info.text = "Advanced effects require Forward+."
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_box.add_child(info)
	_option("ao","Ambient occlusion",["Off","Soft","Strong"],true)
	_option("ssr","Screen-space reflections",["Off","Medium","High"],true)
	_option("mirror","Floor reflections",SWITCH,true)
	_option("bloom","Bloom",SWITCH,true)
	_option("fog","Volumetric fog",SWITCH,true)
	_option("atmosphere","Dust and heat haze",SWITCH,true)
	_section("MOTION")
	blur.text = "Motion blur"
	blur.disabled = not forward
	blur.custom_minimum_size.y = 44
	_box.add_child(blur)
	_option("shutter","Blur strength",["Low","Medium","High"],true)
	blur.toggled.connect(func(on: bool) -> void:
		_config.set_value("options","blur",on)
		_commit())
	var reset := Button.new()
	reset.text = "Reset quality and effects"
	reset.custom_minimum_size.y = 44
	reset.pressed.connect(func() -> void:
		blur.set_pressed_no_signal(false)
		_config.set_value("options","blur",false)
		values.shutter = 1
		_preset(0 if OS.has_feature("mobile") else 1))
	layout.add_child(reset)
	var base := _read("quality",0 if OS.has_feature("mobile") else 1,1)
	var stored: Variant = _config.get_value("options","graphics",{})
	for key in fields:
		var fallback := int(PRESETS[base].get(key,1))
		var v: Variant = stored.get(key,fallback) if stored is Dictionary else fallback
		values[key] = v if v is int and v >= 0 and v < fields[key].item_count - int(fields[key].disabled) else fallback
	blur.set_pressed_no_signal(_flag("blur",false))
	_sync()

func _flag(key: String, fallback: bool) -> bool:
	var value: Variant = _config.get_value("options",key,fallback)
	return value if value is bool else fallback

func _read(key: String, fallback: int, highest: int) -> int:
	var v: Variant = _config.get_value("options",key,fallback)
	return clampi(v,0,highest) if v is int else fallback

func open() -> void:
	popup_centered_clamped(Vector2i(560,650),0.94)
	_scroll.scroll_vertical = 0
	pages.grab_focus.call_deferred()

func _section(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color",UI.HOT_HI)
	label.add_theme_font_size_override("font_size",14)
	label.custom_minimum_size.y = 30
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_box.add_child(label)

func _row(text: String, control: OptionButton) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	control.custom_minimum_size = Vector2(152,44)
	row.add_child(label)
	row.add_child(control)
	_box.add_child(row)

func _option(key: String, label: String, choices: Array, advanced := false) -> void:
	var control := OptionButton.new()
	for choice in choices:
		control.add_item(choice)
	if advanced and not forward:
		control.disabled = true
		control.add_item("Unavailable")
	fields[key] = control
	_row(label,control)
	control.item_selected.connect(func(index: int) -> void:
		values[key] = index
		_commit())

func _preset(index: int) -> void:
	if index >= PRESETS.size():
		return
	values.merge(PRESETS[index],true)
	_commit()

func _sync() -> void:
	var preset := 3
	for i in PRESETS.size():
		if LOW.keys().all(func(key): return values[key] == PRESETS[i][key]):
			preset = i
	quality.select(preset)
	fields.shutter.disabled = not forward or not blur.button_pressed
	for key in fields:
		var control: OptionButton = fields[key]
		control.select(control.item_count-1 if not forward and control.disabled else values[key])

func _commit() -> void:
	_sync()
	_config.set_value("options","quality",0 if quality.selected == 0 else 1)
	_config.set_value("options","graphics",values.duplicate())
	_save()
	changed.emit()

func _save() -> void:
	if _config.save(_path) != OK:
		push_warning("Could not save graphics settings")
