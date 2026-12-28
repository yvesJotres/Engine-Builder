class_name PanelSchema
extends RefCounted

const EXHAUST_LIBRARY := preload("res://scripts/exhaust/exhaust_library.gd")
const NINJA_SLIP_ON_LABEL := "Akrapovič Slip-On Carbon (S-K3SO1-HZC)"

# F33: player-facing words for enum item values. Only the display changes: the stored value and every comparison
# against it go through PanelSchema.raw()/display(), so "four_stroke" stays the value and "Four-stroke" is the word.
const DISPLAY_ITEMS := {
	"intake_display": {"stock": "Factory inlet", "velocity_stack": "Open velocity stacks", "side_cleaner": "Side air cleaner"},
	"exhaust_outlets": {"by_count": "Auto", "single": "One muffler", "twin": "Two mufflers"},
	"exhaust_route": {"side": "Side, raised", "underbody": "Under the engine", "ducati_box": "Ducati Panigale V4 box"},
	"header": {"stock": "As the bike came", "4-1": "4 into 1", "4-2-1": "4 into 2 into 1"},
	"underbody_joint": {"separate": "Separate pipe", "integrated": "Welded to catalyst"},
	"stroke_type": {"four_stroke": "Four-stroke", "two_stroke": "Two-stroke"},
	"block_model": {"separate_jackets": "Separate jackets", "bank_casting": "Shared bank", "finned_block": "Air-cooled fins"},
	"rod_model": {"auto": "By stroke type", "split_shell": "Split cap and shells", "pressed_roller": "One-piece rod and rollers"},
	"fork_model": {"standard_fork": "Conventional", "inverted_37": "37 mm inverted", "conventional_37": "37 mm conventional", "inverted_fork": "Inverted", "ohlins_43": "Öhlins 43 mm, R1M"},
	"front_brake_model": {"twin_330": "Twin 330 mm", "radial_310": "310 mm radial", "petal_290": "290 mm petal", "r1m_320": "Twin 320 mm radial, R1M"},
	"rear_brake_model": {"standard_220": "220 mm round", "sliding_220": "220 mm sliding", "petal_220": "220 mm petal", "r1m_220": "220 mm, R1M"},
	"wheel_model": {"five_spoke": "Five spoke", "split_spoke": "Split spoke", "narrow_split_spoke": "Narrow split spoke", "paired_spoke": "Paired ten spoke"},
	"tyre_model": {"sport_v": "Swept V grooves", "rs10": "Battlax RS10"},
	"frame_style": {"standard": "Plain rails", "twin_spar": "Twin spar", "deltabox": "Deltabox", "deltabox_r1": "Deltabox, R1 2015 on", "beam": "Extruded twin beam", "trellis": "Trellis", "trellis_plate": "Trellis with pivot plate", "truss": "Slim truss", "truss_cbr250rr": "CBR250RR truss", "diamond": "Tube diamond", "backbone": "Twin-tube backbone", "double_cradle": "Double cradle", "backbone_cradle": "Single-backbone cradle", "perimeter_cradle": "Perimeter cradle", "monocoque": "Monocoque", "front_frame": "Front frame"},
	"seat_style": {"bike_seat": "The bike's own", "sport_tail": "Sport, raised tail", "naked_tail": "Naked", "classic_seat": "Classic flat", "cruiser_seat": "Cruiser solo and fender", "utility_seat": "ATV long flat"},
	"rear_suspension": {"link": "Linked monoshock", "frame_rocker": "Frame-rocker monoshock", "horizontal_back_link": "Horizontal back link", "twin_shock": "Twin shocks"},
	"swingarm_style": {"double_sided": "Twin cast arms", "single_sided": "Single-sided", "double_sided_box": "Twin box-section", "double_sided_braced": "Braced sport arms", "double_sided_window": "Sport arms, chain window", "gull": "Gull arm (CBR250RR)"},
	"throttle_link_model": {"pull_cable": "Single cable", "push_pull": "Open/close cables", "ride_by_wire": "Electronic"},
	"clutch_link_model": {"clutch_cable": "Cable pull", "clutch_hydraulic": "Hydraulic line"},
}


static func display(key: String, item: String) -> String:
	var map: Dictionary = DISPLAY_ITEMS.get(key, EXHAUST_LIBRARY.labels(key))
	return map.get(item, item)


static func raw(key: String, shown: String) -> String:
	if key == "muffler_style" and shown == NINJA_SLIP_ON_LABEL:
		return "sport"
	var map: Dictionary = DISPLAY_ITEMS.get(key, EXHAUST_LIBRARY.labels(key))
	for value in map:
		if map[value] == shown:
			return value
	return shown


# Used where the key is not at hand (the preset text matcher): the display words are unique across all maps.
static func raw_of_display(shown: String) -> String:
	for key in EXHAUST_LIBRARY.COMPONENT_FOLDERS:
		var value := raw(key, shown)
		if value != shown:
			return value
	for map in DISPLAY_ITEMS.values():
		for value in map:
			if map[value] == shown:
				return value
	return shown


# PanelSchema: single source of truth for every control in the control panel.
#
# Each entry describes one on-screen control: its label, type, defaults, ranges,
# the EngineSpec field it writes to, the preset key it reads from, and the
# category page it lives on. All four panel files (control_panel.gd,
# panel_presets.gd, panel_spec.gd, panel_builds.gd) iterate over this dictionary
# instead of duplicating control<->spec mapping by hand.
#
# Adding a control means editing ONLY this file plus any special-case logic in
# control_panel.gd (e.g. firing order, twin pin). The preset loader, spec
# applicator, and build serializer all follow automatically.

# Categories in tab order.
const CATEGORIES: Array[String] = [
	"Engine",
	"Intake and fuel",
	"Exhaust",
	"Valvetrain",
	"Ignition",
	"Forced induction",
	"Rider aids",
	"Running gear",
	"Vehicle",
	"Chassis",
	"Sound",
	"Appearance",
]

# Short tab labels shown on the buttons.
const CATEGORY_TABS: Array[String] = [
	"Engine",
	"Intake",
	"Exhaust",
	"Valves",
	"Ignition",
	"Boost",
	"Aids",
	"Running gear",
	"Vehicle",
	"Chassis",
	"Sound",
	"Appearance",
]

# Values the preset sets that are not on screen.
const PLAIN_VARS: Array[String] = [
	"compression_ratio",
	"crossplane",
	"fire_deg",
	"bank_angle",
	"vehicle_kg",
	"primary_ratio",
	"exhaust_valve_mm",
	"intake_seat_mm",
	"exhaust_seat_mm",
	"wall_heat_scale",
	"valve_cd",
	"final_drive",
	"gear_ratios",
]

