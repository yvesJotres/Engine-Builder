extends SceneTree

# Diagnostic for the IR picker inside the real panel: prints what the library resolves and what the OptionButton ends up
# showing, so a wrong selection can be told apart from a wrong label. Not a gate; a probe.
# Run: godot --headless --path . -s res://tools/diagnostics/ir_panel_probe.gd

const IrLibrary := preload("res://scripts/audio/ir_library.gd")
const NINJA := "res://assets/ir/ninja300_fullsystem_ir.wav"


func _init() -> void:
	await process_frame
	var label := IrLibrary.label_of(NINJA)
	var items := IrLibrary.items()
	print("library: items=%d  label_of(ninja)='%s'  find=%d  path_of(label)='%s'" % [items.size(), label, items.find(label), IrLibrary.path_of(label)])
	print("preset value: '%s'" % str(Presets.PRESETS["kawasaki_ninja_300"].get("exhaust_ir_path", "<absent>")))
	var library = EngineLibrary.get_instance()
	library._library = Presets.PRESETS
	library._ready = true
	var panel := ControlPanel.new()
	root.add_child(panel)
	await process_frame
	var picker: OptionButton = panel._controls["exhaust_ir_path"]
	print("picker on build: item_count=%d selected=%d text='%s'" % [picker.item_count, picker.selected, picker.get_item_text(picker.selected)])
	print("picker item 0..2: %s" % str([picker.get_item_text(0), picker.get_item_text(1), picker.get_item_text(2)]))
	print("picker last item: '%s'" % picker.get_item_text(picker.item_count - 1))
	var idx := picker.item_count - 1
	while idx >= 0 and picker.get_item_text(idx) != label:
		idx -= 1
	print("index of the ninja label inside the picker: %d" % idx)
	panel._on_preset_selected(panel._preset_ids.find("kawasaki_ninja_300"))
	await process_frame
	print("picker after preset load: selected=%d text='%s'" % [picker.selected, picker.get_item_text(picker.selected)])
	print("path_of(selected text)='%s'" % IrLibrary.path_of(picker.get_item_text(picker.selected)))
	var spec := EngineSpec.new()
	panel.apply_to(spec)
	print("spec.exhaust_ir_path='%s'" % spec.exhaust_ir_path)
	quit(0)
