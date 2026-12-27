class_name PanelBuilds
extends RefCounted

const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")

# PanelBuilds: panel_builds.gd, moved out of ControlPanel. Each function takes the panel first and works on its members.

static func refresh(panel: ControlPanel, selected := "") -> void:
	var config := ConfigFile.new()
	config.load(panel.builds_path)
	panel._builds.clear()
	var names := config.get_sections()
	names.sort()
	for build_name in names:
		panel._builds.add_item(build_name)
	if not selected.is_empty() and names.has(selected):
		panel._builds.select(names.find(selected))
	panel._builds.disabled = names.is_empty()
	_rows(panel, config, names)


# The list under the name field: a card per saved build (initials, name, the bike it came from) with Load, Rename and Delete. Each button selects its
# build in the option button first, so the load, rename and delete code is the same code, whichever way it is reached.
static func _rows(panel: ControlPanel, config: ConfigFile, names: Array) -> void:
	for child in panel._build_list.get_children():
		child.queue_free()
	for i in names.size():
		var build_name: String = names[i]
		var row := PanelContainer.new()
		row.theme_type_variation = "CardBox"
		if panel._builds.selected == i:
			var sel := UiTheme.box(UiTheme.INK_2, UiTheme.R_CARD, 12, 10, UiTheme.HOT)
			row.add_theme_stylebox_override("panel", sel)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		row.add_child(line)
		var thumb := Label.new()
		thumb.text = build_name.substr(0, 2).to_upper()
		thumb.custom_minimum_size = Vector2(44, 34)
		thumb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		thumb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		thumb.add_theme_font_override("font", UiTheme.font(UiTheme.Face.NUM, 600))
		var chosen: bool = panel._builds.selected == i
		thumb.add_theme_color_override("font_color", UiTheme.HOT_INK if chosen else UiTheme.MUTED)
		thumb.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.HOT if chosen else UiTheme.INK_4, UiTheme.R_CTL, 0, 0))
		line.add_child(thumb)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_constant_override("separation", 0)
		line.add_child(text)
		var title := Label.new()
		title.text = build_name
		title.clip_text = true
		title.add_theme_font_override("font", UiTheme.font(UiTheme.Face.UI, 600))
		text.add_child(title)
		var sub := Label.new()
		sub.text = str(config.get_value(build_name, "preset_id", "")).replace("_", " ")
		sub.theme_type_variation = "Muted"
		sub.clip_text = true
		sub.add_theme_font_size_override("font_size", UiTheme.FONT_SMALL - 1)
		text.add_child(sub)
		for action in [["Load", "_load_build", ""], ["Rename", "_rename_build", ""], ["Delete", "_delete_build", "DangerButton"]]:
			var b := Button.new()
			b.text = action[0]
			# Created after _ready, so the panel's own focus sweep never sees them: follow pad_navigation here.
			b.focus_mode = Control.FOCUS_ALL if panel.pad_navigation else Control.FOCUS_NONE
			b.theme_type_variation = action[2]
			b.pressed.connect(func() -> void:
				panel._builds.select(i)
				panel.call(action[1]))
			line.add_child(b)
		panel._build_list.add_child(row)


# Saves the bike on screen under the typed name. A name that is already saved asks first, and is replaced only on yes.
static func save_build(panel: ControlPanel) -> void:
	var build_name := panel._build_name.text.strip_edges()
	if build_name.is_empty() or build_name.contains("]") or build_name.contains("[") or build_name.contains("\n"):
		panel._build_status.text = "Enter a build name without brackets."
		return
	var config := ConfigFile.new()
	config.load(panel.builds_path)
	if config.has_section(build_name):
		panel._confirm_overwrite(build_name)
		return
	write_build(panel, build_name)


# Renames the selected build to the name typed above. Refuses a name that is already saved, so nothing is lost.
static func rename_build(panel: ControlPanel) -> void:
	if panel._builds.selected < 0:
		panel._build_status.text = "Select a build to rename."
		return
	var old_name := panel._builds.get_item_text(panel._builds.selected)
	var new_name := panel._build_name.text.strip_edges()
	if new_name.is_empty() or new_name.contains("]") or new_name.contains("[") or new_name.contains("\n"):
		panel._build_status.text = "Enter a build name without brackets."
		return
	var config := ConfigFile.new()
	config.load(panel.builds_path)
	if new_name == old_name:
		return
	if config.has_section(new_name):
		panel._build_status.text = "A build named %s already exists." % new_name
		return
	for key in config.get_section_keys(old_name):
		config.set_value(new_name, key, config.get_value(old_name, key))
	config.erase_section(old_name)
	var err := config.save(panel.builds_path)
	panel._build_status.text = "Renamed to " + new_name if err == OK else "Could not rename build (error %d)." % err
	if err == OK:
		panel._refresh_builds(new_name)


# Asks before a build is deleted; the delete happens only on confirm.
static func confirm_delete(panel: ControlPanel) -> void:
	if panel._builds.selected < 0:
		panel._build_status.text = "Select a build to delete."
		return
	panel._confirm_delete(panel._builds.get_item_text(panel._builds.selected))


