extends SceneTree

# What the panel hands the game must carry EVERY field a preset gives, not only the few it has a control for. It used to rebuild the
# spec from the controls and a hand-written list, so any other field (a turbo's wastegate and turbine sizing, the header's primary
# pipe, a car's layout) was dropped and the engine ran on EngineSpec's defaults for it: the Bugatti W16 stalled at throttle release
# in the game while the same preset ran fine in a test that built its spec directly. For every preset, every field the preset gives
# that EngineSpec has must come out of the panel equal to the preset's value, apart from the fields the panel derives or rounds
# itself (listed below, each with its reason).
# Also: switching from a preset that gives a field to one that does not puts the field back to its default.
# Exits 1 on any failure. Run: godot --headless --path . -s res://tests/unit/controls/panel_preset_fields_test.gd

# fields the panel owns and rounds or derives itself: field -> (relative tolerance, reason)
const PANEL_OWNED := {
	"displacement_cc": [0.02, "derived from bore, stroke and the cylinder count; a preset's published figure can differ from that product by a percent or two"],
	"rod_ratio": [0.002, "a control in hundredths (rod_ratio_control_test pins the step): 1.651 shows as 1.65, a 0.06% change"],
}
# a preset's value the panel cannot hold, with the reason
const CANNOT_HOLD := {
	"header": "the panel offers stock, 4-1 and 4-2-1; a car's turbo values and the two-stroke's expansion are not options, and those engines route their exhaust themselves",
	"traction_control_enabled": "forced off while traction control has no physics behind it (see panel_defaults_test)",
}
# fields the panel sets from its own defaults when the preset gives none
const PANEL_DEFAULTS := ["quickshifter_cut_profile", "sound_valvetrain", "sound_mechanical", "sound_gear_whine", "sound_driveline", "sound_turbo", "sound_knock", "sound_rasp", "sound_intake"]

var _fails := 0
var _skipped := {}


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _same(a, b, tolerance: float) -> bool:
	if typeof(a) == TYPE_FLOAT or typeof(b) == TYPE_FLOAT or typeof(a) == TYPE_INT and typeof(b) == TYPE_INT and tolerance > 0.0:
		return absf(float(a) - float(b)) <= maxf(absf(float(b)) * tolerance, 1e-6)
	return str(a) == str(b)


func _init() -> void:
	await process_frame
	load("res://scripts/audio/sound_tuning.gd").PATH = "user://no_sound_tuning_for_tests.json" # the owner's saved tuning is not part of what a preset gives
	var library = EngineLibrary.get_instance()
	library._library = Presets.PRESETS
	library._ready = true
	var panel := ControlPanel.new()
	root.add_child(panel)
	await process_frame
	var fields := {}
	for prop in EngineSpec.new().get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			fields[prop.name] = true
	var compared := 0
	for id in Presets.PRESETS:
		panel._on_preset_selected(panel._preset_ids.find(id))
		var got := EngineSpec.new()
		panel.apply_to(got)
		var preset: Dictionary = Presets.PRESETS[id]
		for key in preset:
			if not fields.has(key) or preset[key] == null or key in PANEL_DEFAULTS or CANNOT_HOLD.has(key):
				continue
			var tolerance := 0.0
			if PANEL_OWNED.has(key):
				tolerance = PANEL_OWNED[key][0]
			compared += 1
			check(_same(got.get(key), preset[key], tolerance), "%s: %s is %s from the panel, %s in the preset" % [id, key, str(got.get(key)), str(preset[key])])
	# switching presets: a field only the first one gives goes back to its default, so a bike does not inherit a car's turbo
	var spec := EngineSpec.new()
	panel._on_preset_selected(panel._preset_ids.find("bugatti_centodieci"))
	panel.apply_to(spec)
	check(spec.engine_position == "mid" and spec.wastegate_pressure_ratio > 0.0, "the Bugatti's layout and wastegate arrive (%s, %s)" % [spec.engine_position, str(spec.wastegate_pressure_ratio)])
	panel._on_preset_selected(panel._preset_ids.find("honda_cbr150r"))
	panel.apply_to(spec)
	var defaults := EngineSpec.new()
	for key in ["engine_position", "drive_wheels", "gearbox_housing", "engine_offset_mm", "turbine_a_r", "turbine_efficiency"]:
		check(str(spec.get(key)) == str(defaults.get(key)), "a bike after the Bugatti has the default %s, not the car's (%s against %s)" % [key, str(spec.get(key)), str(defaults.get(key))])
	print("compared %d preset fields across %d presets" % [compared, Presets.PRESETS.size()])
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)
