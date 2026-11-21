extends SceneTree

# Does saving a build and loading it back restore the whole engine (cylinders, layout, bore, stroke, compression, crank pin)? Saves a build with changed values, switches to
# another preset, loads the build and prints what came back. Uses a throwaway builds file.
# Run: godot --headless --path . -s tools/diagnostics/build_roundtrip_probe.gd


func _init() -> void:
	await process_frame
	var library = EngineLibrary.get_instance()
	library._library = Presets.PRESETS
	library._ready = true
	var panel := ControlPanel.new()
	root.add_child(panel)
	await process_frame
	panel.builds_path = "user://builds_roundtrip_probe.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(panel.builds_path))
	panel._on_preset_selected(panel._preset_ids.find("kawasaki_ninja_300"))
	await process_frame
	panel._controls["cyl"].value = 4
	panel._controls["bore"].value = 66.0
	panel._controls["stroke"].value = 52.0
	panel._controls["cr"].value = 11.6
	await process_frame
	var spec := EngineSpec.new()
	panel.apply_to(spec)
	print("saved:   cyl %d bore %.1f stroke %.1f cr %.1f fire %s twin_pin %.0f layout %s" % [spec.cylinders, spec.bore_mm, spec.stroke_mm, spec.compression_ratio, str(spec.fire_deg), spec.twin_pin_deg, spec.layout])
	panel._build_name.text = "probe build"
	panel._save_build()
	await process_frame
	panel._on_preset_selected(panel._preset_ids.find("honda_cbr150r_k45r"))
	await process_frame
	var other := EngineSpec.new()
	panel.apply_to(other)
	print("other:   cyl %d bore %.1f stroke %.1f cr %.1f" % [other.cylinders, other.bore_mm, other.stroke_mm, other.compression_ratio])
	panel._builds.select(panel._builds.get_item_count() - 1)
	panel._load_build()
	await process_frame
	await process_frame
	var back := EngineSpec.new()
	panel.apply_to(back)
	print("loaded:  cyl %d bore %.1f stroke %.1f cr %.1f fire %s twin_pin %.0f layout %s, shown preset: %s" % [back.cylinders, back.bore_mm, back.stroke_mm, back.compression_ratio, str(back.fire_deg), back.twin_pin_deg, back.layout, panel._preset_button.get_item_text(panel._preset_button.selected)])
	print("RESULT: " + ("PASS" if back.cylinders == 4 and absf(back.bore_mm - 66.0) < 0.01 and absf(back.stroke_mm - 52.0) < 0.01 and absf(back.compression_ratio - 11.6) < 0.01 else "FAIL: the build did not bring everything back"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(panel.builds_path))
	quit(0)
