class_name Presets
extends RefCounted

# Engine presets loader. Each vehicle preset lives in its own JSON file under assets/engines/.
# Add a new .json file there with the preset data to register a preset.
# Schema: scripts/presets/schema.json

const ENGINES_DIR := "res://assets/engines/"
const EXHAUST_LIBRARY := preload("res://scripts/exhaust/exhaust_library.gd")

const VISUAL_FITMENT_FIELDS := [
	"intercooler_placement",
	"casting_profile",
	"exhaust_system_id", "exhaust_header_model", "exhaust_catalyst_model", "muffler_style", "exhaust_outlets", "catalytic_converter",
	"exhaust_route", "silencer_core", "underbody_joint", "underbody_volume_l", "header_balance_pipe", "exhaust_drop_mm",
	"block_model", "rod_model", "fork_model", "front_brake_model", "front_master_model", "rear_brake_model", "wheel_model", "tyre_model",
	"throttle_link_model", "clutch_link_model", "clutch_release_model", "clutch_spring_count", "clutch_bearing_mm", "clutch_washer_mm", "swingarm_style", "final_drive_chain_links",
	"final_drive_chain_size", "front_sprocket_teeth", "rear_sprocket_teeth",
	"frame_style", "frame_color", "seat_style", "rear_suspension", "fork_tube_mm", "fork_travel_mm", "rake_deg", "trail_mm",
	"mainshaft_back_mm", "mainshaft_rise_mm", "output_shaft_back_mm", "output_shaft_rise_mm",
	"engine_rise_mm", "pivot_rise_mm", "pivot_back_mm", "tank_back_mm", "header_drop_back_mm", "r1_exhaust", "r6_exhaust", "frame_leg_tilt_deg",
]

# Populate PRESETS at script load time (runs once when this script is first loaded)
static var PRESETS: Dictionary = _build_presets()

static func _build_presets() -> Dictionary:
	var dict := {}
	var dir = DirAccess.open(ENGINES_DIR)
	if dir == null:
		push_error("Failed to open engines directory: " + ENGINES_DIR)
		return dict
	
	dir.list_dir_begin()
	var fname = dir.get_next()
	while fname != "":
		if fname.ends_with(".json"):
			var path = ENGINES_DIR + fname
			var file := FileAccess.open(path, FileAccess.READ)
			if file == null:
				push_error("Failed to open preset: " + path)
			else:
				var json_str: String = file.get_as_text()
				file.close()
				var parsed: Variant = JSON.parse_string(json_str)
				if parsed is Dictionary:
					var data: Dictionary = parsed
					if _validate_preset(data, path):
						var flat := _flatten_preset(data)
						# Use stable ID from filename (without .json)
						var id: String = fname.get_basename()
						flat["id"] = id
						dict[id] = flat
					else:
						push_error("Preset validation failed for " + path)
				else:
					push_error("Invalid JSON in preset: " + path)
		fname = dir.get_next()
	return dict

static func _flatten_preset(data: Dictionary) -> Dictionary:
	var flat: Dictionary = {}
	if data.get("oe_parts") is Dictionary:
		flat["oe_parts"] = data["oe_parts"]
	# Copy display_name
	if data.has("display_name"):
		flat["display_name"] = data["display_name"]
	# Flatten geometry
	if data.has("geometry"):
		for key in data["geometry"]:
			flat[key] = data["geometry"][key]
	# Flatten valvetrain
	if data.has("valvetrain"):
		for key in data["valvetrain"]:
			flat[key] = data["valvetrain"][key]
	# Flatten drivetrain
	if data.has("drivetrain"):
		for key in data["drivetrain"]:
			flat[key] = data["drivetrain"][key]
	# Flatten ecu
	if data.has("ecu"):
		for key in data["ecu"]:
			flat[key] = data["ecu"][key]
	# Revision prevents an older server cache from undoing corrected factory data.
	if int(data.get("metadata", {}).get("revision", 0)) > 0:
		flat["preset_revision"] = int(data.metadata.revision)
	# Store raw ecu binary path for EngineSim
	if data.has("ecu") and data["ecu"].has("binary_path"):
		flat["ecu_binary"] = data["ecu"]["binary_path"]
	if data.has("exhaust_system"):
		var system_id := str(data["exhaust_system"])
		var values := EXHAUST_LIBRARY.system_values(system_id)
		if not values.is_empty():
			flat.merge(values, true)
			flat["exhaust_system_id"] = system_id
	return flat

static func _validate_preset(data: Dictionary, path: String) -> bool:
	# Required top-level keys
	for key in ["display_name", "geometry", "valvetrain", "drivetrain", "ecu", "metadata"]:
		if not data.has(key):
			push_error("%s: missing required key '%s'" % [path, key])
			return false
	
	# Geometry validation
	var geo: Dictionary = data.get("geometry", {})
	if not geo.has("cylinders") or not geo.has("displacement_cc"):
		push_error("%s: geometry missing cylinders/displacement" % path)
		return false
	
	# Verify fire_deg matches cylinders
	if geo.has("fire_deg") and geo.has("cylinders"):
		var fire_deg: Array = geo["fire_deg"]
		if fire_deg.size() != geo["cylinders"]:
			push_error("%s: fire_deg length (%d) != cylinders (%d)" % [path, fire_deg.size(), geo["cylinders"]])
			return false
	
	# Verify gear_ratios is array
	var drv: Dictionary = data.get("drivetrain", {})
	if drv.has("gear_ratios") and drv["gear_ratios"] is not Array:
		push_error("%s: gear_ratios must be array" % path)
		return false
	
	# ECU binary path
	if not data.has("ecu") or not data["ecu"].has("binary_path"):
		push_error("%s: ecu.binary_path missing" % path)
		return false
	
	return true

# Factory part data belongs to the preset. Builders keep accepting a preset ID so tools can
# load stock fitment with the same API as the game.
static func oe_parts(id: String) -> Dictionary:
	return PRESETS.get(id, {}).get("oe_parts", {})


# Convenience: list of preset names in load order
static func names() -> Array:
	return PRESETS.keys()

# Lookup by display name
static func get_preset(name: String) -> Dictionary:
	return PRESETS.get(name, {})
