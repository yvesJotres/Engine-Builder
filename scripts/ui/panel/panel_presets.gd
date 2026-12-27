class_name PanelPresets
extends RefCounted

# PanelPresets: panel_presets.gd, moved out of ControlPanel. Each function takes the panel first and works on its members.

# The engine that was applied last, so the game opens with it again.
const SoundTuning := preload("res://scripts/audio/sound_tuning.gd")
const LAST_ENGINE_FILE := "user://last_engine.cfg"


static func last_engine() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(LAST_ENGINE_FILE) != OK:
		return ""
	return str(cfg.get_value("engine", "last_preset", ""))


static func remember_engine(id: String) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("engine", "last_preset", id)
	cfg.save(LAST_ENGINE_FILE)


# Puts the engine from the previous session back on the panel. With none, or one the dropdown no longer holds (a preset
# removed or renamed), the preset the dropdown shows is applied: the name on screen and the engine inside must match.
static func restore_last_engine(panel: ControlPanel) -> void:
	var index: int = panel._preset_ids.find(last_engine())
	if index >= 0:
		select_preset(panel, index)
	elif panel._preset_button.selected >= 0:
		select_preset(panel, panel._preset_button.selected, false)


static func select_preset(panel: ControlPanel, index: int, remember := true) -> void:
	if index >= panel._preset_ids.size():
		return
	var id: String = panel._preset_ids[index]
	var library: Dictionary = ControlPanel.ENGINE_LIBRARY.get_instance().get_library()
	if library.is_empty() or not library.has(id):
		return
	var p: Dictionary = library[id]
	panel._preset_button.select(index) # the dropdown shows the preset that is applied, however it was chosen
	panel._preset_button.tooltip_text = str(p.get("display_name", id))
	panel._vehicle_settings = p
	if remember:
		remember_engine(id)

	# ---- Set every schema-driven control from the preset ----
	for key in PanelSchema.all_keys():
		var def: Dictionary = PanelSchema.get_def(key)
		if (def.get("type", "") == "special"):
			continue
		var preset_key: String = def.get("preset_key", "")
		var value: Variant = p.get(preset_key) if preset_key != "" else null
		if value == null:
			value = def.get("default")
		if key == "exhaust_header_model" and not p.has(key) and p.get("r1_exhaust", false):
			value = "r1m"
		if (def.type == "spin"):
			var box: SpinBox = panel._controls[key]
			var val: float = 0.0
			if value != null:
				val = float(value)
				if key == "launch_cut_time":
					val *= 1000.0
				elif (key == "qs_cut_base" or key == "qs_blip_time") and val < 1.0:
					val *= 1000.0
				if key.ends_with("_tire_aspect") and val <= 1.0:
					val *= 100.0
			else:
				val = float(def.get("default", 0.0))
			panel._set_quiet(box, val)
		elif (def.type == "option"):
			var option: OptionButton = panel._controls[key]
			if key == "fuel":
				var kind_str: String = str(value) if value != null else "ron95"
				var kind_idx := FuelTank.KINDS.find(kind_str)
				option.select(max(kind_idx, 0))
			else:
				# a value the list does not hold (a turbo header) falls back to the default, never to the last bike's choice
				option.select(def.get("default_index", 0))
				if value != null:
					panel._select_text(option, str(value))
		elif (def.type == "toggle"):
			var toggle: ToggleSwitch = panel._controls[key]
			toggle.select(1 if (value != null and bool(value)) else 0)

	panel._show_factory_exhaust(p.get("exhaust_system_id", ""))

	# ---- Special controls that need extra logic ----
	var twin: OptionButton = panel._controls["twin"]
	var custom_pin: SpinBox = panel._controls["custom_pin"]
	var pin := float(p.get("twin_pin_deg", 360.0))
	if pin in [180.0, 270.0, 360.0]:
		panel._select_text(twin, str(int(pin)))
	else:
		panel._set_quiet(custom_pin, pin)
		panel._select_text(twin, "Custom")

	panel._controls["crank"].select(0)

	# ---- Plain vars (not on screen, set by preset) ----
	panel.compression_ratio = p.get("compression_ratio", 11.3)
	panel._set_quiet(panel._controls["cr"], panel.compression_ratio)
	panel.crossplane = p.get("crossplane", false)
	panel.fire_deg = p.get("fire_deg", [])
	panel.bank_angle = p.get("bank_angle", 90.0)
	panel._set_quiet(panel._controls["bank_angle"], panel.bank_angle)
	panel._controls["shared_pins"].select(1 if p.get("shared_v_crankpins", false) else 0)
	panel.vehicle_kg = p.get("vehicle_kg", 215.0)
	# gearbox: K45R values unless the preset gives its own
	panel.primary_ratio = p.get("primary_ratio", 3.26)
	panel.exhaust_valve_mm = p.get("exhaust_valve_mm", 17.0)
	panel.intake_seat_mm = p.get("intake_seat_mm", 0.0)
	panel.exhaust_seat_mm = p.get("exhaust_seat_mm", 0.0)
	panel.wall_heat_scale = p.get("wall_heat_scale", 1.0)
	panel.valve_cd = p.get("valve_cd", 0.7)
	panel.final_drive = p.get("final_drive", 3.0)
	panel.gear_ratios = p.get("gear_ratios", Gearbox.ratios())

	# the owner's saved sound tuning for this preset, if any: the sound controls above were just reset to their defaults
	SoundTuning.restore(panel, id)

	panel._refresh_feature_switches()
	panel._refresh_twin() # set_quiet does not signal, so update the crank-pin row here
	panel._refresh_displacement() # and the displacement readout
	panel.load_factory_colors(id)
	panel.set_appearance({})
	panel._set_baseline() # what the preset set is what "changed" is measured against
	panel.changed.emit()
