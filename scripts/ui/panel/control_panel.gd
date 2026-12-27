class_name ControlPanel
extends CanvasLayer
const ABS_AVAILABLE := true # wheel-slip physics exists: scripts/sim/wheel.gd and scripts/sim/abs_controller.gd
const TRACTION_AVAILABLE := true # physics: EngineSim._update_traction_control
# The camera views, in the order their buttons appear. One list, so a key or the pad can cycle exactly what the panel
# offers instead of a second copy drifting out of step.
const CAMERA_VIEWS := ["Vehicle", "Engine"]

# Left-hand panel: the engine kill switch, the engine preset, then one section at a time (engine, air and fuel, valves, timing,
# tuning), followed by validation warnings. Changes are reported through signals; main.gd applies them to the simulation.
# Each section holds one label and one value per row, so the panel does not crowd the screen.

const PartsFilter := preload("res://scripts/ui/panel/parts_filter.gd")

signal changed
signal appearance_changed
signal section_changed

const PART_APPEARANCE := preload("res://scripts/model/part_appearance.gd")
var appearance := {}
var appearance_variant := ""
var _factory_colors := {}
var _factory_picker: OptionButton
var _appearance_rows := {}
var _appearance_samples := {}
signal refuel_pressed
signal kill_switch_changed(killed: bool)
signal starter_changed(held: bool)
signal camera_requested(view: String)
signal engine_cover_changed(assembled: bool)
signal parts_changed # read hidden_parts
signal dyno_pressed
signal render_pressed

const PANEL_WIDTH := 420.0 # fixed column width: wide enough for the longest rows, and the same on every tab
const PANEL_FONT := 18 # text size on the panel, up from the default 16
const PANEL_MARGIN := 16.0 # gap between the panel and the screen edge
const GAP := 8 # space between sections and rows (UiTheme.SP_2)
const CONTROL_HEIGHT := UiTheme.TOUCH_MIN # F18: 44 px: every spin box, dropdown and button is a legal touch target
const LABEL_WIDTH := 132.0
const ENGINE_LIBRARY := preload("res://scripts/presets/engine_library.gd")
const PanelTheme := preload("res://scripts/ui/panel/panel_theme.gd")
const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")
const HEADING := UiTheme.TEXT # blue is reserved for torque data; section titles are plain text

var compression_ratio := 11.3 # mirrors the "cr" control, so a preset or a saved build carries each bike's own ratio
var crossplane := false # not on screen, set by the preset
var fire_deg: Array = [] # not on screen, set by the preset: the engine's ignition wiring, so the firing matches it
var bank_angle := 90.0
var vehicle_kg := 215.0 # not on screen, set by the preset
var primary_ratio := 3.26 # gearbox values, set by the preset (defaults: K45R)
var exhaust_valve_mm := 17.0
var intake_seat_mm := 0.0
var exhaust_seat_mm := 0.0
var wall_heat_scale := 1.0
var valve_cd := 0.7
var final_drive := 3.0
var gear_ratios: Array = Gearbox.ratios()
var _vehicle_settings := {}
var _controls := {}
var hidden_parts := {} # PartsFilter group -> true
var _part_buttons := {}
var _feature_labels := {}
var _visibility_conditions := {} # key -> condition name, for schema-driven visibility
var _preset_button: OptionButton
var _displacement_value: Label # read-only cc under Stroke
var _library_ready := false
var _restore_pending := false # the app asked for the previous session's engine; the library was not ready yet
var _preset_ids: Array = []
var _preset_keys: Array = []
var _kill_button: Button
var _ignition_hint: Label # persistent caption under the rider row while the ignition is OFF
var _starter_button: Button # HOLD TO START, which the tutorial outlines
var _twin_label: Label
var _custom_pin_label: Label
var _crank_label: Label
var _bank_label: Label
var _shared_pins_label: Label
var _layout_label: Label # the row label beside the layout dropdown
var _pin_sep_label: Label # the row label beside the crank pin separation
var _firing_order: LineEdit
var _firing_message: Label
const INTAKE_DIMENSIONS := ["stack_length", "throttle_bore_mm", "runner_bore_mm", "runner_length_m", "intake_valve_mm"]
const INTAKE_CATALOG := "res://assets/intake/systems.json"
var _intake_system: OptionButton
var _intake_titles := {}
var _firing_rows: Array[Control] = [] # the firing-order rows: only a multi-cylinder engine has a firing order
var _warning: Label
var _row_labels := {} # key -> the Label in front of its control, for the search box
var _search: LineEdit
var _no_results := Label.new()
var parts_toggle: Button
const SoundTuning := preload("res://scripts/audio/sound_tuning.gd")
var builds_path := "user://engine_builds.cfg"
var _build_name: LineEdit
var builds_toggle: Button # the Builds drawer's button
var _saved_controls := {} # the controls as they were when a build was last saved or loaded
var _save_button: Button # the Builds drawer's Save, which the tutorial outlines
var _scroll: ScrollContainer # the pages' scroll area, so the tutorial can bring a control into view
var _scroll_host: Control # the plain box the sheet's scroll lives in: it takes the column's leftover height
var _builds: OptionButton
var _build_list: VBoxContainer
var _build_status: Label
var _overwrite_dialog: ConfirmationDialog
var _pending_build := ""
var _delete_dialog: ConfirmationDialog
var _pending_delete := ""

# Categories, tabs, category keys, and plain vars are defined in PanelSchema.
# ControlPanel re-exports them for convenience and backward compatibility with tests.
const CATEGORIES := PanelSchema.CATEGORIES
const CATEGORY_TABS := PanelSchema.CATEGORY_TABS
const CATEGORY_KEYS := PanelSchema.CATEGORY_KEYS
const PLAIN_VARS := PanelSchema.PLAIN_VARS
var _category_selector: OptionButton
var workspace_rows: Array[Control] = [] # Existing action rows that the desktop workspace can reparent.
var _pages_root: VBoxContainer
var _category := 0
var _changed_pending := false

const TOUCH_KINDS := ["Button", "OptionButton", "MenuButton", "CheckBox", "CheckButton", "LineEdit", "TextEdit",
	"HSlider", "VSlider", "HSpinBox", "VSpinBox", "ToggleSwitch"]


# Rule 2, as a floor rather than 30 hand-written size lines: Godot 4 has no Button minimum_height theme constant, so a
# control built inline or from a spec row can quietly end up 36-42 px tall. Once the panel is built, every interactive
# child gets the touch minimum. Panels and labels are untouched — only the listed kinds.
func _enforce_touch_floor() -> void:
	for kind in TOUCH_KINDS:
		for c in find_children("*", kind, true, false):
			var ctl := c as Control
			if ctl.custom_minimum_size.y < float(UiTheme.TOUCH_MIN):
				ctl.custom_minimum_size.y = float(UiTheme.TOUCH_MIN)
			# R7: the +/- arrows inside a spin box are Buttons too, and the row height made them legal but skinny.
			# Their hit box gets the same floor on the width; the glyph stays small — the toggle pill's pattern.
			if ctl.is_class("Button") and ctl.get_parent() != null and (ctl.get_parent().is_class("HSpinBox") or ctl.get_parent().is_class("VSpinBox")):
				if ctl.custom_minimum_size.x < float(UiTheme.TOUCH_MIN):
					ctl.custom_minimum_size.x = float(UiTheme.TOUCH_MIN)