# Controls on each page: a category reset puts exactly these back to the preset's values.
const CATEGORY_KEYS := {
	"Engine": [
		"cyl", "bore", "cr", "stroke", "rod_ratio", "slant", "layout", "stroke_type",
		"bank_angle", "shared_pins", "pin_sep", "twin", "custom_pin", "crank", "firing_order", "block_model", "rod_model",
	],
	"Intake and fuel": [
		"intake_valve_mm", "runner_length_m", "fuel", "lambda",
		"intake_display", "stack_length", "throttle_bore_mm", "runner_bore_mm",
	],
	"Exhaust": [
		"header", "header_primary_mm", "collector_mm", "collector_back_mm", "exhaust_outlets", "catalytic_converter", "catalyst_length_mm", "muffler_length_mm", "muffler_diameter_mm", "exhaust_tail_mm", "exhaust_route", "exhaust_header_model", "exhaust_catalyst_model", "underbody_joint", "muffler_style", "db_killer", "db_killer_mm",
	],
	"Valvetrain": [
		"in_dur", "in_lift", "in_centre", "ex_dur", "ex_lift", "ex_centre", "cam_drive_style", "cam_layout",
	],
	"Ignition": [
		"timing", "idle", "power_mode",
	],
	"Forced induction": [
		"boost_ratio", "boost_time", "compressor_battery", "compressor_power", "compressor_charge",
	],
	"Rider aids": [
		"qs_enabled", "qs_min_rpm", "qs_down", "qs_sensitivity", "qs_cut_base", "qs_blip_time",
		"qs_blip_throttle", "qs_flat_shift", "launch_control", "launch_rpm", "launch_cut_rpm", "launch_resume_rpm",
		"launch_cut_time", "slipper_clutch", "abs_enabled", "traction_control_enabled",
	],
	"Running gear": [
		"wheel_model", "tyre_model", "front_brake_model", "rear_brake_model",
		"front_tire_width", "front_tire_aspect", "front_rim", "rear_tire_width", "rear_tire_aspect", "rear_rim",
	],
	"Vehicle": [
		"redline", "flywheel", "flywheel_r", "flywheel_width", "flywheel_rim", "flywheel_holes", "flywheel_hole_size", "flywheel_bore", "speed_limit_enabled", "speed_limit_kmh", "final_drive_style", "seat_style", "chain_side",
		"throttle_link_model", "clutch_link_model",
	],
	"Chassis": [
		"frame_style", "engine_rise", "frame_leg_tilt",
		"swingarm_style", "pivot_rise", "pivot_back", "rear_suspension",
		"fork_model", "rake",
	],
	"Appearance": [],
	"Sound": [
		"sound_valvetrain", "sound_mechanical", "sound_gear_whine", "sound_driveline",
		"sound_turbo", "sound_knock", "sound_intake",
		"sound_mic_exhaust_m", "sound_mic_engine_m",
	],
}

