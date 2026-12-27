extends RefCounted

const ROOT := "res://assets/exhaust"
const COMPONENT_FOLDERS := {
	"exhaust_header_model": "headers",
	"exhaust_catalyst_model": "catalysts",
	"muffler_style": "mufflers",
}
static var _catalogs := {}

static func catalog(folder: String) -> Dictionary:
	if not _catalogs.has(folder):
		var entries := {}
		for file in DirAccess.get_files_at(ROOT.path_join(folder)):
			if file.get_extension() != "json":
				continue
			var path := ROOT.path_join(folder).path_join(file)
			var entry: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if not entry is Dictionary or not entry.get("name") is String:
				push_error("Invalid exhaust catalog entry " + path)
				continue
			entries[file.get_basename()] = entry
		_catalogs[folder] = entries
	return _catalogs[folder]

static func labels(key: String) -> Dictionary:
	if not COMPONENT_FOLDERS.has(key):
		return {}
	var parts := catalog(COMPONENT_FOLDERS[key])
	var ids := parts.keys()
	ids.sort_custom(func(a, b): return int(parts[a].get("order", 0)) < int(parts[b].get("order", 0)))
	var result := {}
	for id in ids:
		result[id] = parts[id].name
	return result

static func component(key: String, id: String) -> Dictionary:
	return catalog(COMPONENT_FOLDERS[key]).get(id, {})

static func model(key: String, id: String) -> String:
	return component(key, id).get("model", id)

static func system_values(id: String) -> Dictionary:
	var system: Dictionary = catalog("systems").get(id, {})
	if system.is_empty():
		return {}
	var headers: String = system.get("headers", "bike")
	var catalyst: String = system.get("catalyst", "auto")
	var muffler: String = system.get("muffler", "stock")
	for pair in [["exhaust_header_model", headers], ["exhaust_catalyst_model", catalyst], ["muffler_style", muffler]]:
		if component(pair[0], pair[1]).is_empty():
			push_error("Exhaust system %s references missing component %s" % [id, pair[1]])
			return {}
	return {
		"exhaust_header_model": headers,
		"r1_exhaust": model("exhaust_header_model", headers) == "r1m",
		"exhaust_catalyst_model": catalyst,
		"muffler_style": muffler,
		"exhaust_route": system.get("routing", "side"),
		"exhaust_outlets": system.get("outlets", "by_count"),
		"catalytic_converter": system.get("catalytic_converter", true),
	}
