class_name PauseMenu
extends CanvasLayer

# Pause overlay: one modal plate over the dimmed scene (Resume, Options, Quit), drawn from the shared theme (ui_theme.gd).
# It only reports choices through signals; main.gd decides what they change.

const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")
const Tutorial := preload("res://scripts/tutorial/tutorial.gd")
const GamepadCalibration := preload("res://scripts/ui/gamepad_calibration.gd")

signal setup_requested # Engine setup: main closes the pause plate and opens the panel with pad navigation on
signal resume_requested
signal quality_changed(index: int) # 0 = Low, 1 = High
signal accuracy_changed(index: int) # index into PHYSICS_RATES (or PHYSICS_RATES.size() for custom)
const PHYSICS_RATES := [1200, 2400, 3600, 7200, 10800, 14400, 28800] # physics steps per second the player can choose from
const MIN_CUSTOM_PHYSICS_RATE := 1
const MAX_CUSTOM_PHYSICS_RATE := 1000000
const DEFAULT_CUSTOM_PHYSICS_RATE := 2400
signal blur_toggled(on: bool) # frame blend motion blur, off by default
signal sound_toggled(on: bool) # the engine sound, on or off
signal volume_changed(db: float) # one level for every engine
const VOLUME_MIN_DB := -20.0
const VOLUME_MAX_DB := 30.0
signal fps_toggled(on: bool) # the frame-rate strip, off by default
signal fps_cap_changed(index: int) # 0 = 60 fps, 1 = unlimited
const FPS_CAPS := [60, 0] # frames a second: the panel's own rate, or no cap at all
signal hud_style_changed(index: int)
signal hud_changed(index: int)

var settings_path := "user://settings.cfg"
var _settings := ConfigFile.new()
var _quality: OptionButton
var _accuracy: OptionButton
var _custom_accuracy: SpinBox
var _blur_box: CheckBox
var _fps_box: CheckBox
var _hud_mode: OptionButton
var _fps_cap: OptionButton
var _probe_button: Button
var has_unsaved: Callable # set by main: true when leaving would lose edits to the engine on screen
var _plate: PanelContainer
var _resume_button: Button
var setup_button: Button # the plate's "Engine setup" command, emits setup_requested
var _calibrate_button: Button # under Options: opens the controller calibration overlay

# Diagnostic: the frame cost probe (tools/diagnostics/frame_phases.gd) times one frame of the
# running app on this device, phase by phase, and writes user://frame_phases.txt. It is the only
# way to see where a phone's frame time goes without a PC attached to the game.
signal probe_requested
signal lesson_requested(id: String) # start one lesson from the Lessons list (scripts/tutorial/tutorial.gd LESSONS)
signal menu_requested # back to the title screen

func _setting(key: String, fallback: Variant) -> Variant:
	var value: Variant = _settings.get_value("options", key, fallback)
	return value if typeof(value) == typeof(fallback) else fallback


func _save_setting(key: String, value: Variant) -> void:
	_settings.set_value("options", key, value)
	var err := _settings.save(settings_path)
	if err != OK:
		push_warning("Could not save settings: error %d" % err)


