extends SceneTree

# Every part of the running game that a frame or engine mount of the R1M cuts through, in the full scene with exhaust, clutch,
# oil, cooling and cables. Run: godot --headless --path . -s res://tools/diagnostics/frame_mounts_in_game.gd

const MINE := ["FrameMount", "FrameFrontBoss", "FrameUpper", "FrameLower", "EngineFrontLug", "EngineUpperLug", "EngineLowerLug", "Seat0", "Seat1", "Tank", "PivotPlate", "FrontMasterPivot", "ValveStem"]


func _init() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	main._panel._on_preset_selected(main._panel._preset_ids.find("yamaha_yzf_r1m"))
	main.flush_rebuild()
	for i in 40:
		await process_frame
	print("frame: ", main._selected_preset_id, " ", main.find_child("EngineLowerLug1", true, false) != null)
	var parts := []
	for node in main.find_children("*", "GeometryInstance3D", true, false):
		var faces := PackedVector3Array()
		if not (node as Node3D).is_visible_in_tree():
			continue
		if node is MeshInstance3D and node.mesh != null:
			faces = node.global_transform * node.mesh.get_faces()
		elif node is CSGShape3D and node.is_root_shape() and node.get_meshes().size() == 2:
			faces = node.global_transform * node.get_meshes()[1].get_faces()
		if faces.size() > 2:
			var box := AABB(faces[0], Vector3.ZERO)
			for p in faces:
				box = box.expand(p)
			parts.append([str(main.get_path_to(node)), faces, box, String(node.name)])
	print("%d parts" % parts.size())
	for mine in parts:
		if not MINE.any(func(word: String) -> bool: return mine[3].begins_with(word)):
			continue
		var met := []
		for other in parts:
			if other[0] != mine[0] and mine[2].grow(0.001).intersects(other[2]) and (_cut(mine[1], other[1], other[2]) or _cut(other[1], mine[1], mine[2])):
				met.append(other[0].get_slice("/", other[0].get_slice_count("/") - 2) + "/" + other[3])
		print("%s: %s" % [mine[3], ", ".join(met)])
	quit()


func _cut(edges: PackedVector3Array, faces: PackedVector3Array, box: AABB) -> bool:
	var close := PackedInt32Array()
	for i in range(0, edges.size(), 3):
		if AABB(edges[i], Vector3.ZERO).expand(edges[i + 1]).expand(edges[i + 2]).grow(0.0005).intersects(box):
			close.append(i)
	if close.is_empty():
		return false
	var mine := AABB(edges[close[0]], Vector3.ZERO)
	for i in close:
		for k in 3:
			mine = mine.expand(edges[i + k])
	for j in range(0, faces.size(), 3):
		var tri := AABB(faces[j], Vector3.ZERO).expand(faces[j + 1]).expand(faces[j + 2]).grow(0.0005)
		if not tri.intersects(mine):
			continue
		for i in close:
			for k in 3:
				if tri.intersects_segment(edges[i + k], edges[i + (k + 1) % 3]) and Geometry3D.segment_intersects_triangle(edges[i + k], edges[i + (k + 1) % 3], faces[j], faces[j + 1], faces[j + 2]) != null:
					return true
	return false