func _ready() -> void:
	set_process(false) # _process only runs while pad navigation drives a focused SpinBox (see set_pad_navigation)
	_enforce_touch_floor.call_deferred() # after the rows exist; a deferred call lands past this function's own build
	var panel := PanelContainer.new()
	_frame = panel
	panel.add_theme_stylebox_override("panel", PanelTheme.panel_box())
	panel.theme = PanelTheme.build(PANEL_FONT)
	add_child(panel)
	# a column on the left of a wide screen, a bottom sheet on a narrow one; follows the window as it is resized (the phone is landscape-only)
	_apply_geometry()
	get_viewport().size_changed.connect(_apply_geometry)
	var root := VBoxContainer.new()
	_shell = root
	root.add_theme_constant_override("separation", UiTheme.SP_2) # R10: SP_2 minimum between rows, so a focus ring keeps clearance
	panel.add_child(root)
	# the fixed top: the rider controls, the preset, the actions and the category tabs. Only the page below them scrolls.
	var box := VBoxContainer.new()
	_top = box
	box.add_theme_constant_override("separation", UiTheme.SP_2) # R10: ring clearance (was 6, under the SP_2 floor)
	root.add_child(box)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", UiTheme.SP_2)
	box.add_child(title_row)
	var accent := ColorRect.new()
	accent.color = UiTheme.HOT
	accent.custom_minimum_size = Vector2(3, 22)
	accent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_child(accent)
	var heading := Label.new()
	heading.text = "ENGINE SETUP"
	heading.add_theme_font_override("font", UiTheme.font(UiTheme.Face.UI, 600))
	heading.add_theme_font_size_override("font_size", PANEL_FONT + 4)
	heading.add_theme_color_override("font_color", HEADING)
	title_row.add_child(heading)

	# the search box: nine tabs and a hundred rows is a lot to hunt through by eye
	_search = LineEdit.new()
	_search.placeholder_text = "Search settings…" if OS.has_feature("mobile") else "Search settings     Ctrl+F"
	_search.clear_button_enabled = true
	_search.custom_minimum_size.y = CONTROL_HEIGHT
	_search.text_changed.connect(_apply_search)
	box.add_child(_search)

	# Choose a preset before operating its ignition.
	_preset_button = OptionButton.new()
	_preset_button.focus_mode = Control.FOCUS_NONE
	_preset_button.custom_minimum_size.y = CONTROL_HEIGHT
	_populate_preset_dropdown(Presets.PRESETS)
	_preset_button.item_selected.connect(_on_preset_selected)
	box.add_child(_preset_button)

	# the engine kill switch and the starter, side by side and always in view
	var rider := HBoxContainer.new()
	rider.add_theme_constant_override("separation", 8)
	box.add_child(rider)
	# the persistent state hint: a dead ignition is invisible until it is explained. Plain MUTED caption, no flash —
	# it sits under the ignition/start row for as long as the switch is off. Created here so the first _style_kill
	# call can drive it; added to the box after the row, below the two buttons it explains.
	_ignition_hint = Label.new()
	_ignition_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ignition_hint.add_theme_color_override("font_color", UiTheme.MUTED)
	_kill_button = Button.new()
	_kill_button.toggle_mode = true
	_kill_button.focus_mode = Control.FOCUS_NONE
	_kill_button.custom_minimum_size = Vector2(0, 52)
	_kill_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kill_button.tooltip_text = "Ignition (K): RUN to start and run, OFF to cut it"
	_kill_button.toggled.connect(_on_kill_toggled)
	_style_kill(false)
	rider.add_child(_kill_button)
	var starter := Button.new()
	starter.text = "HOLD TO START"
	starter.custom_minimum_size = Vector2(0, 52)
	starter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	starter.button_down.connect(func() -> void: starter_changed.emit(true))
	starter.button_up.connect(func() -> void: starter_changed.emit(false))
	_starter_button = starter
	starter.theme_type_variation = "PrimaryButton"
	rider.add_child(starter)
	box.add_child(_ignition_hint)

	# the action bar: the dyno test runs the whole sequence by itself, the render writes the exhaust sound to a WAV file at the
	# highest simulation refresh, and Reset puts the whole bike back to the preset
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	box.add_child(actions)
	workspace_rows.append(actions)
	var dyno := Button.new()
	dyno.text = "Dyno"
	dyno.focus_mode = Control.FOCUS_NONE
	dyno.custom_minimum_size = Vector2(0, CONTROL_HEIGHT)
	dyno.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dyno.tooltip_text = "Starts the engine, runs every gear at full throttle, and plots torque and power. Press again to stop"
	_style_button(dyno)
	dyno.pressed.connect(func() -> void: dyno_pressed.emit())
	actions.add_child(dyno)
	var render_btn := Button.new()
	render_btn.text = "Render"
	render_btn.focus_mode = Control.FOCUS_NONE
	render_btn.custom_minimum_size = Vector2(0, CONTROL_HEIGHT)
	render_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	render_btn.tooltip_text = "Renders the exhaust sound offline and asks where to save the WAV file."
	_style_button(render_btn)
	render_btn.pressed.connect(func() -> void: render_pressed.emit())
	actions.add_child(render_btn)

	# views, and the builds drawer: save and load a build by name
	var views := HBoxContainer.new()
	views.add_theme_constant_override("separation", 6)
	box.add_child(views)
	workspace_rows.append(views)
	for view in CAMERA_VIEWS:
		var camera_button := Button.new()
		camera_button.text = view + " view"
		camera_button.focus_mode = Control.FOCUS_NONE
		camera_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		camera_button.pressed.connect(func() -> void: camera_requested.emit(view))
		views.add_child(camera_button)
	builds_toggle = Button.new()
	builds_toggle.text = "Builds"
	builds_toggle.toggle_mode = true
	builds_toggle.focus_mode = Control.FOCUS_NONE
	builds_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	builds_toggle.tooltip_text = "Save and load builds"
	views.add_child(builds_toggle)
	_build_parts_drawer(views, box)
	# All four actions must fit in the narrow column, including its scroll gutter.
	for action in views.get_children():
		action.add_theme_font_size_override("font_size", UiTheme.FONT_UI)
	var builds_box := VBoxContainer.new()
	builds_box.visible = false
	box.add_child(builds_box)
	builds_toggle.toggled.connect(func(on: bool) -> void:
		builds_box.visible = on
		_fit_page_area.call_deferred()) # R11: the drawer changes the fixed top's height; refit the fold
	var build_row := HBoxContainer.new()
	builds_box.add_child(build_row)
	_build_name = LineEdit.new()
	_build_name.placeholder_text = "Build name"
	_build_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	build_row.add_child(_build_name)
	var save_build := Button.new()
	save_build.text = "Save"
	save_build.theme_type_variation = "PrimaryButton"
	save_build.pressed.connect(_save_build)
	_save_button = save_build
	build_row.add_child(save_build)
	# the saved builds as rows (PanelBuilds.refresh draws them); the option button keeps the selection and the names for the code and tests
	_builds = OptionButton.new()
	_builds.visible = false
	builds_box.add_child(_builds)
	_build_list = VBoxContainer.new()
	_build_list.add_theme_constant_override("separation", UiTheme.GAP)
	builds_box.add_child(_build_list)
	_build_status = Label.new()
	_build_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build_status.theme_type_variation = "Muted"
	_build_status.add_theme_font_size_override("font_size", UiTheme.FONT_SMALL)
	builds_box.add_child(_build_status)
	_refresh_builds()

	# load the engine library from the server
	ENGINE_LIBRARY.get_instance().library_ready.connect(_on_library_ready)
	ENGINE_LIBRARY.get_instance().fetch()

	# One selector leaves more room for the current page on both desktop and touch screens.
	var section_label := Label.new()
	section_label.text = "Settings section"
	section_label.add_theme_color_override("font_color", UiTheme.MUTED)
	section_label.add_theme_font_size_override("font_size", UiTheme.FONT_SMALL)
	box.add_child(section_label)
	_category_selector = OptionButton.new()
	_category_selector.focus_mode = Control.FOCUS_NONE
	_category_selector.custom_minimum_size.y = CONTROL_HEIGHT
	for category in CATEGORIES:
		_category_selector.add_item(category)
	_category_selector.item_selected.connect(func(index: int) -> void:
		if not _search.text.is_empty():
			_search.clear()
			_apply_search("")
		_select_category(index)
		if not _header_in_scroll:
			_scroll.scroll_vertical = 0)
	box.add_child(_category_selector)

	# The scroll lives in a plain host box: the host takes the leftover height of the shell's column
	# and the scroll fills the host's rect. The box came in with the upright fold's fade (R3); the fade
	# is gone with the upright presentation (t_bd20d7e2) and the box stays, so the geometry is unchanged.
	var scroll_host := Control.new()
	scroll_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll_host = scroll_host
	root.add_child(scroll_host)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_afford_scroll(scroll, UiTheme.PLATE_BG) # R11: the grabber strip
	_scroll = scroll
	scroll_host.add_child(scroll)
	var pages_box := VBoxContainer.new()
	pages_box.add_theme_constant_override("separation", GAP)
	pages_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pages_box = pages_box
	scroll.add_child(pages_box)
	_no_results.text = "No matching settings for this vehicle."
	_no_results.add_theme_color_override("font_color", UiTheme.MUTED)
	_no_results.hide()
	pages_box.add_child(_no_results)
	var pages := VBoxContainer.new()
	pages_box.add_child(pages)
	_pages_root = pages
	# the pages, in the order of the tabs
	var engine := _page(pages, "Engine")
	var air := _page(pages, "Intake and fuel")
	var exhaust := _page(pages, "Exhaust")
	var valves := _page(pages, "Valvetrain")
	var timing_page := _page(pages, "Ignition")
	var boost := _page(pages, "Forced induction")
	var aids := _page(pages, "Rider aids")
	var legs := _page(pages, "Running gear")
	var vehicle := _page(pages, "Vehicle")
	var chassis := _page(pages, "Chassis")
	var sound := _page(pages, "Sound")
	_build_appearance(_page(pages, "Appearance"))
	# Build all schema-driven controls (spin, option, toggle) across every page.
	# Special controls (bank_angle, shared_pins, twin, custom_pin, crank,
	# firing_order, compressor_map_view) are created below this block.
	PanelSchema.set_fuel_items(FuelTank.LABELS)
	var page_by_category := {
		"Engine": engine,
		"Intake and fuel": air,
		"Exhaust": exhaust,
		"Valvetrain": valves,
		"Ignition": timing_page,
		"Forced induction": boost,
		"Rider aids": aids,
		"Running gear": legs,
		"Vehicle": vehicle,
		"Chassis": chassis,
		"Sound": sound,
	}
	# Controls the panel builds by hand below, because they need wiring the schema loop cannot express (bank angle
	# refreshes the firing order, the twin pin drives the custom pin). The schema still carries their labels and
	# preset keys for every other file, but making a second control here left a duplicate row on the page - and
	# that duplicate was the one nobody could hide.
	const HAND_BUILT := ["bank_angle", "shared_pins", "pin_sep", "twin", "custom_pin"]
	for key in PanelSchema.all_keys():
		var def: Dictionary = PanelSchema.get_def(key)
		if (def.type == "special") or key in HAND_BUILT:
			continue
		var grid: GridContainer = page_by_category[def.category]
		var control: Control
		if (def.type == "spin"):
			control = _spin(grid, def.label, def.min, def.max, def.step, def.default, def.get("allow_lesser", false))
		elif (def.type == "option"):
			var items: Array = def.items
			if key == "fuel":
				items = PanelSchema.get_fuel_items()

			control = _option(grid, def.label, items, key)
		elif (def.type == "toggle"):
			control = ToggleSwitch.new()
			for word in def.get("words", ["Off", "On"]):
				control.add_item(word)
			control.select(1 if def.get("default", false) else 0)
			control.custom_minimum_size.y = CONTROL_HEIGHT
			control.item_selected.connect(func(_i: int) -> void: _emit_changed())
			_row(grid, def.label, control)
		if def.has("tooltip"):
			control.tooltip_text = def.tooltip
		_controls[key] = control
		if key == "layout":
			_layout_label = grid.get_child(control.get_index() - 1) # rows are a label and its control, in that order
		if PanelSchema.is_visible_conditional(key):
			_visibility_conditions[key] = PanelSchema.visible_condition(key)

	# A read-only displacement row under Stroke: the size of the engine follows bore, stroke and cylinders, and nothing on screen said so.
	var cc_row_grid: GridContainer = page_by_category["Engine"]
	_displacement_value = Label.new()
	_displacement_value.add_theme_color_override("font_color", UiTheme.TEXT)
	_displacement_value.tooltip_text = "Bore and stroke and the number of cylinders set the size of the engine: bore x bore x stroke x pi / 4 x cylinders."
	var cc_label := _row(cc_row_grid, "Displacement", _displacement_value)
	var cc_at: int = (_controls["stroke"] as Control).get_index() + 1
	cc_row_grid.move_child(cc_label, cc_at)
	cc_row_grid.move_child(_displacement_value, cc_at + 1)
	_refresh_displacement()

	# ---- Engine special controls ----
	var bank := SpinBox.new()
	bank.min_value = 1.0
	bank.max_value = 180.0
	bank.allow_greater = true
	bank.step = 1.0
	bank.value = bank_angle
	bank.custom_minimum_size.y = CONTROL_HEIGHT
	bank.tooltip_text = PanelSchema.get_def("bank_angle").tooltip
	_controls["bank_angle"] = bank
	_bank_label = _row(engine, PanelSchema.get_def("bank_angle").label, bank)
	bank.value_changed.connect(func(value: float) -> void:
		bank_angle = value
		_refresh_firing_order()
		_emit_changed())

	_controls["shared_pins"] = OptionButton.new()
	for item in PanelSchema.get_def("shared_pins").items:
		_controls["shared_pins"].add_item(str(item))
	_controls["shared_pins"].tooltip_text = PanelSchema.get_def("shared_pins").tooltip
	_shared_pins_label = _row(engine, PanelSchema.get_def("shared_pins").label, _controls["shared_pins"])
	_controls["shared_pins"].item_selected.connect(func(_index: int) -> void:
		# On a V-twin the pin layout is the timing, so the preset's own firing wiring must not overrule the row.
		# A V3 or V4 keeps its wiring: its pair angles are derived from the bank either way.
		if int(_controls["cyl"].value) == 2:
			fire_deg = []
		_refresh_twin()
		_emit_changed())

	# An unshared pair leaves the angle between its two crank pins free; a shared pin fixes it to the bank angle.
	_controls["pin_sep"] = SpinBox.new()
	_controls["pin_sep"].min_value = 0.0
	_controls["pin_sep"].max_value = 360.0
	_controls["pin_sep"].allow_greater = true
	_controls["pin_sep"].allow_lesser = true
	_controls["pin_sep"].step = 1.0
	_controls["pin_sep"].value = 0.0
	_controls["pin_sep"].custom_minimum_size.y = CONTROL_HEIGHT
	_controls["pin_sep"].tooltip_text = PanelSchema.get_def("pin_sep").tooltip
	_pin_sep_label = _row(engine, PanelSchema.get_def("pin_sep").label, _controls["pin_sep"])
	_controls["pin_sep"].value_changed.connect(func(_v: float) -> void:
		fire_deg = [] # the rider is setting the phase now, not the preset
		_refresh_firing_order()
		_emit_changed())

	_controls["twin"] = OptionButton.new()
	for item in PanelSchema.get_def("twin").items:
		_controls["twin"].add_item(item)
	_controls["twin"].item_selected.connect(_on_twin_selected)
	_controls["twin"].tooltip_text = PanelSchema.get_def("twin").tooltip
	_twin_label = _row(engine, PanelSchema.get_def("twin").label, _controls["twin"])

	_controls["custom_pin"] = SpinBox.new()
	_controls["custom_pin"].min_value = 1.0
	_controls["custom_pin"].max_value = 359.0
	_controls["custom_pin"].allow_greater = true
	_controls["custom_pin"].allow_lesser = true
	_controls["custom_pin"].step = 1.0
	_controls["custom_pin"].value = 270.0
	_custom_pin_label = _row(engine, PanelSchema.get_def("custom_pin").label, _controls["custom_pin"])
	_controls["custom_pin"].value_changed.connect(func(_v: float) -> void:
		if _controls["twin"].get_item_text(_controls["twin"].selected) == "Custom":
			_on_twin_selected(_controls["twin"].selected))

	_controls["crank"] = OptionButton.new()
	_crank_label = _row(engine, PanelSchema.get_def("crank").label, _controls["crank"])
	_controls["crank"].item_selected.connect(_on_crank_selected)

	_firing_order = LineEdit.new()
	_firing_order.placeholder_text = "e.g. 1-3-4-2"
	_firing_order.tooltip_text = PanelSchema.get_def("firing_order").tooltip
	_firing_rows.append(_row(engine, PanelSchema.get_def("firing_order").label, _firing_order))
	_firing_rows.append(_firing_order)
	var apply_order := Button.new()
	apply_order.text = "Apply firing order"
	apply_order.pressed.connect(_apply_firing_order)
	_firing_rows.append(_row(engine, "", apply_order))
	_firing_rows.append(apply_order)
	_firing_message = Label.new()
	_firing_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_firing_rows.append(_row(engine, "", _firing_message))
	_firing_rows.append(_firing_message)

	_controls["cyl"].value_changed.connect(func(_v: float) -> void:
		fire_deg = []
		crossplane = false
		_refresh_twin()
		_emit_changed())
	_controls["layout"].item_selected.connect(func(_i: int) -> void: _refresh_twin())
	_refresh_twin()

	# Schema-created controls exist; apply remaining special-case setup.
	# Load a complete system before adjusting individual parts.
	var system := OptionButton.new()
	system.add_item("Custom")
	system.add_item("Bike preset")
	for id in PanelSchema.EXHAUST_LIBRARY.catalog("systems"):
		system.add_item(PanelSchema.EXHAUST_LIBRARY.catalog("systems")[id].name)
		system.set_item_metadata(system.item_count - 1, id)
	system.set_item_disabled(0, true)
	system.focus_mode = Control.FOCUS_NONE
	system.fit_to_longest_item = false
	system.clip_text = true
	_exhaust_system = system
	_row(exhaust, "Load exhaust system", system)
	system.item_selected.connect(_load_exhaust_system)
	_exhaust_fit_note = Label.new()
	_exhaust_fit_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_exhaust_fit_note.add_theme_font_size_override("font_size", UiTheme.FONT_SMALL)
	_exhaust_fit_note.add_theme_color_override("font_color", UiTheme.WARN)
	_exhaust_fit_note.hide()
	exhaust.get_parent().add_child(_exhaust_fit_note)
	for section in [["Routing", ["exhaust_route", "exhaust_outlets"]], ["Headers", ["exhaust_header_model", "header", "header_primary_mm", "collector_mm", "collector_back_mm"]],
			["Catalyst", ["catalytic_converter", "exhaust_catalyst_model", "catalyst_length_mm", "underbody_joint"]],
			["Muffler", ["muffler_style", "muffler_length_mm", "muffler_diameter_mm", "exhaust_tail_mm", "db_killer", "db_killer_mm"]]]:
		var section_title := Label.new()
		section_title.text = section[0]
		section_title.add_theme_color_override("font_color", HEADING)
		exhaust.get_parent().add_child(section_title)
		var section_grid := _grid(exhaust.get_parent())
		_exhaust_titles[section_title] = section[1]
		for key in section[1]:
			var control: Control = _controls[key]
			for node: Control in [_label_of(control), control]:
				exhaust.remove_child(node)
				section_grid.add_child(node)
	var zero_note := Label.new()
	zero_note.text = "A size left at 0 uses the stock value."
	zero_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	exhaust.get_parent().add_child(zero_note)
	_exhaust_note = zero_note
	# a muffler's size belongs to its type: the bike's own sizes go with the bike's own type, any other starts from its own
	_controls["muffler_style"].item_selected.connect(func(i: int) -> void:
		var own := str(PanelSchema.raw("muffler_style", _controls["muffler_style"].get_item_text(i))) == str(_vehicle_settings.get("muffler_style", "stock"))
		for key in ["muffler_length_mm", "muffler_diameter_mm"]:
			_set_quiet(_controls[key], float(_vehicle_settings.get(key, 0.0)) if own else 0.0))
	# these rows decide which others apply, so picking one re-reads them
	for key in ["muffler_style", "exhaust_route", "exhaust_outlets", "header", "exhaust_header_model", "exhaust_catalyst_model", "catalytic_converter", "db_killer", "stroke_type", "layout"]:
		_controls[key].item_selected.connect(func(_i: int) -> void: _refresh_categories())
	for key in EXHAUST_ROWS:
		var control: Control = _controls[key]
		if control is SpinBox:
			control.value_changed.connect(func(_value: float) -> void: system.select(0))
		else:
			control.item_selected.connect(func(_index: int) -> void:
				system.select(0)
				_refresh_categories())
	# Place the loader before the parts. The schema grid is otherwise empty.

	_build_intake_page(air)

	_controls["fuel"].select(FuelTank.KINDS.find("ron95")) # RON 95 is the default, as before the grades were added
	_controls["lambda"].tooltip_text = PanelSchema.get_def("lambda").tooltip
	var refuel := Button.new()
	refuel.text = "Refuel"
	refuel.focus_mode = Control.FOCUS_NONE
	refuel.custom_minimum_size = Vector2(0, CONTROL_HEIGHT)
	_style_button(refuel)
	refuel.pressed.connect(func() -> void: refuel_pressed.emit())
	_row(_controls["fuel"].get_parent(), "Tank", refuel)



	var timing_hint := Label.new()
	timing_hint.text = "+ advances, - retards. Past the knock limit the engine knocks."
	timing_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	timing_hint.add_theme_color_override("font_color", UiTheme.MUTED)
	timing_page.add_child(timing_hint)

	_controls["idle"].tooltip_text = PanelSchema.get_def("idle").tooltip
	_controls["power_mode"].tooltip_text = PanelSchema.get_def("power_mode").tooltip

	# Rider aids: feature label mappings.
	_feature_labels["qs_enabled"] = _label_of(_controls["qs_enabled"])
	_feature_labels["qs_sensitivity"] = _label_of(_controls["qs_sensitivity"])
	_feature_labels["qs_cut_base"] = _label_of(_controls["qs_cut_base"])
	_feature_labels["qs_blip_time"] = _label_of(_controls["qs_blip_time"])
	_feature_labels["qs_blip_throttle"] = _label_of(_controls["qs_blip_throttle"])
	_feature_labels["qs_flat_shift"] = _label_of(_controls["qs_flat_shift"])

	_controls["launch_control"].tooltip_text = PanelSchema.get_def("launch_control").tooltip
	_feature_labels["launch_control"] = _label_of(_controls["launch_control"])
	_controls["abs_enabled"].tooltip_text = PanelSchema.get_def("abs_enabled").tooltip
	_feature_labels["abs_enabled"] = _label_of(_controls["abs_enabled"])
	_controls["traction_control_enabled"].tooltip_text = PanelSchema.get_def("traction_control_enabled").tooltip
	_feature_labels["traction_control_enabled"] = _label_of(_controls["traction_control_enabled"])
	_controls["slipper_clutch"].tooltip_text = PanelSchema.get_def("slipper_clutch").tooltip

	# Keep controls for each assembly together while retaining the original controls and preset keys.
	for section in [["Frame", ["frame_style", "engine_rise", "frame_leg_tilt"]],
			["Swingarm and rear suspension", ["swingarm_style", "pivot_rise", "pivot_back", "rear_suspension"]],
			["Front suspension", ["fork_model", "rake"]]]:
		var title := Label.new()
		title.text = section[0]
		title.add_theme_color_override("font_color", HEADING)
		chassis.get_parent().add_child(title)
		var section_grid := _grid(chassis.get_parent())
		for key in section[1]:
			var control: Control = _controls[key]
			var caption := _label_of(control)
			caption.reparent(section_grid, false)
			control.reparent(section_grid, false)
	chassis.queue_free()

	# a reset on each page: just that category goes back to the preset
	for i in CATEGORIES.size():
		var page: Control = _pages_root.get_child(i)
		var reset_page := Button.new()
		reset_page.text = "Reset %s" % CATEGORIES[i].to_lower()
		reset_page.focus_mode = Control.FOCUS_NONE
		reset_page.custom_minimum_size.y = CONTROL_HEIGHT
		reset_page.tooltip_text = "Put only the %s settings back to the selected preset" % CATEGORIES[i].to_lower()
		_style_button(reset_page)
		reset_page.pressed.connect(func() -> void: _reset_category(i))
		page.add_child(reset_page)

	_warning = Label.new()
	_warning.modulate = UiTheme.WARN
	_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_warning.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warning.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			jump_to_warning())
	pages_box.add_child(_warning)
	var help := Label.new()
	# F19/F34: keyboard hints are desktop copy; a touch player only gets the pad line, and the block reads at body size
	var pad_line := "PAD: RT throttle  ·  LT clutch  ·  A brake  ·  RB up / LB down  ·  Y start  ·  X quickshifter  ·  B launch\n" \
			+ "R3 reset  ·  L3 dash / hold slow-mo  ·  D-pad aids/camera  ·  Start pause/menu  ·  Back kill\n" \
			+ "Engine setup lives in the pause menu (Start): d-pad moves, A selects, up/down changes a number, left/right walks fields."
	help.text = pad_line if OS.has_feature("mobile") else "W / ↑ throttle  ·  Shift clutch  ·  J start  ·  Space brake\nQ / E shift  ·  T traction  ·  Y ABS  ·  U quickshifter  ·  L launch\n1 / 2 camera  ·  P panel  ·  H hud  ·  M mute  ·  R reset  ·  Tab slow motion\n" + pad_line
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_font_size_override("font_size", 15)
	pages_box.add_child(help)
	# F29/F31: the page ends above the plate edge: a last row or a Reset button is never sliced by the panel bottom
	var foot := Control.new()
	foot.custom_minimum_size = Vector2(0, UiTheme.SP_3)
	pages_box.add_child(foot)

	_refresh_feature_switches()
	# A dropdown that sizes itself to its longest item is what made the panel jump between tabs: "One shared per
	# opposite pair (single-pin)" is 400 px wide, so the Engine page dragged the whole column out to 569. The text is
	# clipped instead, and a tooltip carries the full wording.
	for key in _controls:
		var option = _controls[key]
		if option is OptionButton:
			(option as OptionButton).fit_to_longest_item = false
			(option as OptionButton).clip_text = true
			(option as OptionButton).custom_minimum_size.x = 0.0
	_preset_button.fit_to_longest_item = false
	_preset_button.clip_text = true
	_preset_button.custom_minimum_size.x = 0.0
	# every control's label, so the search box can hide a whole row. One sweep covers the schema-driven rows and the
	# hand-built ones alike, and a control whose parent is not a grid (a page-level button) is simply skipped.
	for key in _controls:
		var control = _controls[key]
		if control != null and control.get_parent() is GridContainer and control.get_index() > 0:
			_row_labels[key] = control.get_parent().get_child(control.get_index() - 1)
	# A is the brake on a gamepad and Godot's default ui_accept is also A, so a control that kept the focus would be
	# pressed again every time the brake was squeezed. Buttons and option buttons therefore never take focus; text
	# fields keep it, because naming a build needs the keyboard. Engine setup (pad_navigation) flips that back on.
	_no_button_focus(self)
	# With the pad driving the panel a text field cannot be typed into: hand it to the on-screen keyboard overlay when
	# that exists. Connected here, after the fields are built, and guarded so it is a no-op before the overlay lands.
	for field in [_search, _build_name, _firing_order]:
		(field as LineEdit).focus_entered.connect(_on_text_field_focused.bind(field))
	visibility_changed.connect(_on_panel_visibility_changed)
	_fit_page_area.call_deferred() # R11: the first geometry pass ran before the rows existed; fit once they have


