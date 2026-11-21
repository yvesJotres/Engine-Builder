extends SceneTree

# TEMP: diff the raw preset JSON spec against EngineSpec defaults, so we can see exactly
# which keys the panel path (PanelSpec.apply) drops by keeping EngineSpec defaults.
# Run: godot --headless --path . -s res://tools/diagnostics/probe_spec_diff_tmp.gd

func _init() -> void:
	var id := "yamaha_rd350"
	var preset: Dictionary = Presets.PRESETS[id]
	var spec := EngineSpec.new()
	for key in preset:
		spec.set(key, preset[key])
	var defaults := EngineSpec.new()
	var diffs: Array = []
	for key in preset.keys():
		var raw = spec.get(key)
		var def = defaults.get(key)
		if raw != def:
			diffs.append("%s  raw=%s  default=%s" % [key, str(raw), str(def)])
	diffs.sort()
	print("keys in preset: %d, differing from EngineSpec default: %d" % [preset.size(), diffs.size()])
	for d in diffs:
		print("  " + d)
	quit(0)