func _ready() -> void:
	Gamepad.refresh_ui_mapping() # the pad reaches every button through the calibrated ui_* actions
	_settings.load(settings_path)
	visible = false
	# R4: the dim has to be above every live surface to be a real scrim. The HUD, the pads and the stats card draw
	# at layers 1-3 and the dyno at 20; at the old layer 2 the bright cluster kept reading through the pause screen.
	# The render dialog (25) stays above the menu, so a finished export can still close while paused.
	layer = 24
	# dims the scene and the pads behind the menu. It stops taps, so nothing below it (pads, settings panel, 3D view) can be touched
	# while paused; the menu's own buttons sit above it and still work. Resume or Esc carry on.
	var dim := ColorRect.new()
	dim.color = UiTheme.SCRIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.follow_focus = true # a pad or Tab can reach a button below a short screen
	scroll.theme = UiTheme.build()
	add_child(scroll)
	var centre := CenterContainer.new()
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(centre)
	var panel := PanelContainer.new()
	panel.theme_type_variation = "PlateBox"
	_plate = panel
	_fit_plate()
	get_viewport().size_changed.connect(_fit_plate) # a rotated phone or a resized window
	centre.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTheme.SP_2) # one spacing scale in the plate too (rule 6)
	panel.add_child(box)

	var title := Label.new()
	title.text = "Paused"
	title.theme_type_variation = "Heading"
	box.add_child(title)
	var hint := Label.new()
	hint.text = "Tap Resume to continue" if OS.has_feature("mobile") else "Esc, Start or Back to resume"
	hint.theme_type_variation = "Muted"
	box.add_child(hint)

	# Engine setup is a top-level command on the plate (not inside _nav_box: that block is the Menu section); main
	# answers it by hiding the plate and opening the settings panel with pad navigation on.
	setup_button = _button("Engine setup", box, "")
	setup_button.pressed.connect(func() -> void: setup_requested.emit())

	var options := _button("Options", box, "")
	var options_box := VBoxContainer.new()
	options_box.visible = false
	options_box.add_theme_constant_override("separation", 10)
	box.add_child(options_box)
	options.pressed.connect(func() -> void: options_box.visible = not options_box.visible)

	var quality_label := Label.new()
	quality_label.text = "Graphics quality"
	options_box.add_child(quality_label)
	var quality := OptionButton.new()
	quality.add_item("Low")
	quality.add_item("High")
	quality.custom_minimum_size = Vector2(0, 48)
	quality.select(clampi(_setting("quality", 0 if OS.has_feature("mobile") else 1), 0, 1))
	quality.item_selected.connect(func(i: int) -> void:
		_save_setting("quality", i)
		quality_changed.emit(i))
	options_box.add_child(quality)
	_quality = quality

	var accuracy_label := Label.new()
	accuracy_label.text = "Physics steps per second"
	options_box.add_child(accuracy_label)
	var accuracy := OptionButton.new()
	populate_accuracy_options(accuracy)
	accuracy.custom_minimum_size = Vector2(0, 48)
	accuracy.select(clampi(_setting("accuracy", 1), 0, PHYSICS_RATES.size()))
	options_box.add_child(accuracy)
	_accuracy = accuracy

	var custom_accuracy := make_custom_rate_spinbox(int(_setting("physics_steps_custom", DEFAULT_CUSTOM_PHYSICS_RATE)))
	custom_accuracy.visible = accuracy.selected == PHYSICS_RATES.size()
	options_box.add_child(custom_accuracy)
	_custom_accuracy = custom_accuracy

	accuracy.item_selected.connect(func(i: int) -> void:
		_save_setting("accuracy", i)
		custom_accuracy.visible = i == PHYSICS_RATES.size()
		if custom_accuracy.visible:
			_save_setting("physics_steps_custom", int(custom_accuracy.value))
		accuracy_changed.emit(i))
	custom_accuracy.value_changed.connect(func(v: float) -> void:
		_save_setting("physics_steps_custom", int(v))
		if accuracy.selected != PHYSICS_RATES.size():
			accuracy.select(PHYSICS_RATES.size())
			_save_setting("accuracy", PHYSICS_RATES.size())
		accuracy_changed.emit(PHYSICS_RATES.size()))

	var fullscreen := CheckBox.new()
	fullscreen.text = "Fullscreen (F11)"
	fullscreen.custom_minimum_size = Vector2(0, UiTheme.TOUCH_MIN) # rule 2: a toggle row is a target too
	fullscreen.button_pressed = _setting("fullscreen", DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)
	fullscreen.toggled.connect(func(on: bool) -> void:
		_save_setting("fullscreen", on)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED))
	if not OS.has_feature("mobile"):
		options_box.add_child(fullscreen)
	_fullscreen_box = fullscreen

	var blur := CheckBox.new()
	blur.text = "Motion blur (costs frame rate)"
	blur.custom_minimum_size = Vector2(0, UiTheme.TOUCH_MIN) # rule 2: a toggle row is a target too
	blur.button_pressed = _setting("blur", false) if not OS.has_feature("mobile") else false
	blur.toggled.connect(func(on: bool) -> void:
		_save_setting("blur", on)
		blur_toggled.emit(on))
	if not OS.has_feature("mobile"): # on the phone's Compatibility renderer the 3D view goes blank with blur on, so it is hidden there
		options_box.add_child(blur)
	_blur_box = blur

	var sound := CheckBox.new()
	sound.text = "Sound"
	sound.custom_minimum_size = Vector2(0, UiTheme.TOUCH_MIN) # rule 2: a toggle row is a target too
	sound.button_pressed = _setting("sound", true)
	sound.toggled.connect(func(on: bool) -> void:
		_save_setting("sound", on)
		sound_toggled.emit(on))
	options_box.add_child(sound)
	_sound_box = sound

	# Quiet engines need it on a phone speaker: the engines keep their real loudness against each other.
	var volume_label := Label.new()
	options_box.add_child(volume_label)
	var volume := HSlider.new()
	volume.min_value = VOLUME_MIN_DB
	volume.max_value = VOLUME_MAX_DB
	volume.step = 1.0
	volume.custom_minimum_size = Vector2(0, UiTheme.TOUCH_MIN)
	volume.value = clampf(_setting("volume_db", 0.0), VOLUME_MIN_DB, VOLUME_MAX_DB)
	var show_volume := func(db: float) -> void: volume_label.text = "Engine volume: %+d dB" % int(db)
	show_volume.call(volume.value)
	volume.value_changed.connect(func(db: float) -> void:
		show_volume.call(db)
		_save_setting("volume_db", db)
		volume_changed.emit(db))
	options_box.add_child(volume)
	_volume = volume

	var fps := CheckBox.new()
	fps.text = "Show FPS"
	fps.custom_minimum_size = Vector2(0, UiTheme.TOUCH_MIN) # rule 2: a toggle row is a target too
	fps.button_pressed = _setting("fps", false)
	fps.toggled.connect(func(on: bool) -> void:
		_save_setting("fps", on)
		fps_toggled.emit(on))
	options_box.add_child(fps)
	_fps_box = fps

	var hud_label := Label.new()
	hud_label.text = "Dashboard"
	options_box.add_child(hud_label)
	_hud_mode = OptionButton.new()
	for mode in ["Drive", "Engine", "Hidden"]:
		_hud_mode.add_item(mode)
	_hud_mode.select(clampi(_setting("hud_mode", 0), 0, 2))
	_hud_mode.item_selected.connect(func(i: int) -> void:
		_save_setting("hud_mode", i)
		hud_changed.emit(i))
	options_box.add_child(_hud_mode)
	var style_label := Label.new()
	style_label.text = "Cluster style"
	options_box.add_child(style_label)
	_hud_style = OptionButton.new()
	for style_name in ["Dial", "Bar", "Twin gauges"]:
		_hud_style.add_item(style_name)
	_hud_style.select(clampi(_setting("hud_style", 0), 0, 2))
	_hud_style.item_selected.connect(func(i: int) -> void:
		_save_setting("hud_style", i)
		hud_style_changed.emit(i))
	options_box.add_child(_hud_style)
	# The renderer runs with vsync off, so without this the app draws as fast as the CPU allows: on a
	# 120 Hz panel that is twice the frames of a 60 Hz one for no visible gain, and twice the heat.
	var fps_label := Label.new()
	fps_label.text = "Frame rate"
	options_box.add_child(fps_label)
	var fps_cap := OptionButton.new()
	fps_cap.add_item("60 fps (cooler, longer battery)")
	fps_cap.add_item("Unlimited (hotter, uses more battery)")
	fps_cap.custom_minimum_size = Vector2(0, 48)
	# The phone ships capped (its panel is 60 Hz and its heat budget is small); a desktop, which ran
	# uncapped before this option existed, keeps that unless the player changes it.
	fps_cap.select(clampi(_setting("fps_cap", 0 if OS.has_feature("mobile") else 1), 0, FPS_CAPS.size() - 1))
	fps_cap.item_selected.connect(func(i: int) -> void:
		_save_setting("fps_cap", i)
		fps_cap_changed.emit(i))
	options_box.add_child(fps_cap)
	_fps_cap = fps_cap
	# Controller calibration: records what the pad's raw buttons and axes are, so a pad Godot has no mapping for
	# still rides. It opens as its own overlay (scripts/ui/gamepad_calibration.gd).
	_calibrate_button = _button("Calibrate controller", options_box, "")
	_calibrate_button.pressed.connect(_open_controller_calibration)
	# Diagnostic, not an option: it writes the numbers, it changes nothing. Under the Dashboard row so a
	# player who never opens Options never sees it.
	_probe_button = _button("Frame cost probe (writes a log)", options_box, "")
	_probe_button.visible = OS.is_debug_build() # a debug tool: a player's build does not show it
	_probe_button.pressed.connect(func() -> void: probe_requested.emit())
	# The Lessons list: one row per built lesson, its title, minutes and a tick once done; picking a row starts it.
	# As the old Restart tutorial button did, starting takes a second tap while a lesson is running: the run on screen would be thrown away.
	_lesson_box = VBoxContainer.new()
	_lesson_box.add_theme_constant_override("separation", 10)
	box.add_child(_lesson_box)
	_build_lessons()
	# R5: "Main menu" and "Credits" are commands, not lessons. They get their own separator and head, so the
	# Lessons block ends where its rows end and the row grammar (title — minutes — tick) belongs to lessons alone.
	_nav_box = VBoxContainer.new()
	_nav_box.add_theme_constant_override("separation", 10)
	box.add_child(_nav_box)
	_nav_box.add_child(VSeparator.new())
	var nav_head := Label.new()
	nav_head.text = "Menu"
	_nav_box.add_child(nav_head)
	# leaving drops the engine as it stands on screen (saved builds stay), so it takes two taps, like Quit
	menu_button = _button("Main menu", _nav_box, "")
	menu_button.pressed.connect(_on_menu_pressed)
	var credits := _button("Credits", _nav_box, "")
	var credits_text := Label.new()
	credits_text.name = "CreditsText"
	credits_text.text = preload("res://scripts/ui/credits.gd").TEXT
	credits_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	credits_text.custom_minimum_size.x = 260
	credits_text.visible = false
	_nav_box.add_child(credits_text)
	credits.pressed.connect(func() -> void: credits_text.visible = not credits_text.visible)

	visibility_changed.connect(_disarm)
	visibility_changed.connect(_focus_resume, CONNECT_DEFERRED)

	# Resume (the main choice) on its own full-width row, Quit last: a thumb aimed at Resume cannot land on Quit. Quit takes two taps.
	var resume := _button("Resume", box, "PrimaryButton")
	_resume_button = resume
	resume.pressed.connect(func() -> void: resume_requested.emit())
	var quit: Button = null
	if not OS.has_feature("web"):
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 8)
		box.add_child(gap)
		quit = _button("Quit", box, "DangerButton")
		quit.pressed.connect(_on_quit_pressed.bind(quit))
	# the order: Resume, Engine setup, Options, Lessons, Menu (Main menu/Credits), Quit
	var order: Array = [title, hint, resume, setup_button, options, options_box, _lesson_box, _nav_box]
	for k in order.size():
		box.move_child(order[k], k)
	if quit != null:
		box.move_child(quit.get_parent().get_child(quit.get_index() - 1), box.get_child_count() - 2) # its gap, then Quit itself
		box.move_child(quit, box.get_child_count() - 1)