static func delete_build(panel: ControlPanel, build_name: String) -> void:
	var config := ConfigFile.new()
	config.load(panel.builds_path)
	config.erase_section(build_name)
	var err := config.save(panel.builds_path)
	panel._build_status.text = "Deleted: " + build_name if err == OK else "Could not delete build (error %d)." % err
	if err == OK:
		panel._refresh_builds()


static func write_build(panel: ControlPanel, build_name: String) -> void:
	var values := {}
	if values.has("r1_exhaust") and not values.has("exhaust_header_model"):
		values["exhaust_header_model"] = "r1m" if bool(values["r1_exhaust"]) else "bike"
	panel._exhaust_system.select(0)
	for key in PanelSchema.all_keys():
		var def: Dictionary = PanelSchema.get_def(key)
		if (def.type == "special"):
			continue
		var control: Control = panel._controls[key]
		if (def.type == "spin"):
			values[key] = (control as SpinBox).value
		elif (def.type == "option"):
			var option: OptionButton = control as OptionButton
			values[key] = PanelSchema.raw(key, option.get_item_text(option.selected))
		elif (def.type == "toggle"):
			values[key] = (control as ToggleSwitch).selected
	var config := ConfigFile.new()
	config.load(panel.builds_path)
	config.set_value(build_name, "controls", values)
	config.set_value(build_name, "appearance", panel.appearance)
	config.set_value(build_name, "appearance_variant", panel.appearance_variant)
	config.set_value(build_name, "preset_data", panel._vehicle_settings)
	config.set_value(build_name, "preset_id", panel._preset_ids[panel._preset_button.selected] if panel._preset_button.selected >= 0 else "")
	for key in ["compression_ratio", "crossplane", "fire_deg", "bank_angle", "vehicle_kg", "primary_ratio", "exhaust_valve_mm", "intake_seat_mm", "exhaust_seat_mm", "wall_heat_scale", "valve_cd", "final_drive", "gear_ratios"]:
		config.set_value(build_name, key, panel.get(key))
	var err := config.save(panel.builds_path)
	panel._build_status.text = "Saved: " + build_name if err == OK else "Could not save build (error %d)." % err
	if err == OK:
		panel._saved_controls = panel._snapshot().controls
		panel._refresh_builds(build_name)