var _frame: PanelContainer
var _shell: VBoxContainer # the panel's own column: fixed top, then the scrolling page area
var _top: VBoxContainer # the fixed top (search, actions, tabs) while it stays outside the scroll
var _pages_box: VBoxContainer # the scroll's single child; the top folds into it when the column is short
var _header_in_scroll := false # true while the fixed top folded into the scroll content
var _fit_armed := false # one deferred retry while the first sort is still pending
var compact := false # true while the panel is the bottom sheet
# True while the pause menu drives the panel with a pad (main._open_setup): setup is paused, so A is only ui_accept
# and buttons may take focus. False while riding: there A is the brake, so buttons must never keep focus.
var pad_navigation := false
var _osk_open := false # true from opening the on-screen keyboard until its overlay leaves the tree
var _pad_step_dir := 0.0 # +1 up / -1 down while a focused SpinBox is being stepped with the d-pad
var _pad_step_timer := 0.0 # seconds until the next held repeat

const ONSCREEN_KEYBOARD_PATH := "res://scripts/ui/onscreen_keyboard.gd"
const PAD_STEP_REPEAT_DELAY := 0.35 # a tap steps once at once; holding repeats after this long
const PAD_STEP_REPEAT_EVERY := 0.06 # then this often, so Bore (0.1 mm a step) is quick to raise


