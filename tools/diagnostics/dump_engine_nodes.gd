extends SceneTree

# Dumps every node of every preset's engine model, in every cam layout: path, class, local position, rotation and mesh size,
# one line each, sorted. Then, for each crank angle in POSES, the lines of only the nodes that MOVED from their rest pose
# (valves, springs, followers, pistons, rods, cams, lifters, pushrods, rockers, chains), so the posing code is covered too.
# Run it before and after a model change and diff the two files: an empty diff proves the change moved nothing.
# Headless is fine, there is no rendering. Slow (about 75 builds): run it in the background.
#   godot --headless --path . -s res://tools/diagnostics/dump_engine_nodes.gd -- <output file> [layouts, comma separated]

const POSES := [0.0, 100.0, 230.0, 400.0, 600.0]
const EPS := 1.0e-9


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out_path := str(args[0]) if args.size() > 0 else "user://engine_nodes.txt"
	var layouts: PackedStringArray = str(args[1]).split(",") if args.size() > 1 else PackedStringArray(["dohc", "sohc", "ohv"])
	await process_frame
	var lines: PackedStringArray = []
	var names: Array = Presets.PRESETS.keys()
	names.sort()
	for name in names:
		for layout in layouts:
			var spec := EngineSpec.new()
			var preset: Dictionary = Presets.PRESETS[name]
			for key in preset:
				spec.set(key, preset[key])
			spec.cam_layout = layout
			var model := EngineModel.new()
			root.add_child(model)
			model.build(spec, name)
			await process_frame
			var rows: PackedStringArray = []
			var rest := {}
			_walk(model, model, "%s/%s" % [name, layout], rows, rest)
			rows.sort()
			lines.append("## %s %s nodes=%d" % [name, layout, rows.size()])
			lines.append_array(rows)
			for angle in POSES:
				model.update_crank(angle)
				var moved: PackedStringArray = []
				_moved(model, model, "%s/%s" % [name, layout], moved, rest)
				moved.sort()
				lines.append("## %s %s pose=%.0f moved=%d" % [name, layout, angle, moved.size()])
				lines.append_array(moved)
			model.queue_free()
			await process_frame
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	print("wrote %s (%d lines)" % [out_path, lines.size()])
	quit(0)


func _describe(c: Node, key: String) -> String:
	var line := "%s %s" % [key, c.get_class()]
	if c is Node3D:
		var n3 := c as Node3D
		var p := n3.position
		var r := n3.rotation
		line += " p=(%.4f,%.4f,%.4f) r=(%.4f,%.4f,%.4f)" % [p.x, p.y, p.z, r.x, r.y, r.z]
	if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
		var s := (c as MeshInstance3D).mesh.get_aabb().size
		line += " m=(%.4f,%.4f,%.4f)" % [s.x, s.y, s.z]
	return line


func _walk(node: Node, top: Node, tag: String, rows: PackedStringArray, rest: Dictionary) -> void:
	for c in node.get_children():
		var key := "%s/%s" % [tag, str(top.get_path_to(c))]
		rows.append(_describe(c, key))
		if c is Node3D:
			rest[key] = [(c as Node3D).position, (c as Node3D).rotation]
		_walk(c, top, tag, rows, rest)


func _moved(node: Node, top: Node, tag: String, moved: PackedStringArray, rest: Dictionary) -> void:
	for c in node.get_children():
		var key := "%s/%s" % [tag, str(top.get_path_to(c))]
		if c is Node3D and rest.has(key):
			var n3 := c as Node3D
			var was: Array = rest[key]
			if not (n3.position - (was[0] as Vector3)).is_zero_approx() or not (n3.rotation - (was[1] as Vector3)).is_zero_approx():
				moved.append(_describe(c, key))
		_moved(c, top, tag, moved, rest)
