class_name PanelSpec
extends RefCounted

# PanelSpec: panel_spec.gd, moved out of ControlPanel. Each function takes the panel first and works on its members.
#
# Copies the panel's values into the engine spec. Uses PanelSchema as the single
# source of truth for the control↔spec mapping; special cases (type conversions,
# conditional logic, computed fields) are handled below the schema pass.

# Controls that need non-default handling when copying to spec.
# Key = control key, value = how to extract the value.
const SPECIAL_SPIN := {
	"cyl": "int",           # int() conversion
	"qs_cut_base": "/1000", # milliseconds to seconds
	"qs_blip_time": "/1000",# milliseconds to seconds
	"front_tire_aspect": "/100", # shown as the percent on the sidewall
	"rear_tire_aspect": "/100",
}
const SPECIAL_OPTION := {
	"twin": "custom",       # custom_pin if "Custom", else the item text as float
	"intake_display": "conditional", # velocity_stack only if injection + four_stroke
	"fuel": "fuel_kind",
}
const SPECIAL_TOGGLE := {
	"qs_flat_shift": "selected_eq_1",
	"launch_control": "selected_eq_1",
	"abs_enabled": "wheel_aids_and_selected_eq_1",
	"traction_control_enabled": "wheel_aids_and_selected_eq_1",
	"slipper_clutch": "selected_eq_1",
}

const OIL_PRESSURE_FIELDS := ["oil_pressure_enabled", "oil_pump_ratio", "oil_pump_displacement_m3_rev", "oil_pump_efficiency", "oil_viscosity_pa_s", "oil_viscosity_min_c", "oil_viscosity_max_c", "oil_gallery_conductance_m3_s_pa", "oil_relief_pressure_pa", "oil_relief_conductance_m3_s_pa"]