func _focus_resume() -> void:
	# Enter or a pad's A resumes while the menu is still on screen.
	if _resume_button.is_visible_in_tree():
		_resume_button.grab_focus()


# Opens the controller calibration overlay (scripts/ui/gamepad_calibration.gd); focus comes back to Options when it
# closes so the pad can carry on without a mouse.
func _open_controller_calibration() -> void:
	GamepadCalibration.open(get_tree())
	for node in get_tree().get_nodes_in_group("gamepad_calibration"):
		if not node.tree_exited.is_connected(_on_calibration_closed):
			node.tree_exited.connect(_on_calibration_closed)


func _on_calibration_closed() -> void:
	_focus_after_calibration.call_deferred()


func _focus_after_calibration() -> void:
	if not is_inside_tree() or not visible:
		return
	if not get_tree().get_nodes_in_group("gamepad_calibration").is_empty():
		return
	if _calibrate_button != null and _calibrate_button.is_visible_in_tree():
		_calibrate_button.grab_focus()
	elif _resume_button != null and _resume_button.is_visible_in_tree():
		_resume_button.grab_focus()


# Tall buttons so they are easy to tap on a phone; the accent colour marks the main choice.
# Keeps the fullscreen checkbox in step with F11, without sending the signal back.
func set_fullscreen_checked(on: bool) -> void:
	if _fullscreen_box:
		_fullscreen_box.set_pressed_no_signal(on)
		_save_setting("fullscreen", on)