# R11 (phone scroll affordance). A fresh Theme hands the vertical scrollbar no width at all: 4.7 derives
# it from the minimum size of the "scroll" track stylebox, and the theme's transparent track has no content
# margins, so every overflowing list cut its rows with no grabber in sight (same on the phone sheets). The
# strip gets its 12 px from the track margins and the pill a 44 px minimum length from the grabber margins
# (UiTheme.TOUCH_MIN halves), with the theme's own EDGE/EDGE_HI/HOT roles. The built-in scroll hint turns out to
# draw a small arrow, not a cut-edge fade (look-gate R11: the sheet still hard-sliced the Compression
# row), so the strip itself has to carry the affordance. Colours come from the tokens unchanged; this
# touches only this surface's scroll node, no theme token.
func _afford_scroll(scroll: ScrollContainer, plate: Color) -> void:
	var bar := scroll.get_v_scroll_bar()
	var track := StyleBoxFlat.new()
	track.bg_color = UiTheme.INK_2
	track.content_margin_left = 6
	track.content_margin_right = 6
	bar.add_theme_stylebox_override("scroll", track)
	var roles := {"grabber": UiTheme.SCROLL_THUMB, "grabber_highlight": UiTheme.EDGE_HI, "grabber_pressed": UiTheme.HOT}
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


# R11: on a short column (phone landscape) the fixed top eats the whole panel and the pages' scroll area
# collapses to nothing, so the setup form under the fold is unreachable. When fewer than three touch rows
# of page would stay visible, fold the top into the scroll content instead: everything reads and scrolls,
# the grabber affordance below. A tall column (a desktop window) keeps the fixed top as designed.
func _fit_page_area() -> void:
	if _top == null or _scroll == null or _shell == null or _frame == null:
		return
	if _frame.size.y <= 0.0:
		if not _fit_armed:
			_fit_armed = true
			_fit_page_area.call_deferred() # the first sort has not landed yet; one more pass once sizes are real
		return
	var avail := _frame.size.y - _top.get_combined_minimum_size().y - UiTheme.SP_2
	if _header_in_scroll:
		if avail >= 132.0:
			_pages_box.remove_child(_top)
			_shell.add_child(_top)
			_shell.move_child(_top, 0)
			_header_in_scroll = false
	elif avail < 132.0:
		_shell.remove_child(_top)
		_pages_box.add_child(_top)
		_pages_box.move_child(_top, 0)
		_header_in_scroll = true


# Places the panel for the current screen: PanelTheme.geometry picks the left column or the bottom sheet.
func _apply_geometry() -> void:
	if _frame == null or not is_inside_tree():
		return
	var screen := get_viewport().get_visible_rect().size
	var g := PanelTheme.geometry(screen, PANEL_MARGIN)
	compact = bool(g["compact"])
	# the HUD and the stats card are laid out for a wide screen: on a small one they reach under the panel, so it draws over them
	layer = 3 if compact or screen.x < PanelTheme.WIDE_SCREEN else 1
	_frame.set_anchors_preset(Control.PRESET_BOTTOM_WIDE if compact else Control.PRESET_LEFT_WIDE)
	_frame.offset_left = float(g["left"])
	_frame.offset_right = float(g["right"])
	_frame.offset_top = float(g["top"])
	_frame.offset_bottom = float(g["bottom"])
	_fit_armed = false
	_fit_page_area.call_deferred() # R11: after this size lands, fold the top into the scroll if the column is short


# Switches the panel between riding (mouse/touch, no button focus) and Engine setup (pad-driven, focusable buttons).
# On: every BaseButton can take focus and the selected tab is focused. Off: every BaseButton goes back to FOCUS_NONE
# and focus is released if it is inside the panel. Text fields and sliders keep their own focus modes either way, so
# they stay reachable with the pad too.
func set_pad_navigation(on: bool) -> void:
	pad_navigation = on
	set_process(on) # repeat d-pad up/down while a focused SpinBox is held (see _input / _process)
	_pad_step_dir = 0.0
	_pad_step_timer = 0.0
	_no_button_focus(self)
	_wire_pad_neighbors()
	if on:
		_wire_pad_neighbors.call_deferred() # after the visibility/layout changes of the frame have landed
		_grab_pad_focus()
		if not visible:
			_grab_pad_focus.call_deferred()
		return
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focused != null and (focused == self or is_ancestor_of(focused)):
		focused.release_focus()


# What a pad user should land on: the section selector, else the first visible button or search field.
# Nothing is focused while the panel is hidden; _on_panel_visibility_changed catches up when it is shown.
func _grab_pad_focus() -> void:
	if not pad_navigation or not is_inside_tree() or not visible:
		return
	var pick: Control = null
	if _category_selector != null and _category_selector.is_visible_in_tree() and not _category_selector.disabled:
		pick = _category_selector
	if pick == null:
		pick = _first_focusable(self)
	if pick == null and _search != null and _search.is_visible_in_tree():
		pick = _search
	if pick != null:
		pick.grab_focus()


func _first_focusable(node: Node) -> Control:
	if node is BaseButton:
		var button := node as BaseButton
		if button.focus_mode != Control.FOCUS_NONE and not button.disabled and button.is_visible_in_tree():
			return button
	for child in node.get_children():
		var found := _first_focusable(child)
		if found != null:
			return found
	return null


func _on_panel_visibility_changed() -> void:
	if visible and pad_navigation:
		_grab_pad_focus.call_deferred()


# Up/down on a focused SpinBox changes its value (see _input), so the usual up/down row navigation is busy while a
# number field holds the focus. Left/right then walks the visible focusable controls in reading order instead of Godot's
# geometric guess, so the pad can move from Cylinders to Bore to Stroke and back. Neighbours are only written on the
# SpinBoxes' inner LineEdits; while one is being edited, LineEdit consumes left/right for the caret before focus
# navigation sees them, so keyboard editing is unchanged.
func _wire_pad_neighbors() -> void:
	var spin_fields: Array[Control] = []
	for node in find_children("*", "SpinBox", true, false):
		var edit := (node as SpinBox).get_line_edit()
		if edit != null:
			spin_fields.append(edit)
			edit.focus_neighbor_left = NodePath()
			edit.focus_neighbor_right = NodePath()
	if not pad_navigation or not is_inside_tree():
		return
	var order: Array[Control] = []
	for node in find_children("*", "Control", true, false):
		var control := node as Control
		if control == null or control.focus_mode == Control.FOCUS_NONE or not control.is_visible_in_tree():
			continue
		if control is SpinBox or control is ScrollBar:
			continue # a SpinBox's focus lives on its inner LineEdit, listed separately below
		if control is BaseButton and (control as BaseButton).disabled:
			continue
		order.append(control)
	order.sort_custom(func(a: Control, b: Control) -> bool:
		var pa := a.global_position
		var pb := b.global_position
		if absf(pa.y - pb.y) > 4.0:
			return pa.y < pb.y
		return pa.x < pb.x)
	for i in order.size():
		var control := order[i]
		if not spin_fields.has(control):
			continue
		var prev: Control = order[i - 1] if i > 0 else null
		var next: Control = order[i + 1] if i + 1 < order.size() else null
		if prev != null:
			control.focus_neighbor_left = control.get_path_to(prev)
		if next != null:
			control.focus_neighbor_right = control.get_path_to(next)


# A SpinBox's inner LineEdit takes focus while the pad drives the panel (the SpinBox itself is FOCUS_NONE in 4.7).
func _focused_spinbox() -> SpinBox:
	if not is_inside_tree():
		return null
	var focused := get_viewport().gui_get_focus_owner()
	if focused == null or not (focused is LineEdit):
		return null
	var parent := focused.get_parent()
	if parent is SpinBox and (parent as SpinBox).get_line_edit() == focused:
		return parent as SpinBox
	return null


# D-pad up/down on a focused SpinBox changes its value: in setup mode the pad has no mouse to click the little
# arrows with, and in Godot 4.7 a SpinBox's arrows are drawn, not focusable buttons. The press is consumed here so
# focus stays on the field (otherwise up/down would move focus away before the value could change); left/right still
# move focus out of the field as usual, and holding up/down repeats in _process.
func _input(event: InputEvent) -> void:
	if not pad_navigation or not is_inside_tree() or not visible:
		return
	var up := event.is_action_pressed("ui_up")
	var down := event.is_action_pressed("ui_down")
	if not (up or down):
		return
	var spin := _focused_spinbox()
	if spin == null:
		return
	get_viewport().set_input_as_handled()
	var direction := 1.0 if up else -1.0
	if _pad_step_dir != direction:
		_pad_step_dir = direction
		_pad_step_timer = PAD_STEP_REPEAT_DELAY
		_step_spin(spin, direction)


func _process(delta: float) -> void:
	if _pad_step_dir == 0.0:
		return
	var held := Input.is_action_pressed("ui_up") if _pad_step_dir > 0.0 else Input.is_action_pressed("ui_down")
	var spin := _focused_spinbox()
	if not held or spin == null or not pad_navigation or not visible:
		_pad_step_dir = 0.0
		return
	_pad_step_timer -= delta
	if _pad_step_timer <= 0.0:
		_pad_step_timer = PAD_STEP_REPEAT_EVERY
		_step_spin(spin, _pad_step_dir)


func _step_spin(spin: SpinBox, direction: float) -> void:
	var step := spin.step if spin.step > 0.0 else 1.0
	spin.value = spin.value + direction * step # Range clamps to min/max (and honours allow_greater / allow_lesser)


# A text field with the pad driving the panel: open the on-screen keyboard overlay when it exists (scripts/ui/
# onscreen_keyboard.gd, one keyboard per field). The group check and the _osk_open guard stop a second focus_entered
# from stacking keyboards or reopening one that is closing. Before the overlay lands this is a silent no-op.
func _on_text_field_focused(field: LineEdit) -> void:
	if not pad_navigation or not is_inside_tree() or _osk_open:
		return
	if not ResourceLoader.exists(ONSCREEN_KEYBOARD_PATH):
		return
	if not get_tree().get_nodes_in_group("onscreen_keyboard").is_empty():
		return
	var keyboard = load(ONSCREEN_KEYBOARD_PATH)
	if keyboard == null or not keyboard.has_method("open"):
		return
	_osk_open = true
	keyboard.open(get_tree(), field)
	var opened := get_tree().get_nodes_in_group("onscreen_keyboard")
	if opened.is_empty():
		_osk_open = false
		return
	for node in opened:
		if not node.tree_exited.is_connected(_on_osk_closed):
			node.tree_exited.connect(_on_osk_closed)


func _on_osk_closed() -> void:
	# Wait a frame: if the overlay hands focus back to the field as it closes, that focus_entered must not reopen it.
	_finish_osk_close.call_deferred()


func _finish_osk_close() -> void:
	_osk_open = false
	if not is_inside_tree():
		return
	# Done/Cancel hands focus back to the field. Leave it out of caret-editing, so d-pad left/right keeps walking the
	# panel (Build name -> Save, for instance); up/down navigate either way.
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit and is_ancestor_of(focused):
		(focused as LineEdit).unedit()


# The single rule for button focus in the panel: FOCUS_ALL while the pad drives Engine setup, FOCUS_NONE while riding
# (A is the brake). Called by _ready and set_pad_navigation; PanelBuilds applies the same flag to rows it creates later.
func _no_button_focus(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).focus_mode = Control.FOCUS_ALL if pad_navigation else Control.FOCUS_NONE
	for child in node.get_children():
		_no_button_focus(child)



func lambda() -> float:
	return _controls["lambda"].value


const WARNING_MARK := " *"

# The bike's first problem, and the row that fixes it, so the page that owns the row can be marked and jumped to.
var _warning_key := ""


func set_warning(text: String, key: String = "") -> void:
	_warning.text = text
	_warning_key = key if key != "" else ""
	_warning.mouse_filter = Control.MOUSE_FILTER_STOP if _warning_key != "" else Control.MOUSE_FILTER_IGNORE
	_mark_warning_tab()


# Mark the section that owns the offending control.
func _mark_warning_tab() -> void:
	if _category_selector == null:
		return
	var owner_index := _category_of_key(_warning_key)
	for i in CATEGORIES.size():
		var base: String = CATEGORIES[i]
		_category_selector.set_item_text(i, base + (WARNING_MARK if i == owner_index else ""))


