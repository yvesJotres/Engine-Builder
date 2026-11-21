extends RefCounted

# The owner's sound tuning, kept per preset in user://sound_tuning.json so it survives a preset change and a restart. The panel's Sound
# controls reset to their defaults whenever a preset is chosen; the saved values are put back right after. The audio lab reads the same
# file (render_sound.gd tuning=1), so a render is exactly what the owner tuned by ear.

static var PATH := "user://sound_tuning.json" # a test points it at an empty file so the owner's saved tuning cannot change its result
const IR_KEY := "exhaust_ir_path" # the picker's choice: a path, not a number, so it is kept beside the numeric keys
const IrLibrary := preload("res://scripts/audio/ir_library.gd")
const KEYS: Array[String] = [
	"sound_valvetrain", "sound_mechanical", "sound_gear_whine", "sound_driveline", "sound_turbo", "sound_knock", "sound_rasp", "sound_intake",
	"sound_mic_exhaust_m", "sound_mic_engine_m", "sound_ir_amount", "sound_tone_low_db", "sound_tone_high_db",
]


# What the preset itself sets for a control: its own snd_* value, else the panel default. A saved set that equals this is not tuning.
static func _default_of(key: String, preset_id: String) -> float:
	var preset: Dictionary = Presets.PRESETS.get(preset_id, {})
	return float(preset.get("snd_" + key.trim_prefix("sound_"), PanelSchema.get_def(key).get("default", 0.0)))


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


# Saves the sound values of spec under preset_id. A set that equals the defaults removes the entry, so the file holds only what was tuned.
static func save(preset_id: String, spec: EngineSpec, path: String = PATH) -> void:
	if preset_id.is_empty():
		return
	var all := _read(path)
	var entry := {}
	var changed := false
	for key in KEYS:
		var value: float = float(spec.get(key))
		entry[key] = snappedf(value, 0.001)
		# "tuned" means different from what the panel loads for this preset (its own snd_* value, else the PanelSchema default), which is not EngineSpec's default
		if absf(value - _default_of(key, preset_id)) > 1.0e-6:
			changed = true
	entry[IR_KEY] = spec.exhaust_ir_path
	var preset_ir: String = str((Presets.PRESETS.get(preset_id, {}) as Dictionary).get(IR_KEY, ""))
	if spec.exhaust_ir_path != preset_ir:
		changed = true
	if changed:
		all[preset_id] = entry
	elif all.has(preset_id):
		all.erase(preset_id)
	else:
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(all, "\t"))
		file.close()


static func values_for(preset_id: String, path: String = PATH) -> Dictionary:
	var entry: Variant = _read(path).get(preset_id, {})
	return entry if entry is Dictionary else {}


# Puts the saved values into spec (for the audio lab).
static func apply(preset_id: String, spec: EngineSpec, path: String = PATH) -> int:
	var count := 0
	var values := values_for(preset_id, path)
	for key in KEYS:
		if values.has(key):
			spec.set(key, float(values[key]))
			count += 1
	if values.has(IR_KEY):
		spec.exhaust_ir_path = str(values[IR_KEY])
		count += 1
	return count


# Puts the saved values into the panel's Sound controls without firing their signals (the preset loader emits one change afterwards).
static func restore(panel: ControlPanel, preset_id: String, path: String = PATH) -> int:
	var count := 0
	var values := values_for(preset_id, path)
	for key in KEYS:
		if values.has(key) and panel._controls.has(key):
			panel._set_quiet(panel._controls[key], float(values[key]))
			count += 1
	if values.has(IR_KEY) and panel._controls.has(IR_KEY):
		var option: OptionButton = panel._controls[IR_KEY]
		option.select(maxi(IrLibrary.items().find(IrLibrary.label_of(str(values[IR_KEY]))), 0))
		count += 1
	return count
