class_name MainMenu
extends Control

# The title screen, after the launcher's update check (or straight from the editor): Continue (or Play on a first start), New engine, Builds,
# Tutorial, Options, Credits, Quit. It only chooses what the game scene does on arrival, through the root meta "start_mode" that main.gd reads
# and clears. Options here write the same settings file the pause menu uses, so the game starts with them. The class name is what the updater
# looks for before it reloads the game in place (patcher.gd, _on_main_menu).

const GAME_SCENE := "res://scenes/main.tscn"
const GUN_SIMULATION_SCENE := "res://scenes/gun_simulation.tscn"
const START_MODE := "start_mode" # root meta, read by main.gd: "continue", "new", "builds", "tutorial" or "explore"
const BACKDROP := "res://assets/ui/title_backdrop.jpg"
const SETTINGS_PATH := "user://settings.cfg"
const BUILDS_PATH := "user://engine_builds.cfg"
const NARROW_PX := 700.0 # below this width (a narrow window) the column is centred and the title smaller
const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")
const PatchInfo := preload("res://scripts/platform/updates/patch_info.gd")
const Credits := preload("res://scripts/ui/credits.gd")
const LoadingScreen := preload("res://scripts/ui/loading_screen.gd")
const GamepadCalibration := preload("res://scripts/ui/gamepad_calibration.gd")

var play_button: Button
var play_caption: Label # under Continue: which engine it picks up
var new_button: Button
var builds_button: Button
var tutorial_button: Button
var explore_button: Button
var options_button: Button
var credits_button: Button
var quit_button: Button
var credits_dialog: AcceptDialog
var options_dialog: AcceptDialog
var _accuracy_option: OptionButton
var _custom_accuracy: SpinBox
var _margin: MarginContainer
var _column: VBoxContainer
var _title: Label
var _backdrop: TextureRect
var _settings := ConfigFile.new()
var graphics := preload("res://scripts/ui/graphics_options.gd").new()
var _starting := false


func _ready() -> void:
	# Read the saved controller profiles first: boot() also teaches the menu buttons the calibrated ui_accept /
	# ui_cancel / d-pad mapping, so the pad can drive the title screen from its first frame.
	Gamepad.boot()
	_settings.load(SETTINGS_PATH)
	_build()
	get_viewport().size_changed.connect(_fit)
	_fit()
	play_button.grab_focus() # Enter, Space or a pad's A starts the game
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.45)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: # Android's Back: close what is open, else leave the app
		if not _close_dialogs():
			get_tree().quit()


# Esc closes what is open; with nothing open it moves to Quit, so a second press of Enter is needed to leave.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if not _close_dialogs() and quit_button != null:
			quit_button.grab_focus()
		get_viewport().set_input_as_handled()


func _close_dialogs() -> bool:
	for dialog in [graphics, credits_dialog, options_dialog]:
		if dialog.visible:
			dialog.hide()
			return true
	return false


func _setting(key: String, fallback: Variant) -> Variant:
	var value: Variant = _settings.get_value("options", key, fallback)
	return value if typeof(value) == typeof(fallback) else fallback


func _save_setting(key: String, value: Variant) -> void:
	_settings.set_value("options", key, value)
	_settings.save(SETTINGS_PATH)