func _category_of_key(key: String) -> int:
	if key == "":
		return -1
	var def := PanelSchema.get_def(key)
	if def.is_empty():
		return -1
	return CATEGORIES.find(String(def.get("category", "")))


# Called when the warning line is clicked: show the page that holds the row.
func jump_to_warning() -> void:
	var index := _category_of_key(_warning_key)
	if index >= 0:
		_select_category(index)


# True when a row answers a search: by its label, or by the feature it belongs to ("quickshifter" finds the blip and cut rows too).
func _row_matches(key: String, needle: String) -> bool:
	return String(_row_labels[key].text).to_lower().contains(needle) or String(PanelSchema.CONTROLS.get(key, {}).get("search", "")).contains(needle)


const EXHAUST_ROWS := ["header", "header_primary_mm", "collector_mm", "collector_back_mm", "catalytic_converter", "catalyst_length_mm",
		"exhaust_outlets", "muffler_style", "db_killer", "db_killer_mm", "muffler_length_mm", "muffler_diameter_mm", "exhaust_tail_mm", "exhaust_route", "exhaust_header_model", "exhaust_catalyst_model", "underbody_joint"]
var _exhaust_titles := {} # section heading -> its rows
var _exhaust_note: Label
var _exhaust_system: OptionButton
var _exhaust_fit_note: Label

func show_exhaust_fit(issues: Dictionary) -> void:
	var details := PackedStringArray()
	for key in issues.keys().slice(0, 2):
		details.append(str(key).replace(" -> ", " near ").replace("tyre:", ""))
	_exhaust_fit_note.text = "" if details.is_empty() else "Possible contact · " + ", ".join(details)
	_exhaust_fit_note.visible = not details.is_empty() and _search.text.is_empty()

func _show_factory_exhaust(id: String) -> void:
	_exhaust_system.select(1)
	for i in range(2, _exhaust_system.item_count):
		if _exhaust_system.get_item_metadata(i) == id:
			_exhaust_system.select(i)
			break


func _exhaust_component(key: String) -> Dictionary:
	var option: OptionButton = _controls[key]
	return PanelSchema.EXHAUST_LIBRARY.component(key, str(option.get_item_metadata(option.selected)))


func _load_exhaust_system(choice: int) -> void:
	if choice == 0:
		return
	var values: Dictionary = _vehicle_settings
	if choice > 1:
		values = PanelSchema.EXHAUST_LIBRARY.system_values(str(_exhaust_system.get_item_metadata(choice)))
		if values.is_empty():
			_exhaust_system.select(0)
			return
	for key in EXHAUST_ROWS:
		var definition := PanelSchema.get_def(key)
		var value: Variant = values.get(definition.get("preset_key"), definition.get("default"))
		var control: Control = _controls[key]
		if control is SpinBox:
			_set_quiet(control, float(value) if value != null else 0.0)
		elif control is OptionButton:
			control.select(definition.get("default_index", 0))
			if value != null:
				_select_text(control, str(value))
		else:
			control.select(1 if bool(value) else 0)
	_refresh_categories()
	_emit_changed()



# False for an exhaust row that changes nothing on this engine.
func _offers_ninja_slip_on() -> bool:
	return _vehicle_settings.get("sport_muffler_model", "") == ExhaustLayout.NINJA_SLIP_ON \
			and _controls["layout"].get_item_metadata(_controls["layout"].selected) == "inline" \
			and int(_controls["cyl"].value) == 2 and _controls["exhaust_route"].selected == 0 \
			and _controls["exhaust_outlets"].selected != 2 and _controls["catalytic_converter"].selected == 1 \
			and _exhaust_component("exhaust_header_model").get("model", "bike") != "r1m" \
			and _exhaust_component("exhaust_catalyst_model").get("model", "auto") != "r1m" \
			and _controls["header"].get_item_metadata(_controls["header"].selected) == "stock"


func _exhaust_row_applies(key: String) -> bool:
	if _controls["stroke_type"].selected == 1:
		return false # a two-stroke wears an expansion chamber, which has no settings
	if key in ["muffler_length_mm", "muffler_diameter_mm", "exhaust_tail_mm", "db_killer", "db_killer_mm"] \
			and _controls["muffler_style"].get_item_metadata(_controls["muffler_style"].selected) == "sport" \
			and _offers_ninja_slip_on():
		return false
	var bike := str(_vehicle_settings.get("vehicle_type", "motorcycle")) != "car"
	if key in ["exhaust_header_model", "exhaust_route", "exhaust_outlets", "exhaust_catalyst_model", "underbody_joint"] and not bike:
		return false
	if key == "underbody_joint":
		return _controls["exhaust_route"].selected == 1 and _controls["catalytic_converter"].selected == 1
	if key == "exhaust_catalyst_model":
		return _controls["catalytic_converter"].selected == 1
	if key == "exhaust_outlets":
		return int(_controls["cyl"].value) >= 2
	var v: bool = _controls["layout"].get_item_text(_controls["layout"].selected) == "V"
	var cylinders := int(_controls["cyl"].value)
	var header := str(PanelSchema.raw("header", _controls["header"].get_item_text(_controls["header"].selected)))
	var fixed_headers: bool = _exhaust_component("exhaust_header_model").get("fixed_geometry", false) and _controls["exhaust_route"].selected == 0 and _controls["exhaust_outlets"].selected != 2
	if fixed_headers and key in ["header", "header_primary_mm", "collector_mm", "collector_back_mm"]:
		return false
	if key == "db_killer": # nothing to put it in without a muffler
		return str(PanelSchema.raw("muffler_style", _controls["muffler_style"].get_item_text(_controls["muffler_style"].selected))) != "none"
	if key == "db_killer_mm":
		return _controls["db_killer"].selected == 1 and _exhaust_row_applies("db_killer")
	if key == "header":
		return bike and cylinders == 4
	if key == "collector_mm": # a V twin with a muffler per cylinder never merges its pipes
		return not (bike and v and cylinders == 2 and _controls["exhaust_outlets"].selected == 2)
	if key == "catalyst_length_mm":
		return _controls["catalytic_converter"].selected == 1
	if key in ["muffler_length_mm", "muffler_diameter_mm"]:
		if _exhaust_component("muffler_style").get("fixed_geometry", false):
			return false
		# the Panigale's box under the engine is one fixed shape
		return not (bike and v and cylinders == 4 and header != "4-1" and _controls["muffler_style"].selected == 0 \
				and _controls["exhaust_route"].selected != 0)
	return true


func _build_intake_page(grid: GridContainer) -> void:
	_intake_system = OptionButton.new()
	_intake_system.add_item("Choose a setup…")
	_intake_system.set_item_disabled(0, true)
	_intake_system.fit_to_longest_item = false
	_intake_system.clip_text = true
	_intake_system.custom_minimum_size.y = CONTROL_HEIGHT
	var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string(INTAKE_CATALOG))
	if catalog is Array:
		for setup in catalog:
			_intake_system.add_item(setup.name)
			_intake_system.set_item_metadata(_intake_system.item_count - 1, setup.parts)
	_row(grid, "Load intake setup", _intake_system)
	_intake_system.item_selected.connect(_load_intake_system)
	for section in [["Air inlet", ["intake_display", "stack_length"]],
			["Airflow", ["throttle_bore_mm", "runner_length_m", "runner_bore_mm", "intake_valve_mm"]],
			["Fuel", ["fuel", "lambda"]]]:
		var title := Label.new()
		title.text = section[0]
		title.add_theme_color_override("font_color", HEADING)
		grid.get_parent().add_child(title)
		_intake_titles[title] = section[1]
		var section_grid := _grid(grid.get_parent())
		for key in section[1]:
			var control: Control = _controls[key]
			_label_of(control).reparent(section_grid)
			control.reparent(section_grid)
	_controls["intake_display"].item_selected.connect(func(_index: int) -> void: _refresh_intake_controls())


func _load_intake_system(index: int) -> void:
	var parts: Dictionary = _intake_system.get_item_metadata(index)
	for key in INTAKE_DIMENSIONS:
		var def := PanelSchema.get_def(key)
		_set_quiet(_controls[key], float(parts.get(key, _vehicle_settings.get(def.preset_key, def.default))))
	_select_text(_controls["intake_display"], parts.get("intake_display", _vehicle_settings.get("intake_display", "stock")))
	_intake_system.select(0)
	_refresh_intake_controls()
	_emit_changed()


func _intake_inlet_available(inlet: String) -> bool:
	if inlet == "stock":
		return true
	var open := EngineSpec.supports_open_inlet(
			str(_vehicle_settings.get("vehicle_type", "motorcycle")),
			"four_stroke" if _controls["stroke_type"].selected == 0 else "two_stroke",
			str(_vehicle_settings.get("induction", "injection")),
			float(_controls["boost_ratio"].value),
			bool(_vehicle_settings.get("electric_compressor", false)) or not str(_vehicle_settings.get("compressor_map_id", "")).is_empty(),
			bool(_vehicle_settings.get("mechanical_blower", false)),
			bool(_vehicle_settings.get("intake_stock_only", false)))
	return open and (inlet == "velocity_stack" or
			(inlet == "side_cleaner" and _controls["layout"].get_item_text(_controls["layout"].selected) == "V" and int(_controls["cyl"].value) == 2))


func _intake_row_applies(key: String) -> bool:
	if key == "intake_display":
		return _intake_inlet_available("velocity_stack")
	if key == "stack_length":
		return _intake_inlet_available("velocity_stack") and _controls["intake_display"].selected == 1
	if key == "throttle_bore_mm":
		return _controls["stroke_type"].selected == 0 and str(_vehicle_settings.get("induction", "injection")) == "injection"
	return _controls["stroke_type"].selected == 0


func _refresh_intake_controls() -> void:
	if _intake_system == null:
		return
	var inlet: OptionButton = _controls["intake_display"]
	if bool(_vehicle_settings.get("intake_stock_only", false)):
		_intake_system.tooltip_text = "This vehicle retains its factory housing because it supports other equipment. You can still adjust the airflow dimensions."
	else:
		_intake_system.tooltip_text = "Load a setup, then adjust individual parts below. Loading restores this vehicle’s default intake sizes."
	for index in range(1, inlet.item_count):
		inlet.set_item_disabled(index, not _intake_inlet_available(inlet.get_item_metadata(index)))
	if inlet.is_item_disabled(inlet.selected):
		inlet.select(0)
	for index in range(1, _intake_system.item_count):
		var parts: Dictionary = _intake_system.get_item_metadata(index)
		_intake_system.set_item_disabled(index, not _intake_inlet_available(parts.get("intake_display", "stock")))
	for key in ["intake_display"] + INTAKE_DIMENSIONS:
		var show_row := _intake_row_applies(key) and (_search.text.strip_edges() == "" or _row_matches(key, _search.text.strip_edges().to_lower()))
		_controls[key].visible = show_row
		_label_of(_controls[key]).visible = show_row
	for title in _intake_titles:
		title.visible = _intake_titles[title].any(_row_applies)


# False for a boost row this engine does not use: only a motor-driven compressor has a battery, and a blower geared to the crank has no
# response time.
func _row_applies(key: String) -> bool:
	var electric := bool(_vehicle_settings.get("electric_compressor", false))
	if key in CATEGORY_KEYS["Chassis"] and str(_vehicle_settings.get("vehicle_type", "motorcycle")) == "car":
		return false
	if key == "intake_display" or key in INTAKE_DIMENSIONS:
		return _intake_row_applies(key)
	if key in EXHAUST_ROWS and not _exhaust_row_applies(key):
		return false
	if key in ["compressor_battery", "compressor_power", "compressor_charge"]:
		return electric
	if key == "boost_time":
		return electric or not bool(_vehicle_settings.get("mechanical_blower", false)) or float(_vehicle_settings.get("supercharger_rated_rpm", 0.0)) <= 0.0 \
				or not ClassDB.class_has_method("IntakeNative", "has_geared_blower")
	return true