func _fit_plate() -> void:
	_plate.custom_minimum_size = Vector2(minf(560.0, get_viewport().get_visible_rect().size.x - 32.0), 0)


# Leaving drops the engine as it stands on screen (saved builds stay): with edits that are not saved it takes a second tap, and says what is lost.
func _on_menu_pressed() -> void:
	if not _menu_armed and has_unsaved.is_valid() and bool(has_unsaved.call()):
		_menu_armed = true
		menu_button.text = "Unsaved engine: tap again to leave"
		return
	menu_requested.emit()


# Opening or closing the menu puts the two-tap buttons back and re-reads the lesson ticks (one may have finished).
func _disarm() -> void:
	_menu_armed = false
	_quit_armed = false
	if menu_button != null:
		menu_button.text = "Main menu"
	_lessons_refresh()


func _build_lessons() -> void:
	var label := Label.new()
	label.text = "Lessons"
	_lesson_box.add_child(label)
	for entry in Tutorial.LESSONS:
		var id := String((entry as Dictionary)["id"])
		var b := _button("", _lesson_box, "") # the text is set by _lessons_refresh: title, minutes, tick
		b.pressed.connect(_on_lesson_pressed.bind(id, b))
		_lesson_buttons[id] = b
	_lessons_refresh()


# What a row says: the title, the planned length, and a tick once the lesson's done flag is set.
func _lesson_text(id: String) -> String:
	var entry := Tutorial.lesson(id)
	var tick := "  ✓" if Tutorial.lesson_done(id) else ""
	return "%s — %d min%s" % [entry["title"], int(entry["minutes"]), tick]