func _build() -> void:
	theme = UiTheme.build()
	var back := ColorRect.new()
	back.color = UiTheme.INK_0
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	if ResourceLoader.exists(BACKDROP):
		_backdrop = TextureRect.new()
		_backdrop.texture = load(BACKDROP)
		_backdrop.flip_h = true # the bike sits to the right of the text
		_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
		_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_backdrop)
		_drift(_backdrop)
	# the ink fades from the left, where the text is, into the picture: the grade is directional, only the text side dims (F1)
	var fade := TextureRect.new()
	var fade_gradient := Gradient.new()
	fade_gradient.offsets = PackedFloat32Array([0.0, 0.38, 0.62])
	fade_gradient.colors = PackedColorArray([Color(UiTheme.INK_0, 0.99), Color(UiTheme.INK_0, 0.88), Color(UiTheme.INK_0, 0.0)]) # dark behind the column, the hero stays bright
	var fade_texture := GradientTexture2D.new()
	fade_texture.gradient = fade_gradient
	fade_texture.fill_from = Vector2(0.0, 0.5)
	fade_texture.fill_to = Vector2(1.0, 0.5)
	fade.texture = fade_texture
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	# a warm glow rising from the bottom: the engine's colour on the ink
	var glow := TextureRect.new()
	var gradient := Gradient.new()
	gradient.set_color(0, Color(UiTheme.HOT, 0.0))
	gradient.set_color(1, Color(UiTheme.HOT, 0.2))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0.5, 0.0)
	texture.fill_to = Vector2(0.5, 1.0)
	glow.texture = texture
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)

	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margin.add_theme_constant_override("margin_top", 32)
	_margin.add_theme_constant_override("margin_bottom", 32)
	add_child(_margin)
	var scroll := ScrollContainer.new() # a short landscape phone: the column scrolls instead of running off the screen
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true # a pad or Tab can reach a button below a short screen
	_margin.add_child(scroll)
	var holder := VBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(holder)
	var above := Control.new() # spacers above and below keep the column centred in the height
	above.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.add_child(above)
	_column = VBoxContainer.new()
	_column.custom_minimum_size = Vector2(400, 0)
	_column.add_theme_constant_override("separation", UiTheme.SP_2) # F8: one spacing scale, not eyeballed gaps
	holder.add_child(_column)
	var below := Control.new()
	below.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.add_child(below)

	_title = Label.new()
	_title.text = "ENGINE\nBUILDER"
	_title.add_theme_font_override("font", UiTheme.font(UiTheme.Face.NUM, 700))
	_title.add_theme_constant_override("line_spacing", -10)
	_title.add_theme_color_override("font_color", Color("f2eee8"))
	_column.add_child(_title)
	var rule := ColorRect.new()
	rule.color = UiTheme.HOT
	rule.custom_minimum_size = Vector2(88, 4)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_column.add_child(rule)
	var tagline := Label.new()
	tagline.text = "Build the engine. Hear it. Ride it."
	tagline.add_theme_color_override("font_color", UiTheme.TEXT)
	tagline.add_theme_font_size_override("font_size", 21)
	_column.add_child(tagline)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, UiTheme.SP_4)
	_column.add_child(gap)

	# the way in, then what to start, then the rest: Continue (the last engine) | New engine, Builds, Tutorial | Options, Credits | Quit
	play_button = _button(_continue_text(), "PrimaryButton")
	play_button.pressed.connect(_start.bind("continue"))
	play_caption = Label.new()
	play_caption.text = _continue_caption()
	play_caption.visible = play_caption.text != ""
	# Sheet-A nit (18:49 #3): over the menu art the caption rendered muted-on-orange — a pairing no token audit
	# sees because it is the artwork that turns orange. The caption gets a solid plate: the audited MUTED-on-PLATE
	# pair (7.7:1) whatever the scene behind it paints.
	play_caption.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.PLATE_BG, UiTheme.R_CTL, 10, 4))
	play_caption.add_theme_color_override("font_color", UiTheme.TEXT)
	play_caption.add_theme_font_size_override("font_size", 16)
	_column.add_child(play_caption)
	_gap(UiTheme.SP_2)
	new_button = _button("New engine", "")
	new_button.pressed.connect(_start.bind("new"))
	var builds := _build_count()
	builds_button = _button("Builds (%d)" % builds, "")
	builds_button.visible = builds > 0
	builds_button.pressed.connect(_start.bind("builds"))
	explore_button = _button("Explore Badung", "")
	explore_button.pressed.connect(_start.bind("explore"))
	var gun_simulation_button := _button("Gun simulation", "")
	gun_simulation_button.name = "GunSimulationButton"
	gun_simulation_button.pressed.connect(_open_gun_simulation)
	tutorial_button = _button("Tutorial", "")
	tutorial_button.pressed.connect(_start.bind("tutorial"))
	_gap(UiTheme.SP_5)
	options_button = _button("Options", "")
	options_button.pressed.connect(func() -> void: options_dialog.popup_centered())
	credits_button = _button("Credits", "")
	credits_button.pressed.connect(func() -> void: credits_dialog.popup_centered())
	if not OS.has_feature("web"):
		_gap(UiTheme.SP_5)
		quit_button = _button("Quit", "DangerButton")
		quit_button.pressed.connect(func() -> void: get_tree().quit())

	var version := Label.new()
	# F6: no leaked dev flag: a built-in build shows its channel as a player word, not "built-in"
	var channel := PatchInfo.label().to_lower()
	version.text = "v%s · %s" % [str(ProjectSettings.get_setting("application/config/version", "")), "stable" if channel == "built-in" else channel]
	version.theme_type_variation = "Mono"
	version.add_theme_font_size_override("font_size", 14)
	version.add_theme_color_override("font_color", UiTheme.MUTED)
	version.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	version.offset_left = 24
	version.offset_top = -36
	version.offset_bottom = -12
	add_child(version)

	credits_dialog = AcceptDialog.new()
	credits_dialog.theme = UiTheme.build()
	credits_dialog.title = "Credits"
	credits_dialog.dialog_text = Credits.TEXT
	credits_dialog.dialog_autowrap = true
	credits_dialog.min_size = Vector2i(460, 0)
	add_child(credits_dialog)
	_build_options()
	# Closing a dialog (OK, Esc or pad B) hands focus back to Play so the pad can keep moving through the menu.
	credits_dialog.visibility_changed.connect(_on_dialog_visibility_changed.bind(credits_dialog))
	options_dialog.visibility_changed.connect(_on_dialog_visibility_changed.bind(options_dialog))