# Hides every row that does not match the text, and jumps to the first page that has a hit.
func _apply_search(raw: String) -> void:
	_no_results.hide()
	if not _header_in_scroll:
		_scroll.scroll_vertical = 0
	var needle := raw.strip_edges().to_lower()
	var searching := needle != ""
	for key in _row_labels:
		var label: Label = _row_labels[key]
		var hit := (needle == "" or _row_matches(key, needle)) and _row_applies(key)
		label.visible = hit
		var control = _controls.get(key)
		if control != null:
			control.visible = hit
	# Rows the panel builds by hand rather than from _controls - the firing-order line, its Apply button and its hint.
	# Without this a search for "ABS" left "Firing order" on screen looking like a match.
	for row in _firing_rows:
		if searching:
			row.visible = false
	# Appearance uses per-part rows outside the engine schema.
	var appearance_hit := false
	for part in _appearance_rows:
		var row: Dictionary = _appearance_rows[part]
		var hit := not searching or String(PART_APPEARANCE.PARTS[part]).to_lower().contains(needle) \
				or needle in ["color", "colour", "paint", "finish", "appearance"]
		row.label.visible = hit
		row.host.visible = hit
		appearance_hit = appearance_hit or hit
	# Page furniture: the page title and its Reset button are not searchable rows.
	for i in _pages_root.get_child_count():
		var page: Control = _pages_root.get_child(i)
		for child in page.get_children():
			if not (child is GridContainer):
				child.visible = not searching
	if not searching:
		# back to each page's own rules: a single cylinder hides Layout, a non-turbo hides Boost, and so on. Any other
		# _refresh_* function that hides rows must be called here too, or clearing the search will leave rows showing.
		_refresh_twin()
		_refresh_feature_switches()
		_exhaust_fit_note.visible = not _exhaust_fit_note.text.is_empty()
		return
	for i in CATEGORIES.size():
		if _category_has_hit(i, needle):
			if i != _category:
				_select_category(i)
			return
	if appearance_hit:
		_select_category(CATEGORIES.find("Appearance"))
		return
	_no_results.show()


func _category_has_hit(index: int, needle: String) -> bool:
	# asked of each control's own definition rather than of CATEGORY_KEYS, so a control the category lists have missed
	# can still be found: ABS was missing from the Rider aids list and "abs" matched no page at all
	for key in _row_labels:
		if not _row_matches(key, needle) or not _row_applies(key):
			continue
		var def := PanelSchema.get_def(key)
		if String(def.get("category", "")) == String(CATEGORIES[index]):
			return true
	return false


func _refresh_twin() -> void:
	var layout: OptionButton = _controls["layout"]
	var count := int(_controls["cyl"].value)
	for node in _firing_rows:
		node.visible = count > 1
	var inline := layout.get_item_text(layout.selected) == "inline"
	# A single cylinder has no bank, no crank-pin arrangement and no firing order: the layout, the bank angle, the
	# crank pins and the firing order all describe how several cylinders share one crank. For one cylinder they
	# mean nothing, so the whole group is hidden instead of shown at a value that only applies to multi-cylinder
	# engines. (They were left on screen at CBR150R's "inline 90° 360°" and read as settings that did something.)
	var single := count == 1
	if _layout_label != null:
		_layout_label.visible = not single
	layout.visible = not single
	_bank_label.visible = not single and not inline
	_controls["bank_angle"].visible = _bank_label.visible
	_shared_pins_label.visible = not single and layout.get_item_text(layout.selected) == "V" and count >= 2
	_controls["shared_pins"].visible = _shared_pins_label.visible
	# A dual-pin pair leaves the angle between its two journals free; one shared pin already fixes the interval to the
	# bank angle, so there is nothing to set.
	var v_layout := layout.get_item_text(layout.selected) == "V"
	var sep_applies: bool = count == 2 and v_layout and _controls["shared_pins"].selected == 0
	_pin_sep_label.visible = sep_applies
	_controls["pin_sep"].visible = sep_applies
	var twin_applies := count == 2 and inline
	_twin_label.visible = twin_applies
	_controls["twin"].visible = twin_applies
	_custom_pin_label.visible = twin_applies and _controls["twin"].get_item_text(_controls["twin"].selected) == "Custom"
	_controls["custom_pin"].visible = _custom_pin_label.visible
	var crank: OptionButton = _controls["crank"]
	var old := crank.get_item_text(crank.selected) if crank.selected >= 0 else ""
	var options: Array = ["Preset / current"]
	if inline and count == 3:
		options.append_array(["Even 120°", "T-plane 180°/270°/270°"])
	elif inline and count == 4:
		options.append_array(["Flat-plane", "Crossplane"])
	if crank.item_count != options.size() or (crank.item_count > 1 and crank.get_item_text(1) != options[1]):
		crank.clear()
		for option in options:
			crank.add_item(option)
		_select_text(crank, old)
	_crank_label.visible = inline and count in [3, 4]
	crank.visible = _crank_label.visible
	_refresh_firing_order()
	if pad_navigation:
		_wire_pad_neighbors.call_deferred() # the rows shown depend on the cylinder count / layout


func _current_fire_angles() -> Array:
	var count := int(_controls["cyl"].value)
	var twin: OptionButton = _controls["twin"]
	var text := twin.get_item_text(twin.selected)
	var pin: float = _controls["custom_pin"].value if text == "Custom" else float(text)
	var spec := EngineSpec.new()
	spec.cylinders = count
	spec.fire_deg = fire_deg
	spec.twin_pin_deg = pin
	spec.crossplane = crossplane
	spec.layout = _controls["layout"].get_item_text(_controls["layout"].selected)
	spec.bank_angle = _controls["bank_angle"].value
	spec.shared_v_crankpins = _controls["shared_pins"].selected == 1
	spec.crank_pin_sep_deg = _controls["pin_sep"].value
	spec.v3r_style = bool(_vehicle_settings.get("v3r_style", false))
	return Array(FiringOrders.for_spec(spec))


func _refresh_firing_order() -> void:
	var angles := _current_fire_angles()
	var ordered := []
	for i in angles.size():
		ordered.append([float(angles[i]), i + 1])
	ordered.sort_custom(func(a, b): return a[0] < b[0])
	var labels := PackedStringArray()
	for entry in ordered:
		labels.append(str(entry[1]))
	_firing_order.text = "-".join(labels)
	_firing_message.text = "Shared pairs adjust firing angles to match the bank angle." if _shared_pins_label.visible and _controls["shared_pins"].selected == 1 else "Order reassigns firing angles and crank pins to cylinders."


func _on_twin_selected(_index: int) -> void:
	var text: String = _controls["twin"].get_item_text(_controls["twin"].selected)
	var angle: float = _controls["custom_pin"].value if text == "Custom" else float(text)
	fire_deg = [0.0, angle]
	_refresh_twin()
	_emit_changed()


func _on_crank_selected(index: int) -> void:
	if index == 0:
		return
	var count := int(_controls["cyl"].value)
	crossplane = count == 4 and index == 2
	if count == 3:
		fire_deg = [0.0, 240.0, 480.0] if index == 1 else [0.0, 180.0, 450.0]
	else:
		fire_deg = Array(FiringOrders.fire_angles(4, 360.0, crossplane))
	_refresh_firing_order()
	_emit_changed()


func _apply_firing_order() -> void:
	var parts := _firing_order.text.replace(",", "-").replace(" ", "").split("-", false)
	var angles := _current_fire_angles()
	if parts.size() != angles.size():
		_firing_message.text = "Enter each cylinder number once."
		return
	var order := []
	for part in parts:
		if not part.is_valid_int() or int(part) < 1 or int(part) > angles.size() or order.has(int(part)):
			_firing_message.text = "Enter each cylinder number once."
			return
		order.append(int(part))
	angles.sort()
	for i in range(1, angles.size()):
		if is_equal_approx(float(angles[i]), float(angles[i - 1])):
			_firing_message.text = "Simultaneous firing angles cannot be reordered here."
			return
	fire_deg.resize(angles.size())
	for i in order.size():
		fire_deg[order[i] - 1] = angles[i]
	_refresh_firing_order()
	_firing_message.text = "Applied; shared crankpin geometry may adjust the order." if _shared_pins_label.visible and _controls["shared_pins"].selected == 1 else "Applied. Cylinder crank pins follow the new order."
	_emit_changed()


# Flips the kill switch, as the K key does.
func toggle_kill() -> void:
	_kill_button.button_pressed = not _kill_button.button_pressed


func _populate_preset_dropdown(library: Dictionary) -> void:
	# The dropdown is grouped by make, then by model and year, so an engine sits next to its siblings instead of
	# following the order of the ids (which put Mercedes-AMG's two cars either side of the list).
	var keys := _sorted_presets(library)
	if keys == _preset_keys:
		return
	_preset_keys = keys
	_preset_button.clear()
	_preset_ids = []
	var seen_names := {}
	for id in keys:
		var preset: Dictionary = library[id]
		var display_name := str(preset.get("display_name", id))
		if seen_names.has(display_name):
			continue
		seen_names[display_name] = true
		_preset_ids.append(id)
		_preset_button.add_item(display_name)
	_preset_button.disabled = _preset_button.get_item_count() == 0
	# Show the engine from the previous session, then the configured default; the controls stay at the spec defaults
	# until a preset is chosen or restore_last_engine() applies the one shown.
	if _preset_button.get_item_count() > 0:
		var pick := _preset_ids.find(PanelPresets.last_engine())
		if pick < 0:
			pick = _preset_ids.find(ProjectSettings.get_setting("presets/default_bike", ""))
		if pick < 0:
			pick = 0
		_preset_button.select(pick)


# Make, then display name. The make is the display name's first word, which every bundled preset leads with,
# so "Mercedes-AMG" and "Kawasaki" stay whole; a preset with no word in front of its name sorts by name alone.
static func _sorted_presets(library: Dictionary) -> Array:
	var keys := library.keys()
	keys.sort_custom(func(a, b) -> bool:
		var a_name := str(library[a].get("display_name", a))
		var b_name := str(library[b].get("display_name", b))
		var a_make := a_name.get_slice(" ", 0).to_lower()
		var b_make := b_name.get_slice(" ", 0).to_lower()
		if a_make != b_make:
			return a_make < b_make
		return a_name.to_lower() < b_name.to_lower())
	return keys


func _on_library_ready(library: Dictionary) -> void:
	_library_ready = true
	_populate_preset_dropdown(library)
	_try_restore_last_engine()


# The app calls this on start so the engine from the previous session comes back. It waits for the
# library, since the preset is applied by id.
func restore_last_engine() -> void:
	_restore_pending = true
	if not _library_ready: # the bundled library is there already; its ready signal only comes a frame later
		_on_library_ready(ENGINE_LIBRARY.get_instance().get_library())
	_try_restore_last_engine()


func _try_restore_last_engine() -> void:
	if not _restore_pending or not _library_ready:
		return
	_restore_pending = false
	PanelPresets.restore_last_engine(self)


func _on_kill_toggled(killed: bool) -> void:
	_style_kill(killed)
	kill_switch_changed.emit(killed)


# Green RUN when the engine may run, red KILLED when the ignition is cut. F34: the key hint is desktop copy only.
func _style_kill(killed: bool) -> void:
	_kill_button.text = ("IGNITION: OFF" if killed else "IGNITION: RUN") + ("" if OS.has_feature("mobile") else "  (K)")
	var fill := UiTheme.KILL_LAMP if killed else UiTheme.OK_DEEP
	PanelTheme.style_button(_kill_button, fill, fill) # the same colour pressed or not: the label says which state it is
	# the hint belongs to the state, not to an attempt: it stays up while the ignition is off and clears the moment it is not
	_ignition_hint.visible = killed
	_ignition_hint.text = "Ignition is off. " + ("" if OS.has_feature("mobile") else "Press K or ") + "tap IGNITION to turn it on."


func _feature_switch(grid: GridContainer, key: String, label_text: String, tooltip: String) -> void:
	var option := ToggleSwitch.new()
	option.add_item("Off")
	option.add_item("On")
	option.custom_minimum_size.y = CONTROL_HEIGHT
	option.tooltip_text = tooltip
	option.item_selected.connect(func(_index: int) -> void: _emit_changed())
	_controls[key] = option
	_feature_labels[key] = _row(grid, label_text, option)


