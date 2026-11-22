extends SceneTree

# Dumps every node of every preset's engine model: path, class, local position, rotation and mesh size, one line each,
# sorted. Run it before and after a model change and diff the two files: an empty diff proves the change did not move
# anything. Headless is fine, there is no rendering.
#   godot --headless --path . -s res://tools/diagnostics/dump_engine_nodes.gd -- <output file>

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out_path := str(args[0]) if args.size() > 0 else "user://engine_nodes.txt"
	await process_frame
	var lines: PackedStringArray = []
	var names: Array = Presets.PRESETS.keys()
	names.sort()
	for name in names:
		var spec := EngineSpec.new()
		var preset: Dictionary = Presets.PRESETS[name]
		for key in preset:
			spec.set(key, preset[key])
		var model := EngineModel.new()
		root.add_child(model)
		model.build(spec, name)
		await process_frame
		var rows: PackedStringArray = []
		_walk(model, model, name, rows)
		rows.sort()
		lines.append("## %s nodes=%d" % [name, rows.size()])
		lines.append_array(rows)
		model.queue_free()
		await process_frame
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	print("wrote %s (%d lines)" % [out_path, lines.size()])
	quit(0)


func _walk(node: Node, top: Node, preset: String, rows: PackedStringArray) -> void:
	for c in node.get_children():
		var line := "%s/%s %s" % [preset, str(top.get_path_to(c)), c.get_class()]
		if c is Node3D:
			var n3 := c as Node3D
			var p := n3.position
			var r := n3.rotation
			line += " p=(%.4f,%.4f,%.4f) r=(%.4f,%.4f,%.4f)" % [p.x, p.y, p.z, r.x, r.y, r.z]
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			var s := (c as MeshInstance3D).mesh.get_aabb().size
			line += " m=(%.4f,%.4f,%.4f)" % [s.x, s.y, s.z]
		rows.append(line)
		_walk(c, top, preset, rows)