func _button(text: String, variation: String) -> Button:
	var button := Button.new()
	button.text = text
	UiTheme.menu_button(button, variation)
	_column.add_child(button)
	return button


func _gap(height: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, height)
	_column.add_child(gap)


# "Continue" when there is a last engine worth picking up, else "Play"; the engine's name goes under the button.
func _continue_text() -> String:
	var id := PanelPresets.last_engine()
	return "Play" if id == "" or id == "new_engine" or not Presets.PRESETS.has(id) else "Continue"


func _continue_caption() -> String:
	var id := PanelPresets.last_engine()
	if id == "" or not Presets.PRESETS.has(id):
		return ""
	return "Starts on a blank engine" if id == "new_engine" else "Last engine: %s" % str(Presets.PRESETS[id].get("display_name", id))


func _build_count() -> int:
	var config := ConfigFile.new()
	return config.get_sections().size() if config.load(BUILDS_PATH) == OK else 0


# The settings a player wants before playing. They are the pause menu's own, in the same file, so the game starts with them.
func _build_options() -> void:
	options_dialog = AcceptDialog.new()
	options_dialog.theme = UiTheme.build()
	options_dialog.title = "Options"
	options_dialog.min_size = Vector2i(420, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	options_dialog.add_child(box)
	add_child(graphics)
	graphics.build(_settings,SETTINGS_PATH)
	var graphics_button := Button.new()
	graphics_button.text = "Graphics"
	graphics_button.custom_minimum_size.y = 44
	graphics_button.pressed.connect(func() -> void:
		options_dialog.hide()
		graphics.open())
	graphics.visibility_changed.connect(func() -> void:
		if not graphics.visible and is_inside_tree() and not is_queued_for_deletion():
			options_dialog.popup_centered.call_deferred()
			graphics_button.grab_focus.call_deferred())
	box.add_child(graphics_button)
	var accuracy_label := Label.new()
	accuracy_label.text = "Physics steps per second"
	box.add_child(accuracy_label)
	var accuracy := OptionButton.new()
	PauseMenu.populate_accuracy_options(accuracy)
	accuracy.custom_minimum_size = Vector2(0, 44)
	accuracy.select(clampi(int(_setting("accuracy", 1)), 0, PauseMenu.PHYSICS_RATES.size()))
	box.add_child(accuracy)
	_accuracy_option = accuracy
	var custom_accuracy := PauseMenu.make_custom_rate_spinbox(int(_setting("physics_steps_custom", PauseMenu.DEFAULT_CUSTOM_PHYSICS_RATE)))
	custom_accuracy.visible = accuracy.selected == PauseMenu.PHYSICS_RATES.size()
	box.add_child(custom_accuracy)
	_custom_accuracy = custom_accuracy
	accuracy.item_selected.connect(func(i: int) -> void:
		_save_setting("accuracy", i)
		custom_accuracy.visible = i == PauseMenu.PHYSICS_RATES.size()
		if custom_accuracy.visible:
			_save_setting("physics_steps_custom", int(custom_accuracy.value)))
	custom_accuracy.value_changed.connect(func(v: float) -> void:
		_save_setting("physics_steps_custom", int(v))
		if accuracy.selected != PauseMenu.PHYSICS_RATES.size():
			accuracy.select(PauseMenu.PHYSICS_RATES.size())
			_save_setting("accuracy", PauseMenu.PHYSICS_RATES.size()))
	options_dialog.confirmed.connect(func() -> void:
		if custom_accuracy.visible:
			custom_accuracy.apply())
	var sound := CheckBox.new()
	sound.text = "Sound"
	sound.button_pressed = bool(_setting("sound", true))
	sound.toggled.connect(func(on: bool) -> void: _save_setting("sound", on))
	box.add_child(sound)
	# Controller calibration: a pad Godot has no mapping for still rides after this. It opens as its own overlay
	# (scripts/ui/gamepad_calibration.gd) and the dialog is closed first because embedded windows draw above CanvasLayers.
	var calibrate := Button.new()
	calibrate.text = "Calibrate controller"
	calibrate.custom_minimum_size = Vector2(0, 44)
	calibrate.pressed.connect(_open_controller_calibration)
	box.add_child(calibrate)
	var more := Label.new()
	more.text = "More options are in the pause menu, in the game."
	more.theme_type_variation = "Muted"
	box.add_child(more)
	add_child(options_dialog)


# Opens the controller calibration overlay (scripts/ui/gamepad_calibration.gd). The Options dialog is an embedded
# window and embedded windows draw above CanvasLayers, so it is hidden first; focus returns to Play once the overlay
# closes, so the menu can be driven with the pad alone.
func _open_controller_calibration() -> void:
	options_dialog.hide()
	GamepadCalibration.open(get_tree())
	for node in get_tree().get_nodes_in_group("gamepad_calibration"):
		if not node.tree_exited.is_connected(_on_calibration_closed):
			node.tree_exited.connect(_on_calibration_closed)


func _on_calibration_closed() -> void:
	_restore_focus.call_deferred()


func _on_dialog_visibility_changed(dialog: Window) -> void:
	if not dialog.visible:
		_restore_focus.call_deferred()


# Puts focus back where the pad can move again: Play, unless a dialog or another overlay still owns the screen.
func _restore_focus() -> void:
	if not is_inside_tree() or play_button == null:
		return
	for dialog in [graphics, credits_dialog, options_dialog]:
		if dialog != null and dialog.visible:
			return
	if not get_tree().get_nodes_in_group("gamepad_calibration").is_empty():
		return
	if not get_tree().get_nodes_in_group("onscreen_keyboard").is_empty():
		return
	if play_button.is_visible_in_tree():
		play_button.grab_focus()


# Wide window (desktop, landscape phone): the column at the left, big title. A narrow one: centred, smaller
# title, clear of a display cutout. The phone is landscape-only, so width is the only shape this has to serve.
func _fit() -> void:
	var width := get_viewport_rect().size.x
	var narrow := width < NARROW_PX
	var inset := 0.0
	if OS.has_feature("mobile"):
		var screen_w := float(DisplayServer.screen_get_size().x)
		inset = float(DisplayServer.get_display_safe_area().position.x) * width / maxf(screen_w, 1.0)
	_margin.add_theme_constant_override("margin_left", int(maxf(24.0 if narrow else 96.0, inset + 16.0)))
	_margin.add_theme_constant_override("margin_right", 24 if narrow else 32)
	_column.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if narrow else Control.SIZE_SHRINK_BEGIN
	_column.custom_minimum_size.x = minf(400.0, width - 48.0)
	_title.add_theme_font_size_override("font_size", 52 if narrow else 76)
	credits_dialog.min_size.x = int(minf(460.0, width - 32.0)) # a narrow window is narrower than the dialogs
	options_dialog.min_size.x = int(minf(420.0, width - 32.0))
	if _backdrop != null:
		# F1: no flat dim any more. The picture keeps its light; only the narrow centred column gets a modest grade to sit on.
		_backdrop.modulate = Color(1.04, 1.02, 0.97, 1.0) if not narrow else Color(0.8, 0.8, 0.82, 1.0)
		# F7: recompose by oversizing the frame into the picture, cropped hardest at the bottom right: the stray cropped cylinder and the seam edge both fall off screen
		_backdrop.offset_left = -width * 0.06
		_backdrop.offset_top = -width * 0.02
		_backdrop.offset_right = width * 0.18
		_backdrop.offset_bottom = width * 0.10


# A slow push in on the picture, back and forth, so the screen is never still.
func _drift(target: Control) -> void:
	target.pivot_offset = target.size / 2.0
	target.resized.connect(func() -> void: target.pivot_offset = target.size / 2.0)
	var tween := create_tween().set_loops()
	tween.tween_property(target, "scale", Vector2(1.07, 1.07), 18.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(target, "scale", Vector2.ONE, 18.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _open_gun_simulation() -> void:
	if _starting:
		return
	_starting = get_tree().change_scene_to_file(GUN_SIMULATION_SCENE) == OK


# Into the game. The tutorial starts by itself on a first run; the Tutorial button asks for it whenever the player wants.
func _start(mode: String) -> void:
	if _starting:
		return
	_starting = true # a second click must not start a second load
	get_tree().root.set_meta(START_MODE, mode)
	LoadingScreen.new().begin(get_tree(), GAME_SCENE)
