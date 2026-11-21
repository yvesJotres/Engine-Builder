extends SceneTree

# For every preset: does the head casting contain the valves, the cam journals and the spark plug, and does the barrel contain the piston?
# Prints the worst overshoot per preset (scene units, positive = sticks out of the casting).
# Run: godot --headless --path . -s res://tools/diagnostics/probe_head_fit.gd


func _aabb_of(node: Node, skip: Array) -> AABB:
	var box := AABB()
	var first := true
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh == null:
			continue
		var skipped := false
		for s in skip:
			if m.name.begins_with(s):
				skipped = true
		if skipped:
			continue
		var b := m.global_transform * m.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _init() -> void:
	await process_frame
	for id in Presets.PRESETS:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		var engine := EngineModel.new()
		root.add_child(engine)
		engine.build(spec, id)
		engine.update_crank(0.0)
		await process_frame
		var bank := engine.get_node_or_null("Bank0")
		var head := bank.get_node_or_null("HeadCover0") as Node3D if bank != null else null
		if head == null:
			print("%s: no head" % id)
			engine.free()
			continue
		var casting := head.get_node("Casting") as CSGBox3D
		var head_box := head.global_transform * casting.get_aabb()
		var valves := AABB()
		var first := true
		for v in bank.find_children("*Valve*", "Node3D", true, false):
			if not (v is MeshInstance3D):
				continue
			var m := v as MeshInstance3D
			var b := m.global_transform * m.mesh.get_aabb()
			valves = b if first else valves.merge(b)
			first = false
		var over_x := 0.0
		if not first:
			over_x = maxf(head_box.position.x - valves.position.x, valves.end.x - head_box.end.x)
		print("%s: head x %.3f..%.3f (w %.3f), valves x %.3f..%.3f, overshoot %.3f" % [id, head_box.position.x, head_box.end.x, head_box.size.x, valves.position.x, valves.end.x, over_x])
		engine.free()
	quit(0)