# Every control definition. Keys match _controls entries in ControlPanel.
#
# Common fields:
#   label      - display label
#   type       - "spin", "option", "toggle", "line_edit", "special"
#   category   - which CATEGORY_KEYS page it belongs to
#   tooltip    - hover help text
#
# Spin fields: min, max, step, default, unit, spec_field, preset_key
# Option fields: items, default_index, spec_field, preset_key
# Toggle fields: default, spec_field, preset_key
const CONTROLS := {
	# ---------- Engine page ----------
	"cyl": {
		"label": "Cylinders",
		"type": "spin",
		"category": "Engine",
		"min": 1.0, "max": 16.0, "step": 1.0, "default": 1.0,
		"unit": "",
		"spec_field": "cylinders",
		"preset_key": "cylinders",
		"tooltip": "Number of cylinders.",
	},
	"bore": {
		"label": "Bore (mm)",
		"type": "spin",
		"category": "Engine",
		"min": 1.0, "max": 150.0, "step": 0.1, "default": 57.3,
		"unit": "mm",
		"spec_field": "bore_mm",
		"preset_key": "bore_mm",
		"tooltip": "Cylinder bore diameter.",
	},
	"cr": {
		"label": "Compression",
		"type": "spin",
		"category": "Engine",
		"min": 1.1, "max": 15.0, "step": 0.1, "default": 11.3,
		"unit": ":1",
		"spec_field": "compression_ratio",
		"preset_key": "compression_ratio",
		"tooltip": "Geometric compression ratio, (swept + clearance) / clearance. Raising it lifts the chamber pressure and the peak temperature and pulls the knock limit earlier; the dash's engine page also shows the effective ratio the charge sees, which is lower once the intake closes late.",
	},
	"stroke": {
		"label": "Stroke (mm)",
		"type": "spin",
		"category": "Engine",
		"min": 1.0, "max": 150.0, "step": 0.1, "default": 57.8,
		"unit": "mm",
		"spec_field": "stroke_mm",
		"preset_key": "stroke_mm",
		"tooltip": "Cylinder stroke.",
	},
	"rod_ratio": {
		"label": "Conrod ratio",
		"type": "spin",
		"category": "Engine",
		"min": 0.6, "max": 3.5, "step": 0.01, "default": 1.6,
		"unit": "",
		"spec_field": "rod_ratio",
		"preset_key": "rod_ratio",
		"tooltip": "Connecting rod length over stroke. A longer rod holds the piston near top dead centre longer: less side load on the bore, gentler piston acceleration. Road engines sit around 1.5 to 1.8.",
	},
	"slant": {
		"label": "Slant (°)",
		"type": "spin",
		"category": "Engine",
		"min": -90.0, "max": 90.0, "step": 1.0, "default": 20.0,
		"allow_lesser": true,
		"unit": "°",
		"spec_field": "slant_deg",
		"preset_key": "slant_deg",
		"tooltip": "Cylinder lean about the crankshaft; positive leans toward the front.",
	},
	"layout": {
		"label": "Layout",
		"type": "option",
		"category": "Engine",
		"items": ["inline", "V", "W", "boxer"],
		"default_index": 0,
		"spec_field": "layout",
		"preset_key": "layout",
		"tooltip": "Cylinder arrangement. Boxer is a flat-six with three opposed throws.",
	},
	"stroke_type": {
		"label": "Stroke type",
		"type": "option",
		"category": "Engine",
		"items": ["four_stroke", "two_stroke"],
		"default_index": 0,
		"spec_field": "stroke_type",
		"preset_key": "stroke_type",
		"tooltip": "Four-stroke: valves, 720° cycle. Two-stroke: ports, 360° cycle, expansion chamber.",
	},
	"final_drive_style": {
		"label": "Final drive model", "type": "option", "category": "Vehicle",
		"items": ["chain", "belt"], "default_index": 0,
		"spec_field": "final_drive_style", "preset_key": "final_drive_style",
		"tooltip": "Visual model of the final drive.",
	},
	"block_model": {
		"label": "Cylinder block", "type": "option", "category": "Engine",
		"items": ["separate_jackets", "bank_casting", "finned_block"], "default_index": 0,
		"spec_field": "block_model", "preset_key": "block_model",
		"tooltip": "Four-stroke cylinder casting. A shared casting spans each cylinder bank. Air-cooled barrels have external cooling fins.",
	},
	"rod_model": {
		"label": "Connecting rod", "type": "option", "category": "Engine",
		"items": ["auto", "split_shell", "pressed_roller"], "default_index": 0,
		"spec_field": "rod_model", "preset_key": "rod_model",
		"tooltip": "Select the large-end bearing and rod geometry in cutaway view.",
	},
	"fork_model": {
		"label": "Front fork type", "type": "option", "category": "Chassis",
		"items": ["standard_fork", "inverted_37", "conventional_37", "inverted_fork", "ohlins_43"], "default_index": 0,
		"search": "front forks suspension",
		"spec_field": "fork_model", "preset_key": "fork_model",
		"tooltip": "Select the drawn fork layout. Each fork includes its axle and steering geometry.",
	},
	"front_brake_model": {
		"label": "Front brake", "type": "option", "category": "Running gear",
		"items": ["twin_330", "radial_310", "petal_290", "r1m_320"], "default_index": 0,
		"spec_field": "front_brake_model", "preset_key": "front_brake_model",
		"tooltip": "Select the front rotor and caliper assembly. Brake force settings are separate.",
	},
	"rear_brake_model": {
		"label": "Rear brake", "type": "option", "category": "Running gear",
		"items": ["standard_220", "sliding_220", "petal_220", "r1m_220"], "default_index": 0,
		"spec_field": "rear_brake_model", "preset_key": "rear_brake_model",
		"tooltip": "Select the rear rotor, caliper and bracket.",
	},
	"wheel_model": {
		"label": "Wheels", "type": "option", "category": "Running gear",
		"items": ["five_spoke", "split_spoke", "narrow_split_spoke", "paired_spoke"], "default_index": 0,
		"spec_field": "wheel_model", "preset_key": "wheel_model",
		"tooltip": "Select the cast wheels. Narrow split spokes use 2.75-inch front and 4.00-inch rear rims for 110/140 mm tyres.",
	},
	"tyre_model": {
		"label": "Tyre tread", "type": "option", "category": "Running gear",
		"items": ["sport_v", "rs10"], "default_index": 0,
		"spec_field": "tyre_model", "preset_key": "tyre_model",
		"tooltip": "Select the tread cut into both tyres. Grip settings are separate.",
	},
	"throttle_link_model": {
		"label": "Throttle link", "type": "option", "category": "Vehicle",
		"items": ["pull_cable", "push_pull", "ride_by_wire"], "default_index": 0,
		"spec_field": "throttle_link_model", "preset_key": "throttle_link_model",
		"tooltip": "Draw one or two Bowden cables, or an electrical lead for an electronic throttle.",
	},
	"clutch_link_model": {
		"label": "Clutch link", "type": "option", "category": "Vehicle",
		"items": ["clutch_cable", "clutch_hydraulic"], "default_index": 0,
		"spec_field": "clutch_link_model", "preset_key": "clutch_link_model",
		"tooltip": "Draw a mechanical clutch cable or a hydraulic line to the clutch.",
	},
	"swingarm_style": {
		"label": "Swingarm", "type": "option", "category": "Chassis",
		"items": ["double_sided", "single_sided", "double_sided_box", "double_sided_braced", "double_sided_window", "gull"], "default_index": 0,
		"search": "sidearm swing arm single sided double sided",
		"spec_field": "swingarm_style", "preset_key": "swingarm_style",
		"tooltip": "Choose twin cast arms, a single-sided casting, twin box-section arms, or the CBR250RR aluminium gull arm.",
	},
	"front_tire_width": {
		"label": "Front tyre width (mm)", "type": "spin", "category": "Running gear",
		"min": 0.0, "max": 400.0, "step": 5.0, "default": 0.0, "unit": "mm",
		"spec_field": "front_tire_width_mm", "preset_key": "front_tire_width_mm",
		"tooltip": "Section width: the 180 in 180/55-17. 0 uses the model's stock size.",
	},
	"front_tire_aspect": {
		"label": "Front aspect ratio (%)", "type": "spin", "category": "Running gear",
		"min": 20.0, "max": 100.0, "step": 0.1, "default": 80.0,
		"spec_field": "front_tire_aspect", "preset_key": "front_tire_aspect",
		"tooltip": "Sidewall height as a share of the width: the 55 in 180/55-17.",
	},
	"front_rim": {
		"label": "Front rim diameter (in)", "type": "spin", "category": "Running gear",
		"min": 8.0, "max": 23.0, "step": 0.5, "default": 17.0,
		"spec_field": "front_rim_in", "preset_key": "front_rim_in",
		"tooltip": "Wheel diameter at the bead seat: the 17 in 180/55-17.",
	},
	"rear_tire_width": {
		"label": "Rear tyre width (mm)", "type": "spin", "category": "Running gear",
		"min": 0.0, "max": 400.0, "step": 5.0, "default": 0.0, "unit": "mm",
		"spec_field": "rear_tire_width_mm", "preset_key": "rear_tire_width_mm",
		"tooltip": "Section width: the 180 in 180/55-17. 0 uses the model's stock size. The rear size also sets the rolling radius, so it changes road speed and gearing.",
	},
	"rear_tire_aspect": {
		"label": "Rear aspect ratio (%)", "type": "spin", "category": "Running gear",
		"min": 20.0, "max": 100.0, "step": 0.1, "default": 70.0,
		"spec_field": "rear_tire_aspect", "preset_key": "rear_tire_aspect",
		"tooltip": "Sidewall height as a share of the width: the 55 in 180/55-17. The rear size also sets the rolling radius, so it changes road speed and gearing.",
	},
	"rear_rim": {
		"label": "Rear rim diameter (in)", "type": "spin", "category": "Running gear",
		"min": 8.0, "max": 23.0, "step": 0.5, "default": 17.0,
		"spec_field": "rear_rim_in", "preset_key": "rear_rim_in",
		"tooltip": "Wheel diameter at the bead seat: the 17 in 180/55-17. The rear size also sets the rolling radius, so it changes road speed and gearing.",
	},
	"engine_rise": {
		"label": "Engine height (mm)", "type": "spin", "category": "Chassis",
		"min": -100.0, "max": 250.0, "step": 1.0, "default": 0.0, "unit": "mm",
		"spec_field": "engine_rise_mm", "preset_key": "engine_rise_mm",
		"tooltip": "Drawing only. Moves the whole engine and gearbox up or down in the frame.",
	},
	"pivot_rise": {
		"label": "Pivot height (mm)", "type": "spin", "category": "Chassis",
		"min": -100.0, "max": 100.0, "step": 1.0, "default": 0.0, "unit": "mm",
		"spec_field": "pivot_rise_mm", "preset_key": "pivot_rise_mm",
		"tooltip": "Drawing only. Moves the swingarm pivot up or down from its place behind the gearbox.",
	},
	"pivot_back": {
		"label": "Pivot setback (mm)", "type": "spin", "category": "Chassis",
		"min": -100.0, "max": 100.0, "step": 0.1, "default": 0.0, "unit": "mm",
		"spec_field": "pivot_back_mm", "preset_key": "pivot_back_mm",
		"tooltip": "Drawing only. Moves the swingarm pivot back; the arm gets shorter, the axle stays.",
	},
	"frame_leg_tilt": {
		"label": "Frame leg angle (°)", "type": "spin", "category": "Chassis",
		"min": -30.0, "max": 30.0, "step": 0.5, "default": 0.0, "unit": "°",
		"spec_field": "frame_leg_tilt_deg", "preset_key": "frame_leg_tilt_deg",
		"tooltip": "Drawing only. Turns the frame's rear legs about the pivot on a bike with chain-window arms; positive leans the top back.",
	},
	"rake": {
		"label": "Steering rake (°)", "type": "spin", "category": "Chassis",
		"min": 0.0, "max": 45.0, "step": 0.01, "default": 0.0, "unit": "°",
		"search": "fork angle steering head angle",
		"spec_field": "rake_deg", "preset_key": "rake_deg",
		"tooltip": "Drawing only. Steering angle from vertical; 0 uses the fork's own.",
	},
	"frame_style": {
		"label": "Frame type", "type": "option", "category": "Chassis",
		"items": ["standard", "twin_spar", "deltabox", "deltabox_r1", "beam", "trellis", "trellis_plate", "truss", "truss_cbr250rr", "diamond", "backbone", "double_cradle", "backbone_cradle", "perimeter_cradle", "monocoque", "front_frame"], "default_index": 0,
		"search": "chassis chatc frame",
		"spec_field": "frame_style", "preset_key": "frame_style",
		"tooltip": "Choose the main frame: aluminium spars, steel trellis or tube frames, a cradle under the engine, or a monocoque box. Appearance only: no simulated number changes.",
	},
	"seat_style": {
		"label": "Seat and tail", "type": "option", "category": "Vehicle",
		"items": ["bike_seat", "sport_tail", "naked_tail", "classic_seat", "cruiser_seat", "utility_seat"], "default_index": 0,
		"spec_field": "seat_style", "preset_key": "seat_style",
		"tooltip": "Choose the seat and tail shape on any bike; the seat height stays the bike's. Appearance only: no simulated number changes.",
	},
	"rear_suspension": {
		"label": "Rear suspension", "type": "option", "category": "Chassis",
		"items": ["link", "frame_rocker", "horizontal_back_link", "twin_shock"], "default_index": 0,
		"spec_field": "rear_suspension", "preset_key": "rear_suspension",
		"tooltip": "Choose how the rear shock is mounted, or a shock on each side. Appearance only: no simulated number changes.",
	},
	"chain_side": {
		"label": "Chain side", "type": "option", "category": "Vehicle",
		"items": ["left", "right"], "default_index": 0,
		"spec_field": "chain_side", "preset_key": "chain_side",
		"tooltip": "Which side of the rider the chain, swingarm and (single-sided) rear brake sit on. Left is how the model draws every bike by default. Appearance only: no simulated number changes.",
	},
	"cam_drive_style": {
		"label": "Cam drive model", "type": "option", "category": "Valvetrain",
		"items": ["chain", "belt"], "default_index": 0,
		"spec_field": "cam_drive_style", "preset_key": "cam_drive_style",
		"tooltip": "Visual drive for the four-stroke camshafts.",
	},
	"cam_layout": {
		"label": "Cam layout", "type": "option", "category": "Valvetrain",
		"items": ["dohc", "sohc", "ohv"], "default_index": 0,
		"spec_field": "cam_layout", "preset_key": "cam_layout",
		"tooltip": "DOHC: a camshaft over each valve group. SOHC: one camshaft on the bank centreline, a rocker per valve. OHV: camshafts in the block, pushrods and rockers. Valve timing and lift do not change.",
	},
	"bank_angle": {
		"label": "Bank angle (°)",
		"type": "spin",
		"category": "Engine",
		"min": 1.0, "max": 180.0, "step": 1.0, "default": 90.0,
		"unit": "°",
		"spec_field": "bank_angle",
		"preset_key": "bank_angle",
		"tooltip": "Angle between cylinder banks.",
	},
	"shared_pins": {
		"label": "Crank pins",
		"type": "option",
		"category": "Engine",
		"items": ["One per cylinder (dual-pin)", "One shared per opposite pair (single-pin)"],
		"default_index": 0,
		"spec_field": "shared_v_crankpins",
		"preset_key": "shared_v_crankpins",
		"tooltip": "How the con-rods sit on the crank. One pin per cylinder is a dual-pin crank. One pin shared by the two cylinders opposite each other in the V is a single-pin crank (Harley's knife-and-fork rods), and in a V4 each pair's own pin is then offset from the other pair's - a split crankpin, as on the Panigale V4. A 45 degree V-twin on one shared pin fires 315/405 degrees, the Harley beat; with a pin each it fires 360/360.",
	},
	"pin_sep": {
		"label": "Crank pin separation (°)",
		"type": "spin",
		"category": "Engine",
		"min": 0.0, "max": 360.0, "step": 1.0, "default": 0.0,
		"unit": "°",
		"spec_field": "crank_pin_sep_deg",
		"preset_key": "crank_pin_sep_deg",
		"tooltip": "Degrees between the two crank pins of an unshared pair. The second cylinder fires bank_angle minus this after the first: 0 means the journals are aligned and it fires exactly like a shared pin; separating them by the bank angle makes both fire together (even 360). Honda's 45 degree dual-pin Shadow 750 used 180 - 2 x bank = 90 degrees, for primary balance rather than timing.",
	},
	"twin": {
		"label": "Crank pin",
		"type": "option",
		"category": "Engine",
		"items": ["360", "270", "180", "Custom"],
		"default_index": 0,
		"spec_field": "twin_pin_deg",
		"preset_key": "twin_pin_deg",
		"tooltip": "Crank pin angle, 2-cylinder inline only.",
	},
	"custom_pin": {
		"label": "Custom pin (°)",
		"type": "spin",
		"category": "Engine",
		"min": 1.0, "max": 359.0, "step": 1.0, "default": 270.0,
		"unit": "°",
		"spec_field": "twin_pin_deg",
		"preset_key": "twin_pin_deg",
		"tooltip": "Custom crank pin angle when Crank pin is set to Custom.",
	},
	"crank": {
		"label": "Crank",
		"type": "special",
		"category": "Engine",
		"tooltip": "Crank firing configuration.",
	},
	"firing_order": {
		"label": "Firing order",
		"type": "special",
		"category": "Engine",
		"tooltip": "Cylinder numbers in firing order. Applying reassigns the selected firing angles to those cylinders.",
	},

	# ---------- Intake and fuel page ----------
	"intake_valve_mm": {
		"label": "Intake valve (mm)",
		"type": "spin",
		"category": "Intake and fuel",
		"min": 0.5, "max": 60.0, "step": 0.1, "default": 20.0, # presets give heads like 23.6 and 40.2
		"unit": "mm",
		"spec_field": "intake_valve_mm",
		"preset_key": "intake_valve_mm",
		"tooltip": "Intake valve head diameter. Sets the largest flow area. Four-stroke only.",
	},
	"runner_length_m": {
		"label": "Runner length (m)",
		"type": "spin",
		"category": "Intake and fuel",
		"min": 0.01, "max": 1.0, "step": 0.001, "default": 0.25, # a millimetre: presets give runner lengths like 0.257, and a coarser step moves the intake tuning
		"unit": "m",
		"spec_field": "runner_length_m",
		"preset_key": "runner_length_m",
		"tooltip": "Throttle body to valve. A shorter runner holds its fill to a higher rpm. Four-stroke only.",
	},
	"throttle_bore_mm": {
		"label": "Throttle bore (mm)", "type": "spin", "category": "Intake and fuel",
		"min": 1.0, "max": 150.0, "step": 0.1, "default": 30.0,
		"spec_field": "throttle_bore_mm", "preset_key": "throttle_bore_mm",
		"tooltip": "Diameter of each butterfly. Sets available throttle area and the drawn body bore.",
	},
	"runner_bore_mm": {
		"label": "Runner bore (mm)", "type": "spin", "category": "Intake and fuel",
		"min": 0.0, "max": 100.0, "step": 0.1, "default": 0.0,
		"spec_field": "runner_bore_mm", "preset_key": "runner_bore_mm",
		"tooltip": "Equivalent bore of the runner. 0 keeps the simulator’s default runner area.",
	},
	"intake_display": {
		"label": "Inlet assembly",
		"type": "option",
		"category": "Intake and fuel",
		"items": ["stock", "velocity_stack", "side_cleaner"],
		"default_index": 0,
		"spec_field": "intake_display",
		"preset_key": "intake_display",
		"tooltip": "Open stacks replace the factory airbox and ram-air duct. The round side cleaner fits naturally aspirated V twins.",
	},
	"stack_length": {
		"label": "Stack length (mm)",
		"type": "spin",
		"category": "Intake and fuel",
		"min": 1.0, "max": 200.0, "step": 1.0, "default": 70.0,
		"unit": "mm",
		"spec_field": "velocity_stack_length_mm",
		"preset_key": "velocity_stack_length_mm",
		"tooltip": "Exposed trumpet length in the model. Change runner length to tune the simulated intake path.",
	},
	"fuel": {
		"label": "Fuel",
		"type": "option",
		"category": "Intake and fuel",
		"items": [],
		"default_index": 0,
		"spec_field": "fuel",
		"preset_key": "fuel",
		"tooltip": "Higher RON resists knock, so the ignition can run more advance.",
	},
	"lambda": {
		"label": "Mixture λ",
		"type": "spin",
		"category": "Intake and fuel",
		"min": 0.1, "max": 1.4, "step": 0.01, "default": 1.0,
		"unit": "",
		"spec_field": "lambda_target",
		"preset_key": "lambda_target",
		"tooltip": "1.0 = stoichiometric",
	},

	# ---------- Valvetrain page ----------
	"in_dur": {
		"label": "Intake duration",
		"type": "spin",
		"category": "Valvetrain",
		"min": 1.0, "max": 300.0, "step": 0.5, "default": 240.0,
		"unit": "°",
		"spec_field": "intake_duration_deg",
		"preset_key": "intake_duration_deg",
		"tooltip": "Crank degrees the intake valve is open.",
	},
	"in_lift": {
		"label": "Intake lift (mm)",
		"type": "spin",
		"category": "Valvetrain",
		"min": 0.1, "max": 15.0, "step": 0.01, "default": 6.0,
		"unit": "mm",
		"spec_field": "intake_lift_mm",
		"preset_key": "intake_lift_mm",
		"tooltip": "Intake valve lift.",
	},
	"in_centre": {
		"label": "Intake centre",
		"type": "spin",
		"category": "Valvetrain",
		"min": 360.0, "max": 600.0, "step": 1.0, "default": 470.0,
		"allow_lesser": true,
		"unit": "°",
		"spec_field": "intake_centre_deg",
		"preset_key": "intake_centre_deg",
		"tooltip": "Where the intake event is centred, after firing top dead centre.",
	},
	"ex_dur": {
		"label": "Exhaust duration",
		"type": "spin",
		"category": "Valvetrain",
		"min": 1.0, "max": 300.0, "step": 0.5, "default": 230.0,
		"unit": "°",
		"spec_field": "exhaust_duration_deg",
		"preset_key": "exhaust_duration_deg",
		"tooltip": "Crank degrees the exhaust valve is open.",
	},
	"ex_lift": {
		"label": "Exhaust lift (mm)",
		"type": "spin",
		"category": "Valvetrain",
		"min": 0.1, "max": 15.0, "step": 0.01, "default": 5.0,
		"unit": "mm",
		"spec_field": "exhaust_lift_mm",
		"preset_key": "exhaust_lift_mm",
		"tooltip": "Exhaust valve lift.",
	},
	"ex_centre": {
		"label": "Exhaust centre",
		"type": "spin",
		"category": "Valvetrain",
		"min": 120.0, "max": 360.0, "step": 1.0, "default": 255.0,
		"allow_lesser": true,
		"unit": "°",
		"spec_field": "exhaust_centre_deg",
		"preset_key": "exhaust_centre_deg",
		"tooltip": "Where the exhaust event is centred, after firing top dead centre.",
	},

	# ---------- Ignition page ----------
	"timing": {
		"label": "Timing (deg)",
		"type": "spin",
		"category": "Ignition",
		"min": -10.0, "max": 10.0, "step": 0.5, "default": 0.0,
		"allow_lesser": true,
		"unit": "°",
		"spec_field": "ignition_offset_deg",
		"preset_key": "ignition_offset_deg",
		"tooltip": "Advance (+) or retard (-) from the engine's timing map.",
	},
	"idle": {
		"label": "Idle speed (rpm)",
		"type": "spin",
		"category": "Ignition",
		"min": 0.0, "max": 6000.0, "step": 10.0, "default": 1200.0,
		"unit": "rpm",
		"spec_field": "idle_target_rpm",
		"preset_key": "idle_target_rpm",
		"tooltip": "The rpm the ECU holds at idle with the throttle closed.",
	},
	"power_mode": {
		"label": "Power mode",
		"type": "option",
		"category": "Ignition",
		"items": ["F", "M", "L"],
		"default_index": 0,
		"spec_field": "power_mode",
		"preset_key": "power_mode",
		"tooltip": "F = Full power, M = Mid (softer), L = Low (rain/eco).",
	},

	# ---------- Forced induction page ----------
	"boost_ratio": {
		"label": "Max boost ratio",
		"type": "spin",
		"category": "Forced induction",
		"min": 1.0, "max": 3.0, "step": 0.01, "default": 1.0,
		"unit": "",
		"spec_field": "max_boost_ratio",
		"preset_key": "max_boost_ratio",
		"tooltip": "Highest boost: absolute pressure after the compressor divided by the pressure before it.",
	},
	"boost_time": {
		"label": "Boost response (s)",
		"type": "spin",
		"category": "Forced induction",
		"min": 0.01, "max": 5.0, "step": 0.01, "default": 0.6,
		"unit": "s",
		"spec_field": "boost_spool_time",
		"preset_key": "boost_spool_time",
		"tooltip": "Time the boost takes to follow the throttle.",
	},
	"compressor_battery": {
		"label": "Battery (Wh)",
		"type": "spin",
		"category": "Forced induction",
		"min": 0.0, "max": 500.0, "step": 1.0, "default": 40.0, # zero is a real value: an engine without an electric compressor has no battery
		"unit": "Wh",
		"spec_field": "compressor_battery_wh",
		"preset_key": "compressor_battery_wh",
		"tooltip": "Energy the electric compressor's battery holds. Estimated: Honda has not published the V3R's.",
	},
	"compressor_power": {
		"label": "Compressor (W)",
		"type": "spin",
		"category": "Forced induction",
		"min": 0.0, "max": 10000.0, "step": 50.0, "default": 2000.0,
		"unit": "W",
		"spec_field": "compressor_power_w",
		"preset_key": "compressor_power_w",
		"tooltip": "Power the electric compressor draws at full load. Estimated: Honda has not published the V3R's.",
	},
	"compressor_charge": {
		"label": "Charging (W)",
		"type": "spin",
		"category": "Forced induction",
		"min": 0.0, "max": 10000.0, "step": 50.0, "default": 1000.0,
		"unit": "W",
		"spec_field": "compressor_charge_w",
		"preset_key": "compressor_charge_w",
		"tooltip": "Power that recharges the electric compressor's battery. Estimated: Honda has not published the V3R's.",
	},

	# ---------- Rider aids page ----------
	"qs_enabled": {
		"label": "Quickshifter",
		"type": "toggle",
		"category": "Rider aids",
		"default": false,
		"spec_field": "quickshifter",
		"preset_key": "quickshifter",
		"tooltip": "Shift without the clutch: the ignition cuts for a moment on the way up, the throttle blips on the way down.",
	},
	"qs_min_rpm": {
		"label": "Upshift from (rpm)",
		"type": "spin",
		"category": "Rider aids",
		"search": "quickshifter",
		"min": 1000.0, "max": 8000.0, "step": 100.0, "default": 3000.0,
		"unit": "rpm",
		"spec_field": "quickshifter_min_rpm",
		"preset_key": "quickshifter_min_rpm",
		"tooltip": "Below this engine speed the quickshifter does not cut the ignition for an upshift.",
	},
	"qs_down": {
		"label": "Auto-blip down",
		"type": "toggle",
		"category": "Rider aids",
		"search": "quickshifter",
		"default": true,
		"spec_field": "quickshifter_down",
		"preset_key": "quickshifter_down",
		"tooltip": "Clutchless downshifts with a throttle blip. Off: the quickshifter only works on upshifts.",
	},
	"qs_sensitivity": {
		"label": "Shift force",
		"search": "quickshifter",
		"type": "spin",
		"category": "Rider aids",
		"min": 0.0, "max": 1.0, "step": 0.05, "default": 0.7,
		"unit": "",
		"spec_field": "quickshifter_sensitivity",
		"preset_key": "quickshifter_sensitivity",
		"tooltip": "How firm a press the shifter needs before it shifts.",
	},
	"qs_cut_base": {
		"label": "Base Cut (ms)",
		"search": "quickshifter",
		"type": "spin",
		"category": "Rider aids",
		"min": 0.0, "max": 100.0, "step": 5.0, "default": 50.0,
		"unit": "ms",
		"spec_field": "quickshifter_cut_time",
		"preset_key": "quickshifter_cut_time",
		"tooltip": "Base ignition cut duration at low RPM.",
	},
	"qs_blip_time": {
		"label": "Downshift Blip (ms)",
		"search": "quickshifter",
		"type": "spin",
		"category": "Rider aids",
		"min": 0.0, "max": 200.0, "step": 10.0, "default": 80.0,
		"unit": "ms",
		"spec_field": "quickshifter_blip_time",
		"preset_key": "quickshifter_blip_time",
		"tooltip": "Throttle blip duration for clutchless downshift.",
	},
	"qs_blip_throttle": {
		"label": "Blip throttle",
		"search": "quickshifter",
		"type": "spin",
		"category": "Rider aids",
		"min": 0.0, "max": 0.5, "step": 0.05, "default": 0.3,
		"unit": "",
		"spec_field": "quickshifter_blip_throttle",
		"preset_key": "quickshifter_blip_throttle",
		"tooltip": "How far the blip opens the throttle: 0.3 is 30%.",
	},
	"qs_flat_shift": {
		"label": "Flat Shift",
		"search": "quickshifter",
		"type": "toggle",
		"category": "Rider aids",
		"default": false,
		"spec_field": "quickshifter_flat_shift",
		"preset_key": "quickshifter_flat_shift",
		"tooltip": "Hold throttle cracked during upshift for faster shifts.",
	},
	"launch_control": {
		"label": "Launch control",
		"type": "toggle",
		"category": "Rider aids",
		"default": false,
		"spec_field": "launch_control",
		"preset_key": "launch_control",
		"tooltip": "Holds launch RPM while the clutch is pulled and throttle is high.",
	},
	"launch_rpm": {
		"label": "Launch target (rpm)",
		"search": "launch control",
		"type": "spin",
		"category": "Rider aids",
		"min": 1000.0, "max": 25000.0, "step": 100.0, "default": 8000.0,
		"unit": "rpm",
		"spec_field": "launch_rpm",
		"preset_key": "launch_rpm",
		"tooltip": "Engine speed launch control holds while the throttle is open and the clutch is pulled. The redline caps it at 95%.",
	},
	"launch_cut_rpm": {
		"label": "Launch cut-off (rpm)",
		"search": "launch control",
		"type": "spin",
		"category": "Rider aids",
		"min": 0.0, "max": 25000.0, "step": 100.0, "default": 0.0,
		"unit": "rpm",
		"spec_field": "launch_cut_rpm",
		"preset_key": "launch_cut_rpm",
		"tooltip": "Fuel cuts above this engine speed during a launch. 0 = 1% over the launch target.",
	},
	"launch_resume_rpm": {
		"label": "Launch resume (rpm)",
		"search": "launch control",
		"type": "spin",
		"category": "Rider aids",
		"min": 0.0, "max": 25000.0, "step": 100.0, "default": 0.0,
		"unit": "rpm",
		"spec_field": "launch_resume_rpm",
		"preset_key": "launch_resume_rpm",
		"tooltip": "Fuel returns below this engine speed after a launch cut. 0 = 1% under the launch target.",
	},
	"launch_cut_time": {
		"label": "Fuel cut hold (ms)",
		"search": "launch control",
		"type": "spin",
		"category": "Rider aids",
		"min": 0.0, "max": 1000.0, "step": 10.0, "default": 0.0,
		"unit": "ms",
		"spec_field": "launch_cut_time",
		"preset_key": "launch_cut_time",
		"tooltip": "Minimum time the fuel stays cut once the launch cut-off is crossed. 0 = the cut ends as soon as the rpm falls below the resume point.",
	},
	"slipper_clutch": {
		"label": "Slipper clutch",
		"type": "toggle",
		"category": "Rider aids",
		"default": false,
		"spec_field": "slipper_clutch",
		"preset_key": "slipper_clutch",
		"tooltip": "Slipper clutch: reduces clutch capacity during engine braking.",
	},
	"abs_enabled": {
		"label": "ABS",
		"type": "toggle",
		"category": "Rider aids",
		"default": false,
		"spec_field": "abs_enabled",
		"preset_key": "abs_enabled",
		"tooltip": "Anti-lock braking: modulates the caliper so the wheel stays near peak grip instead of locking.",
		"visible_when": "wheel_aids_available",
	},
	"traction_control_enabled": {
		"label": "Traction control",
		"type": "toggle",
		"category": "Rider aids",
		"default": false,
		"spec_field": "traction_control_enabled",
		"preset_key": "traction_control_enabled",
		"tooltip": "Traction control: trims the throttle and cuts spark when the rear wheel spins. It waits until the clutch is home so it does not stall a launch.",
		"visible_when": "wheel_aids_available",
	},

	# ---------- Vehicle page ----------
	"redline": {
		"label": "Redline (rpm)",
		"type": "spin",
		"category": "Vehicle",
		"min": 100.0, "max": 25000.0, "step": 50.0, "default": 10600.0,
		"unit": "rpm",
		"spec_field": "redline_rpm",
		"preset_key": "redline_rpm",
		"tooltip": "Fuel cut rpm. Torque drops to zero above this.",
	},
	"flywheel": {
		"label": "Flywheel (kg)",
		"type": "spin",
		"category": "Vehicle",
		"min": 0.01, "max": 50.0, "step": 0.01, "default": 2.5,
		"unit": "kg",
		"spec_field": "flywheel_kg",
		"preset_key": "flywheel_kg",
		"tooltip": "Flywheel mass in kg.",
	},
	"flywheel_r": {
		"label": "Flywheel radius (mm)",
		"type": "spin",
		"category": "Vehicle",
		"min": 1.0, "max": 300.0, "step": 0.1, "default": 75.0,
		"unit": "mm",
		"spec_field": "flywheel_radius_mm",
		"preset_key": "flywheel_radius_mm",
		"tooltip": "Outer radius; the simulator approximates inertia as half the mass times radius squared.",
	},
	"flywheel_width": {
		"label": "Flywheel width (mm)", "type": "spin", "category": "Vehicle",
		"min": 0.5, "max": 120.0, "step": 0.5, "default": 35.0,
		"spec_field": "flywheel_width_mm", "preset_key": "flywheel_width_mm",
		"tooltip": "Axial width of the flywheel. Visual only.",
	},
	"flywheel_rim": {
		"label": "Flywheel rim thickness (%)", "type": "spin", "category": "Vehicle",
		"min": 0.0, "max": 20.0, "step": 1.0, "default": 10.0,
		"spec_field": "flywheel_rim_percent", "preset_key": "flywheel_rim_percent",
		"tooltip": "Rim thickness as a percentage of radius. Visual only.",
	},
	"flywheel_holes": {
		"label": "Flywheel holes", "type": "spin", "category": "Vehicle",
		"min": 0.0, "max": 8.0, "step": 1.0, "default": 5.0,
		"spec_field": "flywheel_holes", "preset_key": "flywheel_holes",
		"tooltip": "Number of lightening holes. Visual only.",
	},
	"flywheel_hole_size": {
		"label": "Flywheel hole diameter (%)", "type": "spin", "category": "Vehicle",
		"min": 0.0, "max": 28.0, "step": 1.0, "default": 24.0,
		"spec_field": "flywheel_hole_percent", "preset_key": "flywheel_hole_percent",
		"tooltip": "Hole diameter as a percentage of flywheel radius. Visual only.",
	},
	"flywheel_bore": {
		"label": "Flywheel bore diameter (%)", "type": "spin", "category": "Vehicle",
		"min": 0.0, "max": 30.0, "step": 1.0, "default": 16.0,
		"spec_field": "flywheel_bore_percent", "preset_key": "flywheel_bore_percent",
		"tooltip": "Centre bore diameter as a percentage of flywheel radius. Visual only.",
	},
	"speed_limit_enabled": {
		"label": "Speed limit",
		"type": "toggle",
		"category": "Vehicle",
		"default": false,
		"spec_field": "speed_limit_enabled",
		"preset_key": "speed_limit_enabled",
		"tooltip": "Enable electronic speed limiter.",
	},
	"speed_limit_kmh": {
		"label": "Limit (km/h)",
		"type": "spin",
		"category": "Vehicle",
		"min": 1.0, "max": 400.0, "step": 1.0, "default": 300.0,
		"unit": "km/h",
		"spec_field": "speed_limit_kmh",
		"preset_key": "speed_limit_kmh",
		"tooltip": "Speed limiter threshold.",
	},

	# ---------- Exhaust page ----------
	"header": {
		"label": "Header layout",
		"type": "option",
		"category": "Exhaust",
		"items": ["stock", "4-1", "4-2-1"],
		"default_index": 0,
		"spec_field": "header",
		"preset_key": "header",
		"tooltip": "How the four header pipes join.",
	},
	"header_primary_mm": {
		"label": "Header pipe diameter (mm)",
		"type": "spin",
		"category": "Exhaust",
		"min": 0.0, "max": 70.0, "step": 0.1,
		"default": 0.0,
		"spec_field": "header_primary_mm",
		"preset_key": "header_primary_mm",
		"tooltip": "Bore of each pipe at the exhaust port. 0 = 32 mm. The bikes' values are seller or similar-bike estimates, not OEM measurements.",
	},
	"exhaust_route": {
		"label": "Muffler position", "type": "option", "category": "Exhaust",
		"items": ["side", "underbody", "ducati_box"], "default_index": 0,
		"spec_field": "exhaust_route", "preset_key": "exhaust_route",
		"tooltip": "Four-stroke bikes can carry a raised side can or a low chamber with a short outlet. Manual placement takes priority.",
	},
	"exhaust_header_model": {
		"label": "Header set", "type": "option", "category": "Exhaust",
		"default_index": 0, "spec_field": "exhaust_header_model", "preset_key": "exhaust_header_model",
	},
	"exhaust_catalyst_model": {
		"label": "Catalyst model", "type": "option", "category": "Exhaust",
		"items": ["auto", "standard", "r1m"], "default_index": 0,
		"spec_field": "exhaust_catalyst_model", "preset_key": "exhaust_catalyst_model",
	},
	"underbody_joint": {
		"label": "Under-engine joint", "type": "option", "category": "Exhaust",
		"items": ["separate", "integrated"], "default_index": 0,
		"spec_field": "underbody_joint", "preset_key": "underbody_joint",
		"tooltip": "Connect the under-engine chamber directly to the catalyst or use a separate mid-pipe. Requires a catalyst and automatic placement.",
	},
	"collector_mm": {
		"label": "Collector diameter (mm)",
		"type": "spin",
		"category": "Exhaust",
		"min": 0.0, "max": 100.0, "step": 1.0,
		"default": 0.0,
		"spec_field": "collector_mm",
		"preset_key": "collector_mm",
		"tooltip": "Collector and mid-pipe diameter. 0 = scaled from the primary pipe.",
	},
	"collector_back_mm": {
		"label": "Extra header length (mm)",
		"type": "spin",
		"category": "Exhaust",
		"min": 0.0, "max": 600.0, "step": 1.0,
		"default": 0.0,
		"spec_field": "collector_back_mm",
		"preset_key": "collector_back_mm",
		"tooltip": "Moves the merge rearward, so the headers get longer.",
	},
	"catalyst_length_mm": {
		"label": "Catalyst length (mm)",
		"type": "spin",
		"category": "Exhaust",
		"min": 0.0, "max": 400.0, "step": 1.0,
		"default": 0.0,
		"spec_field": "catalyst_length_mm",
		"preset_key": "catalyst_length_mm",
		"tooltip": "0 = the standard size for this layout (60 to 155 mm).",
	},
	"muffler_length_mm": {
		"label": "Muffler length (mm)",
		"type": "spin",
		"category": "Exhaust",
		"min": 0.0, "max": 700.0, "step": 1.0,
		"default": 0.0,
		"spec_field": "muffler_length_mm",
		"preset_key": "muffler_length_mm",
		"tooltip": "0 = the muffler type's own length.",
	},
	"muffler_diameter_mm": {
		"label": "Muffler diameter (mm)",
		"type": "spin",
		"category": "Exhaust",
		"min": 0.0, "max": 200.0, "step": 0.1,
		"default": 0.0,
		"spec_field": "muffler_diameter_mm",
		"preset_key": "muffler_diameter_mm",
		"tooltip": "0 = the muffler type's own diameter.",
	},
	"exhaust_tail_mm": {
		"label": "Outlet diameter (mm)",
		"type": "spin",
		"category": "Exhaust",
		"min": 0.0, "max": 90.0, "step": 0.1,
		"default": 0.0,
		"spec_field": "exhaust_tail_mm",
		"preset_key": "exhaust_tail_mm",
		"tooltip": "0 = 56 mm.",
	},
	"db_killer_mm": {
		"label": "DB killer bore (mm)",
		"type": "spin",
		"category": "Exhaust",
		"min": 0.0, "max": 90.0, "step": 0.1,
		"default": 0.0,
		"spec_field": "db_killer_mm",
		"preset_key": "db_killer_mm",
		"tooltip": "Inside diameter of the insert. 0 = 26 mm. Smaller is quieter and chokes more.",
	},
	"exhaust_outlets": {
		"label": "Number of mufflers",
		"type": "option",
		"category": "Exhaust",
		"items": ["by_count", "single", "twin"],
		"default_index": 0,
		"spec_field": "exhaust_outlets",
		"preset_key": "exhaust_outlets",
		"tooltip": "Choose one or two mufflers. Auto uses two on an inline six.",
	},
	"catalytic_converter": {
		"label": "Catalytic converter",
		"type": "toggle",
		"words": ["Deleted", "Fitted"],
		"category": "Exhaust",
		"default": true,
		"spec_field": "catalytic_converter",
		"preset_key": "catalytic_converter",
		"tooltip": "Off = catalytic delete: the catalyst is removed and a plain pipe takes its place. Changes backpressure and sound.",
	},
	"db_killer": {
		"label": "DB killer",
		"type": "toggle",
		"words": ["Removed", "Fitted"],
		"category": "Exhaust",
		"default": false,
		"spec_field": "db_killer",
		"preset_key": "db_killer",
		"tooltip": "A baffle insert in the muffler outlet. Fitted: quieter, with more back pressure.",
	},
	"muffler_style": {
		"label": "Muffler type",
		"type": "option",
		"category": "Exhaust",
		"items": ["stock", "sport", "short", "chambered", "straight", "megaphone", "none", "r1m"],
		"default_index": 0,
		"spec_field": "muffler_style",
		"preset_key": "muffler_style",
		"tooltip": "Estimated four-stroke muffler shapes and lengths; two-stroke expansion chambers are unchanged.",
	},

	# ---------- Sound page ----------
	"sound_valvetrain": {
		"label": "Valvetrain",
		"type": "spin",
		"category": "Sound",
		"min": 0.0, "max": 2.0, "step": 0.01, "default": 0.4,
		"unit": "",
		"spec_field": "snd_valvetrain",
		"preset_key": "snd_valvetrain",
		"tooltip": "Cam/valve gear whine volume.",
	},
	"sound_mechanical": {
		"label": "Mechanical",
		"type": "spin",
		"category": "Sound",
		"min": 0.0, "max": 2.0, "step": 0.01, "default": 0.5,
		"unit": "",
		"spec_field": "snd_mechanical",
		"preset_key": "snd_mechanical",
		"tooltip": "Crank/rod/piston mechanical noise.",
	},
	"sound_gear_whine": {
		"label": "Gear whine",
		"type": "spin",
		"category": "Sound",
		"min": 0.0, "max": 2.0, "step": 0.01, "default": 0.3,
		"unit": "",
		"spec_field": "snd_gear_whine",
		"preset_key": "snd_gear_whine",
		"tooltip": "Straight-cut gear whine volume.",
	},
	"sound_driveline": {
		"label": "Driveline",
		"type": "spin",
		"category": "Sound",
		"min": 0.0, "max": 2.0, "step": 0.01, "default": 0.2,
		"unit": "",
		"spec_field": "snd_driveline",
		"preset_key": "snd_driveline",
		"tooltip": "Chain/shaft drone.",
	},
	"sound_turbo": {
		"label": "Turbo",
		"type": "spin",
		"category": "Sound",
		"min": 0.0, "max": 2.0, "step": 0.01, "default": 0.3,
		"unit": "",
		"spec_field": "snd_turbo",
		"preset_key": "snd_turbo",
		"tooltip": "Compressor whine and wastegate.",
	},
	"sound_knock": {
		"label": "Knock",
		"type": "spin",
		"category": "Sound",
		"min": 0.0, "max": 2.0, "step": 0.01, "default": 0.2,
		"unit": "",
		"spec_field": "snd_knock",
		"preset_key": "snd_knock",
		"tooltip": "Detonation ping volume.",
	},
	"sound_intake": {
		"label": "Intake",
		"type": "spin",
		"category": "Sound",
		"min": 0.0, "max": 2.0, "step": 0.01, "default": 1.0,
		"unit": "",
		"spec_field": "snd_intake",
		"preset_key": "snd_intake",
		"tooltip": "Level of the intake pulses radiated through the airbox.",
	},
	"sound_mic_exhaust_m": {
		"label": "Mic: exhaust",
		"type": "spin",
		"category": "Sound",
		"min": 0.0, "max": 3.0, "step": 0.05, "default": 0.0,
		"unit": "m",
		"spec_field": "sound_mic_exhaust_m",
		"preset_key": "snd_mic_exhaust_m",
		"tooltip": "Microphone distance from the tailpipe mouth. 0 keeps the normal listener position (1.1 m); closer is louder against the engine.",
	},
	"sound_mic_engine_m": {
		"label": "Mic: engine",
		"type": "spin",
		"category": "Sound",
		"min": 0.0, "max": 3.0, "step": 0.05, "default": 0.0,
		"unit": "m",
		"spec_field": "sound_mic_engine_m",
		"preset_key": "snd_mic_engine_m",
		"tooltip": "Microphone distance from the engine (intake, valve gear, mechanical, driveline). 0 keeps the normal listener position; 0.15 is a mic held against the engine.",
	},
}