# Copies the panel's values into the engine spec.
static func apply(panel: ControlPanel, spec: EngineSpec) -> void:
	var default_spec := EngineSpec.new()
	# ---- 0. Start from the preset ----
	# The panel has a control for some of a preset's fields and the lists below carry a few more. Every other field a preset gives
	# (a turbo's sizing and wastegate, the header's primary pipe, a car's layout) used to be dropped on the way, and the engine in
	# the game then ran on EngineSpec's defaults for them: the Bugatti W16 lost its wastegate and header and stalled at throttle
	# release in the game while the same preset ran in a test. So the spec starts as the preset says, and the passes below overwrite
	# what the panel owns. A field the previous preset gave and this one does not goes back to its default, so a bike does not
	# inherit a car's turbo.
	var spec_fields := {}
	for prop in spec.get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			spec_fields[prop.name] = true
	for key in spec.get_meta("preset_fields", []):
		if spec_fields.has(key) and not panel._vehicle_settings.has(key):
			spec.set(key, default_spec.get(key))
	var given: Array = []
	for key in panel._vehicle_settings:
		if spec_fields.has(key) and panel._vehicle_settings[key] != null:
			spec.set(key, panel._vehicle_settings[key])
			given.append(key)
	spec.set_meta("preset_fields", given)
	# ---- 1. Settings pass: vehicle and drivetrain settings from preset/settings ----
	# The panel's own settings exist once a preset or a saved build is chosen. A preset that says nothing about a
	# vehicle setting must not inherit the previous engine's: a bike would come back as the last car.
	for key in ["vehicle_type", "transmission_type", "wheelbase_mm", "wheel_radius_m", "vehicle_length_mm", "vehicle_width_mm", "vehicle_height_mm", "front_track_mm", "rear_track_mm", "front_wheel_radius_m", "front_tire_width_mm", "rear_tire_width_mm", "front_tire_aspect", "rear_tire_aspect", "front_rim_in", "rear_rim_in", "fuel_capacity_l", "drag_area_m2", "electric_compressor", "intake_area_scale", "manifold_volume_scale", "clutch_capacity_nm", "ecu_binary", "has_quickshifter", "quickshifter_min_rpm", "quickshifter_down", "has_launch_control", "has_abs", "has_traction_control"]:
		spec.set(key, panel._vehicle_settings.get(key, default_spec.get(key)))
	for key in ["throttle_bore_mm", "throttle_count", "individual_throttles", "throttle_body_length_mm", "runner_bore_mm", "rider_kg", "vehicle_mass_includes_rider", "wall_heat_capacity_j_k", "coolant_heat_capacity_j_k", "wall_coolant_conductance_w_k", "radiator_conductance_w_k", "oil_heat_capacity_j_k", "oil_cooler_conductance_w_k", "flywheel_draw_diameter_mm"]:
		spec.set(key, panel._vehicle_settings.get(key, default_spec.get(key)))
	for key in OIL_PRESSURE_FIELDS:
		spec.set(key, panel._vehicle_settings.get(key, default_spec.get(key)))
	spec.v3r_style = bool(panel._vehicle_settings.get("v3r_style", false))

	# ---- 2. Schema pass: copy every control to its spec field ----
	for key in PanelSchema.all_keys():
		var def: Dictionary = PanelSchema.get_def(key)
		if (def.type == "special"):
			continue
		var control: Control = panel._controls[key]
		var spec_field: String = def.spec_field
		# The crank-pin dropdown and the custom-pin spinner both write twin_pin_deg. The spinner owns it only when the dropdown says
		# Custom; otherwise its stale value (clamped to its 359 maximum, so a 360 degree preset came out as 359) overwrote the dropdown's.
		if key == "custom_pin":
			var twin_option: OptionButton = panel._controls["twin"]
			if twin_option.get_item_text(twin_option.selected) != "Custom":
				continue
		if (def.type == "spin"):
			var value: float = (control as SpinBox).value
			if SPECIAL_SPIN.has(key):
				var mode: String = SPECIAL_SPIN[key]
				if mode == "int":
					value = int(value)
				elif mode == "/1000":
					value = value / 1000.0
				elif mode == "/100":
					value = value / 100.0
			spec.set(spec_field, value)
		elif (def.type == "option"):
			var option: OptionButton = control as OptionButton
			var value: Variant
			if SPECIAL_OPTION.has(key):
				var mode: String = SPECIAL_OPTION[key]
				if mode == "custom":
					var twin: OptionButton = panel._controls["twin"]
					var custom_pin: SpinBox = panel._controls["custom_pin"]
					value = custom_pin.value if twin.get_item_text(twin.selected) == "Custom" else float(twin.get_item_text(twin.selected))
				elif mode == "conditional":
					var induction: String = str(panel._vehicle_settings.get("induction", "injection"))
					# F33: read the stored value through the display mapping, never the on-screen word
					var stroke_type: String = PanelSchema.raw("stroke_type", panel._controls["stroke_type"].get_item_text(panel._controls["stroke_type"].selected))
					var chosen: String = ["stock", "velocity_stack", "side_cleaner"][option.selected]
					value = chosen if induction == "injection" and stroke_type == "four_stroke" else "stock"
				elif mode == "selected_eq_1":
					value = option.selected == 1

				elif mode == "fuel_kind":
					var idx: int = option.selected
					value = FuelTank.KINDS[idx] if idx >= 0 and idx < FuelTank.KINDS.size() else "ron95"
				else:
					value = PanelSchema.raw(key, option.get_item_text(option.selected)) # F33: the stored value, whatever the screen word is
			else:
				value = PanelSchema.raw(key, option.get_item_text(option.selected))
			spec.set(spec_field, value)
		elif (def.type == "toggle"):
			var toggle: ToggleSwitch = control as ToggleSwitch
			var value: Variant
			if SPECIAL_TOGGLE.has(key):
				var mode: String = SPECIAL_TOGGLE[key]
				if mode == "selected_eq_1":
					value = toggle.selected == 1
				elif mode == "wheel_aids_and_selected_eq_1":
					# per aid: ABS has physics behind it now, traction control does not
					var available: bool = ControlPanel.ABS_AVAILABLE if key == "abs_enabled" else ControlPanel.TRACTION_AVAILABLE
					value = available and toggle.selected == 1
			else:
				value = toggle.selected == 1
			spec.set(spec_field, value)

	# ---- 3. Displacement (computed, not from a control) ----
	spec.displacement_cc = Units.displacement_cc(spec.bore_mm, spec.stroke_mm, spec.cylinders)

	# ---- 4. Induction from vehicle settings ----
	spec.induction = str(panel._vehicle_settings.get("induction", "injection"))

	# ---- Plain vars (not controls, set on panel by preset) ----
	# The split crankpin of a V4 is wiring, not a control: without this the spec lost the flag and any engine whose
	# firing angles are generated rather than listed came out as a plain V4.
	spec.split_pin_v4 = bool(panel._vehicle_settings.get("split_pin_v4", false))
	# the control is the source of truth now that the ratio is on screen; the plain var mirrors it so a saved build and a
	# preset keep each bike's own number
	spec.compression_ratio = panel._controls["cr"].value
	panel.compression_ratio = spec.compression_ratio
	spec.crossplane = panel.crossplane
	spec.fire_deg = panel.fire_deg
	spec.shared_v_crankpins = spec.layout == "V" and panel._controls["shared_pins"].selected == 1
	spec.vehicle_kg = panel.vehicle_kg
	spec.primary_ratio = panel.primary_ratio
	spec.primary_crank_teeth = int(panel._vehicle_settings.get("primary_crank_teeth", default_spec.primary_crank_teeth))
	spec.final_drive = panel.final_drive
	spec.gear_ratios = panel.gear_ratios
	spec.gearbox_main_tooth_counts = panel._vehicle_settings.get("gearbox_main_tooth_counts", [])
	spec.gearbox_counter_tooth_counts = panel._vehicle_settings.get("gearbox_counter_tooth_counts", [])

	# Valve timing only applies to four-stroke engines
	var panel_stroke_type: String = PanelSchema.raw("stroke_type", panel._controls["stroke_type"].get_item_text(panel._controls["stroke_type"].selected))
	if panel_stroke_type == "four_stroke":
		spec.intake_duration_deg = panel._controls["in_dur"].value
		spec.intake_lift_mm = panel._controls["in_lift"].value
		spec.intake_valve_mm = panel._controls["intake_valve_mm"].value
		spec.exhaust_valve_mm = panel.exhaust_valve_mm
		spec.intake_seat_mm = panel.intake_seat_mm
		spec.exhaust_seat_mm = panel.exhaust_seat_mm
		spec.runner_length_m = panel._controls["runner_length_m"].value
		spec.wall_heat_scale = panel.wall_heat_scale
		spec.valve_cd = panel.valve_cd
		spec.intake_centre_deg = panel._controls["in_centre"].value
		spec.exhaust_duration_deg = panel._controls["ex_dur"].value
		spec.exhaust_lift_mm = panel._controls["ex_lift"].value
		spec.exhaust_centre_deg = panel._controls["ex_centre"].value
		spec.cam_lobe_profile = int(panel._vehicle_settings.get("cam_lobe_profile", spec.cam_lobe_profile))
		spec.intake_lobe_profile = int(panel._vehicle_settings.get("intake_lobe_profile", spec.cam_lobe_profile))
		spec.exhaust_lobe_profile = int(panel._vehicle_settings.get("exhaust_lobe_profile", spec.cam_lobe_profile))
		spec.intake_open_ramp_deg = float(panel._vehicle_settings.get("intake_open_ramp_deg", 0.0))
		spec.intake_close_ramp_deg = float(panel._vehicle_settings.get("intake_close_ramp_deg", 0.0))
		spec.exhaust_open_ramp_deg = float(panel._vehicle_settings.get("exhaust_open_ramp_deg", 0.0))
		spec.exhaust_close_ramp_deg = float(panel._vehicle_settings.get("exhaust_close_ramp_deg", 0.0))
		spec.intake_duration_050_deg = float(panel._vehicle_settings.get("intake_duration_050_deg", 0.0))
		spec.exhaust_duration_050_deg = float(panel._vehicle_settings.get("exhaust_duration_050_deg", 0.0))
		spec.intake_lift_curve = panel._vehicle_settings.get("intake_lift_curve", [])
		spec.exhaust_lift_curve = panel._vehicle_settings.get("exhaust_lift_curve", [])

	# ---- Sound levels (global, not per-build) ----
	for key in ["sound_valvetrain", "sound_mechanical", "sound_gear_whine", "sound_driveline", "sound_turbo", "sound_knock", "sound_intake", "sound_mic_exhaust_m", "sound_mic_engine_m"]:
		spec.set(key, panel._controls[key].value)

	# ---- Quickshifter cut profile (complex logic, not schema-driven) ----
	spec.quickshifter_cut_profile = []
	for g in range(6):
		var base = panel._controls["qs_cut_base"].value
		var profile = [[3000, base + 10], [6000, base], [10000, base - 10]]
		for p in profile:
			p[1] = p[1] * (1.0 - g * 0.05)  # shorter cut in higher gears
		spec.quickshifter_cut_profile.append(profile)

	# ---- slipper_ramp hardcoded (technical debt) ----
	spec.slipper_ramp = 0.5 # fixed for now, could add a spin box later

	# Quickshifter detailed controls (toggle and spin values not in SPECIAL_* maps)
	spec.quickshifter = panel._controls["qs_enabled"].selected == 1
	spec.quickshifter_cut_time = panel._controls["qs_cut_base"].value / 1000.0
	spec.quickshifter_blip_time = panel._controls["qs_blip_time"].value / 1000.0
	spec.quickshifter_blip_throttle = panel._controls["qs_blip_throttle"].value
	spec.quickshifter_sensitivity = panel._controls["qs_sensitivity"].value
	spec.quickshifter_flat_shift = panel._controls["qs_flat_shift"].selected == 1

	# ABS and traction control apply only when the bike has them and the wheel physics is built.
	spec.launch_control = panel._controls["launch_control"].selected == 1
	spec.abs_enabled = ControlPanel.ABS_AVAILABLE and panel._controls["abs_enabled"].selected == 1
	spec.traction_control_enabled = ControlPanel.TRACTION_AVAILABLE and panel._controls["traction_control_enabled"].selected == 1
	spec.slipper_clutch = panel._controls["slipper_clutch"].selected == 1

	# ---- Two-stroke port geometry (no control on any page, so it comes straight from the preset) ----
	# The four-stroke branch above writes valve timing from controls. A two-stroke is piston-ported: its port areas,
	# port timings and crankcase pumping have no control anywhere on the panel, so nothing wrote them and the spec kept
	# EngineSpec's defaults - transfer/exhaust/intake port area 0 mm2, expansion chamber off, crankcase ratio 1.5.
	# That is why the RD350 fired while the starter was held and died the moment it was released.
	if panel_stroke_type == "two_stroke":
		for key in ["transfer_port_area_mm2", "exhaust_port_area_mm2", "intake_port_area_mm2",
				"exhaust_port_open_deg", "exhaust_port_close_deg",
				"intake_centre_deg", "intake_duration_deg", "intake_lift_mm",
				"exhaust_centre_deg", "exhaust_duration_deg", "exhaust_lift_mm",
				"reed_stiffness", "reed_damping", "oil_pump_type",
				"expansion_chamber", "expansion_chamber_length_m", "expansion_chamber_volume_cc",
				"header_primary_mm", "crankcase_compression_ratio"]:
			if panel._vehicle_settings.has(key):
				spec.set(key, panel._vehicle_settings[key])
