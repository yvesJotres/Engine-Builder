extends SceneTree


func _init() -> void:
	var panel := ControlPanel.new()
	panel.builds_path = "user://drive_options_test.cfg"
	root.add_child(panel)
	await process_frame
	var zx_index: int = panel._preset_ids.find("kawasaki_zx25r")
	assert(zx_index >= 0)
	panel._on_preset_selected(zx_index)
	var zx_spec := EngineSpec.new()
	panel.apply_to(zx_spec)
	assert(zx_spec.primary_crank_teeth == 30)
	assert(zx_spec.gearbox_main_tooth_counts.size() == 6)
	assert(int(zx_spec.gearbox_main_tooth_counts[0]) == 14)
	panel._build_name.text = "Drive options"
	panel._controls["final_drive_style"].select(1)
	panel._controls["cam_drive_style"].select(1)
	# t_44a38d68: the rear-layout controls are real controls now — exercise the same save/load path
	panel._controls["swingarm_style"].select(1)
	panel._controls["chain_side"].select(1)
	panel._save_build()
	panel._controls["final_drive_style"].select(0)
	panel._controls["cam_drive_style"].select(0)
	panel._controls["swingarm_style"].select(0)
	panel._controls["chain_side"].select(0)
	panel._load_build()
	var spec := EngineSpec.new()
	panel.apply_to(spec)
	assert(spec.final_drive_style == "belt")
	assert(spec.cam_drive_style == "belt")
	assert(spec.swingarm_style == "single_sided")
	assert(spec.chain_side == "right")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(panel.builds_path))
	panel.free()
	print("drive options save/load: PASS")
	quit()