func _lessons_refresh() -> void:
	for id in _lesson_buttons:
		(_lesson_buttons[id] as Button).text = _lesson_text(id)
	_armed_lesson = null


# A lesson running on screen is thrown away by starting one, so the first tap on a row says so and the second starts it.
func _on_lesson_pressed(id: String, button: Button) -> void:
	if tutorial_running.is_valid() and bool(tutorial_running.call()) and _armed_lesson != button:
		_lessons_refresh()
		_armed_lesson = button
		button.text = "Start over: tap again"
		return
	lesson_requested.emit(id)


func _on_quit_pressed(button: Button) -> void:
	if not _quit_armed:
		_quit_armed = true
		button.text = "Tap again to quit"
		return
	get_tree().quit()


var _fullscreen_box: CheckBox
var _quit_armed := false
var _menu_armed := false
var _lesson_box: VBoxContainer
var _nav_box: VBoxContainer # R5: the Main menu / Credits block, kept out of the Lessons list
var _lesson_buttons := {} # lesson id -> its row button, so opening the menu can re-read the ticks
var _armed_lesson: Button # a row waiting for its confirming tap
var tutorial_running: Callable # set by main: true while the tutorial is on screen
var menu_button: Button


func physics_rate() -> int:
	if _accuracy != null and _accuracy.selected == PHYSICS_RATES.size() and _custom_accuracy != null:
		return clampi(int(_custom_accuracy.value), MIN_CUSTOM_PHYSICS_RATE, MAX_CUSTOM_PHYSICS_RATE)
	var idx := clampi(_accuracy.selected if _accuracy != null else 1, 0, PHYSICS_RATES.size() - 1)
	return PHYSICS_RATES[idx]


static func populate_accuracy_options(option: OptionButton) -> void:
	for rate in PHYSICS_RATES:
		var suffix := "  (fast)" if rate == 1200 else ("  (balanced, recommended)" if rate == 2400 else ("  (accurate)" if rate == 3600 else "  (ultra, slow)"))
		option.add_item("%s steps a second%s" % [rate, suffix])
	option.add_item("Custom...")


static func make_custom_rate_spinbox(initial_rate: int) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = MIN_CUSTOM_PHYSICS_RATE
	spin.max_value = MAX_CUSTOM_PHYSICS_RATE
	spin.step = 1
	spin.rounded = true
	spin.suffix = " steps/s"
	spin.custom_minimum_size = Vector2(0, 44)
	spin.value = clampi(initial_rate, MIN_CUSTOM_PHYSICS_RATE, MAX_CUSTOM_PHYSICS_RATE)
	return spin


# Keeps the checkbox in step with the Sound button and M, without sending the signal back.
func set_sound_checked(on: bool) -> void:
	if _sound_box:
		_sound_box.set_pressed_no_signal(on)
		_save_setting("sound", on)


func apply_settings() -> void:
	quality_changed.emit(_quality.selected)
	accuracy_changed.emit(_accuracy.selected)
	blur_toggled.emit(_blur_box.button_pressed)
	sound_toggled.emit(_sound_box.button_pressed)
	volume_changed.emit(_volume.value)
	fps_toggled.emit(_fps_box.button_pressed)
	fps_cap_changed.emit(_fps_cap.selected)
	hud_changed.emit(_hud_mode.selected)
	hud_style_changed.emit(_hud_style.selected)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if _fullscreen_box.button_pressed else DisplayServer.WINDOW_MODE_WINDOWED)


var _sound_box: CheckBox
var _volume: HSlider
var _hud_style: OptionButton


# A tall button (easy to tap on a phone); the variation names the look: "PrimaryButton" hot, "DangerButton" outlined red, "" the neutral button.
func _button(text: String, parent: Control, variation: String) -> Button:
	var b := Button.new()
	b.text = text
	UiTheme.menu_button(b, variation)
	parent.add_child(b)
	return b