# Fuel labels come from FuelTank at runtime; the option is filled by set_fuel_items.
static var _fuel_items: Array = []

static func set_fuel_items(items: Array) -> void:
	_fuel_items = items.duplicate()

static func get_fuel_items() -> Array:
	return _fuel_items.duplicate()

# Look up a control definition by key.
static func get_def(key: String) -> Dictionary:
	if CONTROLS.has(key):
		var definition: Dictionary = CONTROLS[key]
		if EXHAUST_LIBRARY.COMPONENT_FOLDERS.has(key):
			definition = definition.duplicate()
			definition["items"] = EXHAUST_LIBRARY.labels(key).keys()
		return definition
	push_error("PanelSchema: unknown key: " + key)
	return {}

# Check if a control key exists.
static func has(key: String) -> bool:
	return CONTROLS.has(key)

# True when a control only shows under a condition (e.g. wheel aids).
static func is_visible_conditional(key: String) -> bool:
	return CONTROLS.has(key) and CONTROLS[key].has("visible_when")

static func visible_condition(key: String) -> String:
	return str(CONTROLS.get(key, {}).get("visible_when", ""))

# All control keys.
static func all_keys() -> Array[String]:
	var keys: Array[String] = []
	keys.assign(CONTROLS.keys())
	return keys

# Keys belonging to a category.
static func get_category_keys(category: String) -> Array[String]:
	var keys: Array[String] = []
	if CATEGORY_KEYS.has(category):
		keys.assign(CATEGORY_KEYS[category])
	return keys

# Plain vars that the preset restores but are not on screen.
static func get_plain_vars() -> Array[String]:
	return PLAIN_VARS

# Category list in tab order.
static func get_categories() -> Array[String]:
	return CATEGORIES

# Short tab labels.
static func get_category_tabs() -> Array[String]:
	return CATEGORY_TABS
