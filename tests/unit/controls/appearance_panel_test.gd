extends SceneTree

var failures := 0

func _init() -> void:
	await process_frame
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var panel: ControlPanel = main._panel
	PanelPresets.select_preset(panel, panel._preset_ids.find("yamaha_yzf_r1m"), false)
	await process_frame
	main.flush_rebuild()
	await process_frame
	for part in ControlPanel.PART_APPEARANCE.PARTS:
		check(panel._appearance_samples.has(part), "R1M has an editable " + part)
	var tank := main._tank.get_node("TankShell") as MeshInstance3D
	var original := tank.material_override
	var factory_color: Color = original.albedo_color
	var painted := Color("227a75")
	var rebuilds: int = main.rebuilds_done
	panel._appearance_rows["body"].picker.color_changed.emit(painted)
	check(tank.material_override != original and tank.material_override.albedo_color.is_equal_approx(painted), "paint changes the visible tank without mutating factory material")
	for finish in ["metallic", "pearl", "candy"]:
		var button: OptionButton = panel._appearance_rows.body.finish
		var index := ControlPanel.PART_APPEARANCE.FINISHES.keys().find(finish)
		button.item_selected.emit(index)
		var paint := tank.material_override as ShaderMaterial
		check(paint != null and paint.get_shader_parameter("pigment").is_equal_approx(painted), finish + " retains pigment")
		check(button.selected == index and panel._appearance_rows.body.picker.color.is_equal_approx(painted), finish + " picker")
	check(main.rebuilds_done == rebuilds, "appearance preview has no geometry rebuild")
	var pipe: MeshInstance3D = main._exhaust.find_child("Pipe_primary1", true, false)
	var pipe_material := pipe.material_override as StandardMaterial3D
	var original_roughness := pipe_material.roughness
	for i in 1800:
		main._exhaust.update_heat(1050.0,1.0/60.0,0.12)
		if pipe.material_overlay:
			break
	var heat := pipe.material_overlay
	check(heat != null,"header has a live heat overlay")
	panel._change_appearance("pipes","finish","metallic")
	check(pipe.material_override is ShaderMaterial and pipe.material_overlay == heat,"paint preserves live heat")
	panel._change_appearance("pipes", "finish", "brushed")
	check(pipe.material_overlay == heat and is_equal_approx(pipe.material_override.roughness, 0.37), "brushed finish retains live heat")
	check(is_equal_approx(pipe_material.roughness,original_roughness),"pipe factory material unchanged")
	check(panel.has_unsaved_edits(), "appearance marks the build unsaved")
	panel.builds_path = "user://appearance-test-%s.cfg" % Time.get_ticks_usec()
	PanelBuilds.write_build(panel, "Appearance test")
	check(not panel.has_unsaved_edits(), "saving records appearance")
	var bore: SpinBox = panel._controls["bore"]
	bore.value += 2
	var edited_bore := bore.value
	panel._reset_category(ControlPanel.CATEGORIES.find("Appearance"))
	check(tank.material_override.albedo_color.is_equal_approx(factory_color)
		and pipe.material_override == pipe_material and pipe.material_overlay == heat, "reset restores factory materials")
	check(is_equal_approx(bore.value, edited_bore), "reset preserves engine settings")
	PanelBuilds.load_build(panel)
	check(panel.appearance.get("body", {}).get("color") == painted and panel.appearance.get("pipes", {}).get("finish") == "brushed", "saved build restores the color and finish")
	check(panel.appearance.body.get("finish") == "candy", "saved build restores paint type")
	panel._change_appearance("body","finish","matte")
	check(tank.material_override is StandardMaterial3D and not tank.material_override.clearcoat_enabled, "matte removes clearcoat")
	check(tank.material_override.albedo_color.is_equal_approx(painted), "matte retains pigment")
	for id in panel._preset_ids:
		if not str(id).begins_with("honda_cbr"):
			continue
		PanelPresets.select_preset(panel, panel._preset_ids.find(id), false)
		check(panel._factory_picker.item_count == 1 and panel.appearance_variant == "hrc_tricolor", id + " offers only HRC Tricolor")
		var body: Dictionary = panel.applied_appearance().get("body", {})
		check(body.get("accents", {}).size() >= 2, id + " has tricolor accents")
	PanelPresets.select_preset(panel, panel._preset_ids.find("bugatti_centodieci"), false)
	await process_frame
	main.flush_rebuild()
	# A previous Body can still own the node name until the frame ends.
	var shell := main._car._shell[0] as MeshInstance3D
	panel.show()
	panel._select_category(ControlPanel.CATEGORIES.find("Appearance"))
	check(shell.visible, "entering Appearance reveals the car body")
	var alpha: float = shell.material_override.albedo_color.a
	panel._change_appearance("body","finish","pearl")
	check(shell.material_override is ShaderMaterial and is_equal_approx(shell.material_override.get_shader_parameter("pigment").a,alpha), "car paint preserves shell opacity")
	panel._select_category(0)
	check(shell.visible == CarModel.SHELL_VISIBLE, "leaving Appearance restores the normal body visibility")
	panel.select_appearance_variant("white")
	PanelBuilds.write_build(panel, "Centodieci test")
	panel.select_appearance_variant("blue")
	PanelBuilds.load_build(panel)
	check(panel.appearance_variant == "white", "saved build restores the named factory variant")
	for file in DirAccess.get_files_at(ControlPanel.PART_APPEARANCE.FACTORY_DIR):
		if file.get_extension() != "json":
			continue
		var id := file.get_basename()
		check(Presets.PRESETS.has(id), id + " palette belongs to a bundled preset")
		check(not ControlPanel.PART_APPEARANCE.factory_colors(id).is_empty(), id + " palette loads")
	DirAccess.remove_absolute(panel.builds_path)
	print("Appearance test failures ", failures)
	quit(int(failures > 0))

func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)