static func load_build(panel: ControlPanel) -> void:
	if panel._builds.selected < 0:
		return
	var build_name := panel._builds.get_item_text(panel._builds.selected)
	var config := ConfigFile.new()
	if config.load(panel.builds_path) != OK:
		panel._build_status.text = "Could not load builds."
		return
	var values: Variant = config.get_value(build_name, "controls", {})
	var preset_data: Variant = config.get_value(build_name, "preset_data", {})
	if not values is Dictionary or not preset_data is Dictionary:
		panel._build_status.text = "Build data is invalid."
		return
	# Reset from the saved bike before restoring overrides, not the bike currently
	# on screen. Older saves may omit newer controls and capability declarations.
	var saved_id := str(config.get_value(build_name, "preset_id", ""))
	var saved_index := panel._preset_ids.find(saved_id)
	if saved_index >= 0:
		panel._on_preset_selected(saved_index)
	var preset_reference: Dictionary = ControlPanel.ENGINE_LIBRARY.get_instance().get_library().get(saved_id, {})
	panel._vehicle_settings = preset_data.duplicate(true)
	for key in ["intake_stock_only", "throttle_bore_mm", "throttle_count", "individual_throttles", "throttle_body_length_mm", "runner_bore_mm", "rider_kg", "vehicle_mass_includes_rider", "wall_heat_capacity_j_k", "coolant_heat_capacity_j_k", "wall_coolant_conductance_w_k", "radiator_conductance_w_k", "radiator_core_mm", "coolant_flow_lpm", "thermostat_c", "radiator_fan_c", "oil_cooler_core_mm", "oil_flow_lpm", "oil_coolant_conductance_w_k", "oil_heat_capacity_j_k", "oil_cooler_conductance_w_k", "flywheel_draw_diameter_mm"]:
		if not panel._vehicle_settings.has(key) and preset_reference.has(key):
			panel._vehicle_settings[key] = preset_reference[key]
	for key in PanelSpec.OIL_PRESSURE_FIELDS:
		if not panel._vehicle_settings.has(key) and preset_reference.has(key):
			panel._vehicle_settings[key] = preset_reference[key]
	for key in ["wheelbase_mm", "front_tire_width_mm", "rear_tire_width_mm", "front_tire_aspect", "rear_tire_aspect", "front_rim_in", "rear_rim_in"]:
		if not panel._vehicle_settings.has(key) and preset_reference.has(key):
			panel._vehicle_settings[key] = preset_reference[key]
	for key in Presets.VISUAL_FITMENT_FIELDS:
		if not panel._vehicle_settings.has(key) and preset_reference.has(key):
			panel._vehicle_settings[key] = preset_reference[key]
	for key in ["sport_muffler_model", "slip_on_outlet_mm", "slip_on_insert_length_mm", "slip_on_sleeve_mm"]:
		if not panel._vehicle_settings.has(key) and preset_reference.has(key):
			panel._vehicle_settings[key] = preset_reference[key]
	if not panel._vehicle_settings.has("supercharger_rated_rpm") and preset_reference.has("supercharger_rated_rpm"):
		for key in ["supercharger_rated_rpm", "supercharger_drive_ratio", "supercharger_blades"]: # an older H2R build holds the estimated 8.0 ratio and 9 blades
			panel._vehicle_settings[key] = preset_reference[key]
	if not values.has("exhaust_route"):
		values["exhaust_route"] = panel._vehicle_settings.get("exhaust_route", "side")
	if not values.has("underbody_joint"):
		values["underbody_joint"] = panel._vehicle_settings.get("underbody_joint", "separate")
	for key in ["exhaust_outlets", "collector_mm", "collector_back_mm", "exhaust_tail_mm", "db_killer_mm"]:
		if not values.has(key):
			values[key] = "by_count" if key == "exhaust_outlets" else 0.0 # builds saved before these existed
	if not values.has("header_primary_mm"):
		values["header_primary_mm"] = panel._vehicle_settings.get("header_primary_mm", 0.0) # saved before the row worked
	if not values.has("catalytic_converter"):
		values["catalytic_converter"] = true # builds saved before the delete switch all had the catalyst
	if not values.has("db_killer"):
		values["db_killer"] = false # saved before the insert existed
	for capability in ["has_quickshifter", "has_launch_control", "has_abs", "has_traction_control"]:
		panel._vehicle_settings[capability] = bool(preset_data.get(capability, preset_reference.get(capability, false)))
	# Historical builds used a different control key for the quickshifter switch.
	if not values.has("qs_enabled") and values.has("quickshifter"):
		values["qs_enabled"] = values["quickshifter"]
	for key in ["qs_enabled", "launch_control", "abs_enabled", "traction_control_enabled"]:
		panel._controls[key].select(0)
	for key in ["compression_ratio", "crossplane", "fire_deg", "bank_angle", "vehicle_kg", "primary_ratio", "exhaust_valve_mm", "intake_seat_mm", "exhaust_seat_mm", "wall_heat_scale", "valve_cd", "final_drive", "gear_ratios"]:
		var value: Variant = config.get_value(build_name, key, panel.get(key))
		if typeof(value) == typeof(panel.get(key)):
			panel.set(key, value)
	# Builds saved before the intake valve and runner were controls kept them as plain values: move them across. The
	# same for the conrod ratio, which used to be a preset value with no row on screen.
	for key in ["intake_valve_mm", "runner_length_m", "rod_ratio"]:
		if not values.has(key) and config.has_section_key(build_name, key):
			values[key] = config.get_value(build_name, key)
	panel._set_quiet(panel._controls["bank_angle"], panel.bank_angle)
	panel._controls["shared_pins"].select(0)
	for key in PanelSchema.all_keys():
		var def: Dictionary = PanelSchema.get_def(key)
		if (def.type == "special"):
			continue
		if not values.has(key):
			# Restore sizes from their original preset data when older saves omit the controls.
			if key.contains("_tire_") or key.ends_with("_rim") or key in ["throttle_bore_mm", "runner_bore_mm"]:
				var size := float(panel._vehicle_settings.get(def.preset_key, def.default))
				panel._set_quiet(panel._controls[key], size * 100.0 if key.ends_with("_aspect") and size <= 1.0 else size)
			continue
		if key == "crank":
			panel._refresh_twin()
		var control: Control = panel._controls[key]
		if (def.type == "spin") and (values[key] is float or values[key] is int):
			panel._set_quiet(control, float(values[key]))
		elif (def.type == "option") and values[key] is String:
			var value: String = values[key]
			if key == "intake_display":
				value = {"Stock": "stock", "Velocity stack": "velocity_stack", "Side air cleaner": "side_cleaner"}.get(value, value)
			panel._select_text(control, value)
		elif (def.type == "toggle") and (values[key] is bool or values[key] is int): # saved as 0 or 1; old builds hold a bool
			control.select(1 if values[key] else 0)
	# The ratio is a control now, so it is restored from the build's own section key AFTER the controls dictionary: an
	# older build's controls block carries the value the panel happened to be showing, which would overwrite the tweak.
	panel._set_quiet(panel._controls["cr"], panel.compression_ratio)
	panel.compression_ratio = panel._controls["cr"].value
	panel.bank_angle = panel._controls["bank_angle"].value
	var preset_index := panel._preset_ids.find(str(config.get_value(build_name, "preset_id", "")))
	if preset_index >= 0:
		panel._preset_button.select(preset_index)
	panel._refresh_feature_switches()
	panel._refresh_twin()
	var appearance: Variant = config.get_value(build_name, "appearance", {})
	panel.select_appearance_variant(str(config.get_value(build_name, "appearance_variant", panel.appearance_variant)))
	panel.set_appearance(appearance if appearance is Dictionary else {})
	panel._build_name.text = build_name
	panel._build_status.text = "Loaded: " + build_name
	panel._saved_controls = panel._snapshot().controls
	panel.changed.emit()