func _refresh_feature_switches() -> void:
	# every aid is on every bike: the factory fit only sets its default, which the preset applies.
	for key in ["abs_enabled", "traction_control_enabled"]:
		var available: bool = ABS_AVAILABLE if key == "abs_enabled" else TRACTION_AVAILABLE
		_controls[key].visible = available # hidden, not greyed out, until the physics exists
		_feature_labels[key].visible = available
		_controls[key].disabled = not available
		if not available:
			_controls[key].select(0)

	# Quickshifter detailed controls visibility
	var qs_visible := true
	_controls["qs_enabled"].visible = qs_visible
	_controls["qs_sensitivity"].visible = qs_visible
	_controls["qs_cut_base"].visible = qs_visible
	_controls["qs_blip_time"].visible = qs_visible
	_controls["qs_blip_throttle"].visible = qs_visible
	_controls["qs_flat_shift"].visible = qs_visible
	# Also hide their labels
	if _feature_labels.has("qs_enabled"):
		_feature_labels["qs_enabled"].visible = qs_visible
	if _feature_labels.has("qs_sensitivity"):
		_feature_labels["qs_sensitivity"].visible = qs_visible
	if _feature_labels.has("qs_cut_base"):
		_feature_labels["qs_cut_base"].visible = qs_visible
	if _feature_labels.has("qs_blip_time"):
		_feature_labels["qs_blip_time"].visible = qs_visible
	if _feature_labels.has("qs_blip_throttle"):
		_feature_labels["qs_blip_throttle"].visible = qs_visible
	if _feature_labels.has("qs_flat_shift"):
		_feature_labels["qs_flat_shift"].visible = qs_visible
	_refresh_categories()


# Many controls change at once on a preset or a drag. Listeners get one changed per frame, not one per control.
func _emit_changed() -> void:
	if _changed_pending:
		return
	_changed_pending = true
	_flush_changed.call_deferred()


# The engine's size in cc from the three controls that set it.
func _refresh_displacement() -> void:
	if _displacement_value != null:
		_displacement_value.text = "%.0f cc" % Units.displacement_cc(float((_controls["bore"] as SpinBox).value), float((_controls["stroke"] as SpinBox).value), int((_controls["cyl"] as SpinBox).value))


func _flush_changed() -> void:
	_changed_pending = false
	_refresh_displacement()
	_refresh_intake_controls()
	_refresh_changed_marks()
	changed.emit()


# Show one category's page and synchronize the selector, including search jumps.
func _select_category(index: int) -> void:
	var previous := _category
	_category = index
	if _pages_root != null:
		_show_section(_pages_root, index)
	if _category_selector != null and index < _category_selector.item_count:
		_category_selector.select(index)
	if previous != index:
		section_changed.emit()
	if pad_navigation:
		_wire_pad_neighbors.call_deferred()


# Forced induction shows for a bike with a compressor or a turbo; Rider aids for a bike with a quickshifter, launch control or a
# slipper clutch. Other bikes do not see an empty page.
func _refresh_categories() -> void:
	if _category_selector == null or _category_selector.item_count < CATEGORIES.size():
		return
	_refresh_intake_controls()
	var boosted := float(_vehicle_settings.get("max_boost_ratio", 1.0)) > 1.0 or bool(_vehicle_settings.get("electric_compressor", false)) or str(_vehicle_settings.get("compressor_map_id", "")) != ""
	_category_selector.set_item_disabled(5, not boosted)
	var chassis_index := CATEGORIES.find("Chassis")
	var car := str(_vehicle_settings.get("vehicle_type", "motorcycle")) == "car"
	_category_selector.set_item_disabled(chassis_index, car)
	if car and _category == chassis_index:
		_select_category(CATEGORIES.find("Vehicle"))
	for key in ["compressor_battery", "compressor_power", "compressor_charge", "boost_time"] + EXHAUST_ROWS:
		if _search.text.strip_edges() == "" or not _row_applies(key): # a search has its own rows showing
			_controls[key].visible = _row_applies(key)
			_label_of(_controls[key]).visible = _row_applies(key)
	var muffler_options: OptionButton = _controls["muffler_style"]
	for index in muffler_options.item_count:
		if muffler_options.get_item_metadata(index) == "sport":
			muffler_options.set_item_text(index, PanelSchema.NINJA_SLIP_ON_LABEL if _offers_ninja_slip_on() \
					else PanelSchema.display("muffler_style", "sport"))
			break
	# the Panigale's box is for bikes that are not a V; the Panigale carries it as "Under the engine"
	var layout_box: OptionButton = _controls["layout"]
	(_controls["exhaust_route"] as OptionButton).set_item_disabled(2, layout_box.get_item_text(layout_box.selected) == "V")
	# a V twin with a pipe and silencer per cylinder has no room for them under the engine
	(_controls["exhaust_route"] as OptionButton).set_item_disabled(1, layout_box.get_item_text(layout_box.selected) == "V" \
			and int(_controls["cyl"].value) == 2 and _controls["exhaust_outlets"].selected == 2)
	if (_controls["exhaust_route"] as OptionButton).is_item_disabled(_controls["exhaust_route"].selected):
		_controls["exhaust_route"].select(0) # a saved build may still hold the greyed-out choice
	for title in _exhaust_titles:
		title.visible = _exhaust_titles[title].any(_row_applies)
	_exhaust_system.visible = _controls["stroke_type"].selected != 1 and str(_vehicle_settings.get("vehicle_type", "motorcycle")) != "car"
	_label_of(_exhaust_system).visible = _exhaust_system.visible
	if _controls["stroke_type"].selected == 1:
		_exhaust_note.text = "This two-stroke uses tuned expansion chambers."
	else:
		var stock_modules: bool = _exhaust_component("exhaust_header_model").get("single_side", false) or _exhaust_component("exhaust_catalyst_model").get("single_side", false)
		var custom_route: bool = _controls["exhaust_route"].selected != 0 or _controls["exhaust_outlets"].selected == 2
		_exhaust_note.text = "This routing uses the bike’s headers and catalyst. You can still swap the muffler." if stock_modules and custom_route \
				else "A size of 0 uses the selected part’s standard size. Underbelly fit depends on space ahead of the rear tyre."
	_category_selector.set_item_disabled(6, false) # every bike can use the aids
	if _category == 5 and not boosted:
		_select_category(0)
	if pad_navigation:
		_wire_pad_neighbors.call_deferred() # rows came and went: refresh the SpinBox left/right neighbours


# The control values as the preset set them; a row whose value differs from this is marked changed (a hot square before its label).
var _baseline := {}


func _set_baseline() -> void:
	_baseline = _snapshot().controls
	_refresh_changed_marks()


# True when a Sound control differs from what the preset (and any saved tuning) put there. Only then is there anything to save: a "changed" signal
# also fires while the panel is being built or a preset is loading, and saving those values would record the defaults as tuning.
func sound_changed() -> bool:
	if _baseline.is_empty():
		return false
	for key in SoundTuning.KEYS:
		var c = _controls.get(key)
		var now: Variant = c.value if c is SpinBox else (c.selected if c is OptionButton else null)
		if now != null and _baseline.has(key) and not is_equal_approx(float(now), float(_baseline[key])):
			return true
	return false


func _refresh_changed_marks() -> void:
	for key in _controls:
		var c = _controls[key]
		var label := _label_of(c) if c.get_parent() is GridContainer else null
		if label == null or not _baseline.has(key):
			continue
		var now: Variant = c.value if c is SpinBox else (c.selected if c is OptionButton or c is ToggleSwitch else null)
		var is_changed: bool = now != null and not is_equal_approx(float(now), float(_baseline[key]))
		if label.has_meta("changed") and label.get_meta("changed") == is_changed:
			continue
		label.set_meta("changed", is_changed)
		label.add_theme_color_override("font_color", UiTheme.TEXT if is_changed else UiTheme.MUTED)
		label.queue_redraw()


# What each control holds, and the preset-set values that are not on screen.
func _snapshot() -> Dictionary:
	var snap := {"controls": {"appearance": appearance.duplicate(true), "appearance_variant": appearance_variant}, "vars": {}}
	for key in _controls:
		var c = _controls[key]
		if c is SpinBox:
			snap.controls[key] = c.value
		elif c is OptionButton or c is ToggleSwitch:
			snap.controls[key] = c.selected
	for property_name in PLAIN_VARS:
		var v = get(property_name)
		snap.vars[property_name] = v.duplicate() if v is Array else v
	return snap


# Puts back everything in the snapshot except the skipped controls, without firing their change signals.
func _restore(snap: Dictionary, skip: Array, restore_vars: bool) -> void:
	for key in snap.controls:
		if key == "appearance_variant":
			select_appearance_variant(snap.controls[key])
			continue
		if key == "appearance":
			set_appearance(snap.controls[key])
			continue
		if key in skip:
			continue
		var c = _controls[key]
		if c is SpinBox:
			c.set_block_signals(true)
			c.value = snap.controls[key]
			c.set_block_signals(false)
		elif c is OptionButton or c is ToggleSwitch:
			c.select(snap.controls[key])
	if restore_vars:
		for property_name in snap.vars:
			var v = snap.vars[property_name]
			set(property_name, v.duplicate() if v is Array else v)


# True when the engine on screen has been changed since the preset was loaded and has not been saved or loaded as a build since: leaving now would lose it.
func has_unsaved_edits() -> bool:
	var now: Dictionary = _snapshot().controls
	return now != _baseline and now != _saved_controls


# The panel's plate on screen, for the tutorial to keep its card and outline clear of and inside it.
func screen_rect() -> Rect2:
	return _frame.get_global_rect()


# Resets one category to the preset: the whole preset is applied, then every other category is put back as it was.
func _reset_category(index: int) -> void:
	if CATEGORIES[index] == "Appearance":
		select_appearance_variant(str(_factory_colors.get("default", "")))
		set_appearance({})
		appearance_changed.emit()
		return
	var keys: Array = CATEGORY_KEYS[CATEGORIES[index]]
	var snap := _snapshot()
	_on_preset_selected(_preset_button.selected)
	_restore(snap, keys, index != 0) # the Engine page owns the preset's firing and bank values; the others keep theirs
	_refresh_feature_switches()
	_emit_changed()


func _build_appearance(grid: GridContainer) -> void:
	_factory_picker = OptionButton.new()
	_factory_picker.fit_to_longest_item = false
	_factory_picker.clip_text = true
	_factory_picker.custom_minimum_size.y = CONTROL_HEIGHT
	_factory_picker.tooltip_text = "Load a documented factory color scheme"
	_row(grid, "Factory colors", _factory_picker)
	_factory_picker.item_selected.connect(func(index: int) -> void:
		select_appearance_variant(str(_factory_picker.get_item_metadata(index)))
		set_appearance({})
		appearance_changed.emit())
	for part in PART_APPEARANCE.PARTS:
		var group := HBoxContainer.new()
		group.add_theme_constant_override("separation", UiTheme.SP_2)
		var picker := ColorPickerButton.new()
		picker.edit_alpha = false
		picker.color = Color.WHITE
		picker.custom_minimum_size = Vector2(48, CONTROL_HEIGHT)
		picker.tooltip_text = "Choose a custom color"
		group.add_child(picker)
		var finish := OptionButton.new()
		finish.fit_to_longest_item = false
		finish.clip_text = true
		finish.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		finish.custom_minimum_size = Vector2(96, CONTROL_HEIGHT)
		finish.tooltip_text = "Factory material or a custom surface finish"
		for id in PART_APPEARANCE.FINISHES:
			finish.add_item(PART_APPEARANCE.FINISHES[id][0])
			finish.set_item_metadata(finish.item_count - 1, id)
		group.add_child(finish)
		var reset := Button.new()
		reset.text = "Reset"
		reset.custom_minimum_size = Vector2(52, CONTROL_HEIGHT)
		reset.tooltip_text = "Restore this part's factory color and finish"
		reset.disabled = true
		group.add_child(reset)
		var label := _row(grid, PART_APPEARANCE.PARTS[part], group)
		_appearance_rows[part] = {"picker": picker, "finish": finish, "reset": reset, "label": label, "host": group}
		picker.color_changed.connect(func(color: Color) -> void: _change_appearance(part, "color", color))
		finish.item_selected.connect(func(i: int) -> void: _change_appearance(part, "finish", finish.get_item_metadata(i)))
		reset.pressed.connect(func() -> void:
			appearance.erase(part)
			_sync_appearance_row(part)
			appearance_changed.emit())


