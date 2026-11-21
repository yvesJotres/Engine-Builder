extends SceneTree
func _init() -> void:
	await process_frame
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["honda_cbr1000rrr_sp"]:
		spec.set(key, Presets.PRESETS["honda_cbr1000rrr_sp"][key])
	var m := GearboxModel.new()
	root.add_child(m)
	m.build(Vector3(0, 1, 0), spec, -0.6)
	await process_frame
	var names := []
	for c in m.get_children():
		names.append("%s[%s]" % [c.name, c.get_class()])
	print(", ".join(names))
	quit()