func _change_appearance(part: String, key: String, value: Variant) -> void:
	var settings: Dictionary = appearance.get(part, {})
	if key == "finish" and value == "factory":
		settings.erase(key)
	else:
		settings[key] = value
	if settings.is_empty():
		appearance.erase(part)
	else:
		appearance[part] = settings
	_sync_appearance_row(part)
	appearance_changed.emit()


func load_factory_colors(vehicle_id: String) -> void:
	_factory_colors = PART_APPEARANCE.factory_colors(vehicle_id)
	appearance_variant = ""
	_factory_picker.clear()
	var schemes: Dictionary = _factory_colors.get("variants", {})
	for id in schemes:
		_factory_picker.add_item(schemes[id].name)
		_factory_picker.set_item_metadata(_factory_picker.item_count - 1, id)
	if schemes.is_empty():
		_factory_picker.add_item("Original model colors")
		_factory_picker.set_item_metadata(0, "")
	_factory_picker.disabled = schemes.is_empty()
	select_appearance_variant(str(_factory_colors.get("default", "")))


func select_appearance_variant(id: String) -> void:
	for index in _factory_picker.item_count:
		if _factory_picker.get_item_metadata(index) == id:
			_factory_picker.select(index)
			appearance_variant = id
			for part in _appearance_rows:
				_sync_appearance_row(part)
			return


func _factory_settings() -> Dictionary:
	var variants: Dictionary = _factory_colors.get("variants", {})
	return variants.get(appearance_variant, {}).get("parts", {})


func applied_appearance() -> Dictionary:
	var result := _factory_settings().duplicate(true)
	for part in appearance:
		var settings: Dictionary = result.get(part, {})
		result[part] = settings.merged(appearance[part], true)
		if appearance[part].has("color"):
			result[part].erase("accents")
	return result


func set_appearance(values: Dictionary) -> void:
	appearance.clear()
	for part in PART_APPEARANCE.PARTS:
		var candidate: Variant = values.get(part, {})
		if candidate is Dictionary:
			var settings := {}
			var color: Variant = candidate.get("color")
			if color is Color:
				settings["color"] = color
			var finish := str(candidate.get("finish", "factory"))
			if finish != "factory" and PART_APPEARANCE.FINISHES.has(finish):
				settings["finish"] = finish
			if not settings.is_empty():
				appearance[part] = settings
		_sync_appearance_row(part)


func _sync_appearance_row(part: String) -> void:
	var row: Dictionary = _appearance_rows[part]
	var settings: Dictionary = appearance.get(part, {})
	var finish := str(settings.get("finish", "factory"))
	row.finish.select(PART_APPEARANCE.FINISHES.keys().find(finish))
	var available := _appearance_samples.has(part)
	row.picker.disabled = not available
	row.finish.disabled = not available
	var factory: Color = _factory_settings().get(part, {}).get("color", _appearance_samples.get(part, UiTheme.INK_3))
	factory.a = 1.0
	var swatch: Color = PART_APPEARANCE.FINISHES[finish][3] if finish in ["polished","brushed"] else factory
	row.picker.color = settings.get("color", swatch)
	row.picker.tooltip_text = "Custom color" if settings.has("color") else "Choose a color. This part currently uses its finish color."
	row.reset.disabled = settings.is_empty()

func set_appearance_samples(samples: Dictionary) -> void:
	if _appearance_samples == samples:
		return
	_appearance_samples = samples
	for part in _appearance_rows:
		_sync_appearance_row(part)


# One section: a column that holds its own grid. The first one is shown; the dropdown switches the others in.
func _page(host: Control, title: String) -> GridContainer:
	var page := VBoxContainer.new()
	page.name = title
	page.visible = host.get_child_count() == 0
	page.add_theme_constant_override("separation", GAP)
	host.add_child(page)
	var title_label := Label.new()
	title_label.text = title
	title_label.add_theme_color_override("font_color", HEADING)
	title_label.theme_type_variation = "Heading"
	title_label.add_theme_font_size_override("font_size", PANEL_FONT + 3)
	page.add_child(title_label)
	page.add_child(HSeparator.new()) # a hairline under the section title
	return _grid(page)


func _show_section(pages: Control, index: int) -> void:
	for i in pages.get_child_count():
		pages.get_child(i).visible = i == index


func _grid(box: Control) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	box.add_child(grid)
	return grid


# The label _spin/_option already added in front of a control (they add it through _row).
func _label_of(control: Control) -> Label:
	return control.get_parent().get_child(control.get_index() - 1) as Label


# One row: the label on the left, its control filling the right.
func _row(grid: GridContainer, text: String, control: Control) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = LABEL_WIDTH # same width in every section, so the values line up
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART # a long label wraps onto a second line instead of widening the panel
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", UiTheme.MUTED) # a row label is secondary to its value
	var indent := StyleBoxEmpty.new()
	indent.content_margin_left = 12.0 # room for the changed mark
	label.add_theme_stylebox_override("normal", indent)
	label.draw.connect(func() -> void:
		if label.get_meta("changed", false):
			label.draw_rect(Rect2(0.0, label.size.y * 0.5 - 3.0, 6.0, 6.0), UiTheme.HOT))
	grid.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(control)
	return label


func _spin(grid: GridContainer, label: String, lo: float, hi: float, step: float, value: float, allow_lesser := false) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.allow_greater = true
	s.allow_lesser = allow_lesser
	s.step = step
	s.value = value
	s.custom_minimum_size.y = CONTROL_HEIGHT
	s.value_changed.connect(func(_v: float) -> void: _emit_changed())
	_row(grid, label, s)
	return s


# An on/off switch in a row, for the Off/On settings. A tap emits changed, like the other controls.
func _toggle(grid: GridContainer, label: String) -> ToggleSwitch:
	var toggle := ToggleSwitch.new()
	toggle.add_item("Off")
	toggle.add_item("On")
	toggle.custom_minimum_size.y = CONTROL_HEIGHT
	toggle.item_selected.connect(func(_i: int) -> void: _emit_changed())
	_row(grid, label, toggle)
	return toggle


func _option(grid: GridContainer, label: String, items: Array, key := "") -> OptionButton:
	var o := OptionButton.new()
	for item in items:
		o.add_item(PanelSchema.display(key, str(item)))
		o.set_item_metadata(o.item_count - 1, str(item))
	o.custom_minimum_size.y = CONTROL_HEIGHT
	o.item_selected.connect(func(_i: int) -> void: _emit_changed())
	_row(grid, label, o)
	return o


# Buttons are tall and wide enough to hit with a thumb on a phone.
func _button(text: String, parent: Control) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, CONTROL_HEIGHT + 12)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(b)
	parent.add_child(b)
	return b


# The Parts drawer: what of the bike is drawn. Choices stay across engine changes, not across restarts.
func _build_parts_drawer(views: HBoxContainer, box: VBoxContainer) -> void:
	var toggle := _drawer_button("Parts", true)
	parts_toggle = toggle
	toggle.tooltip_text = "Show or hide parts of the bike"
	views.add_child(toggle)
	var drawer := VBoxContainer.new()
	drawer.name = "PartsDrawer"
	drawer.visible = false
	box.add_child(drawer)
	toggle.toggled.connect(func(on: bool) -> void:
		drawer.visible = on
		_fit_page_area.call_deferred())
	var quick := HBoxContainer.new()
	drawer.add_child(quick)
	for view in [["All", PartsFilter.GROUPS.keys()], ["Engine only", ["engine", "exhaust"]],
			["No bodywork", ["engine", "exhaust", "frame", "wheels", "suspension", "controls", "driveline"]]]:
		var button := _drawer_button(view[0], false)
		button.pressed.connect(func() -> void: _show_parts(view[1]))
		quick.add_child(button)
	var grid := GridContainer.new()
	grid.columns = 2
	drawer.add_child(grid)
	for group: String in PartsFilter.GROUPS:
		var button := _drawer_check(PartsFilter.GROUPS[group])
		button.button_pressed = true
		button.toggled.connect(func(shown: bool) -> void:
			if shown:
				hidden_parts.erase(group)
			else:
				hidden_parts[group] = true
			parts_changed.emit())
		grid.add_child(button)
		_part_buttons[group] = button
	var covers := _drawer_check("See inside engine")
	covers.button_pressed = true
	covers.toggled.connect(func(transparent: bool) -> void: engine_cover_changed.emit(not transparent))
	drawer.add_child(covers)


func _drawer_button(text: String, toggles: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.toggle_mode = toggles
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = CONTROL_HEIGHT
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


# a tick box: on and off have to be told apart at a glance, which two button shades could not
func _drawer_check(text: String) -> CheckBox:
	var box := CheckBox.new()
	box.text = text
	box.focus_mode = Control.FOCUS_NONE
	box.custom_minimum_size.y = CONTROL_HEIGHT
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return box


func _show_parts(groups: Array) -> void:
	for group: String in _part_buttons:
		_part_buttons[group].button_pressed = group in groups # each toggle reports its own change


func _style_button(b: Button) -> void:
	PanelTheme.style_button(b) # lit (accent) while held, or while a toggle is on



# Sets a SpinBox without firing value_changed, so a preset causes one rebuild, not one per field.
func _set_quiet(box: SpinBox, value: float) -> void:
	box.set_block_signals(true)
	box.value = value
	box.set_block_signals(false)


func _select_text(option, text: String) -> void:
	for i in option.item_count:
		# F33: presets speak the stored value; an option may show a player word instead. Match both.
		if option.get_item_metadata(i) == text or option.get_item_text(i) == text or PanelSchema.raw_of_display(option.get_item_text(i)) == text:
			option.select(i)


func _refresh_builds(selected := "") -> void:
	PanelBuilds.refresh(self, selected)


func _save_build() -> void:
	PanelBuilds.save_build(self)


# Asks before a saved build is replaced; the replace happens only on confirm.
func _confirm_overwrite(build_name: String) -> void:
	if _overwrite_dialog == null:
		_overwrite_dialog = ConfirmationDialog.new()
		_overwrite_dialog.theme = UiTheme.build()
		_overwrite_dialog.ok_button_text = "Replace"
		_overwrite_dialog.confirmed.connect(func() -> void: PanelBuilds.write_build(self, _pending_build))
		add_child(_overwrite_dialog)
	_pending_build = build_name
	_overwrite_dialog.dialog_text = "Replace the saved build \"%s\"?" % build_name
	_overwrite_dialog.popup_centered()


func _rename_build() -> void:
	PanelBuilds.rename_build(self)


func _delete_build() -> void:
	PanelBuilds.confirm_delete(self)


# Asks before a saved build is deleted; it goes only on confirm.
func _confirm_delete(build_name: String) -> void:
	if _delete_dialog == null:
		_delete_dialog = ConfirmationDialog.new()
		_delete_dialog.theme = UiTheme.build()
		_delete_dialog.ok_button_text = "Delete"
		_delete_dialog.confirmed.connect(func() -> void: PanelBuilds.delete_build(self, _pending_delete))
		add_child(_delete_dialog)
	_pending_delete = build_name
	_delete_dialog.dialog_text = "Delete the saved build \"%s\"? This cannot be undone." % build_name
	_delete_dialog.popup_centered()


func _load_build() -> void:
	PanelBuilds.load_build(self)


func apply_to(spec: EngineSpec) -> void:
	PanelSpec.apply(self, spec)


# The camera views this panel offers, in the order it builds their buttons. Exposed so a key or the pad can cycle them
# without a second list drifting out of step with the buttons.
func camera_views() -> Array:
	return CAMERA_VIEWS


# Flips one of the panel's on/off switches from a key or the pad and returns what to announce, or "" when this bike has
# no such control. The switch is the same object the page shows, so the panel and the keyboard can never disagree. It
# deliberately does not emit the panel's changed signal: that path rebuilds the 3D engine, which is far too much work for
# a switch, so the caller applies the values instead.
func toggle_aid(key: String) -> String:
	var control = _controls.get(key, null)
	if control == null or not (control is ToggleSwitch):
		return ""
	var def = PanelSchema.get_def(key)
	var label: String = String(def.get("label", key)) if def != null else key
	if control.disabled:
		return "%s: NOT FITTED TO THIS ENGINE" % label.to_upper()
	control.select(0 if control.selected == 1 else 1)
	return "%s: %s" % [label.to_upper(), "ON" if control.selected == 1 else "OFF"]


func _on_preset_selected(index: int) -> void:
	PanelPresets.select_preset(self, index)
