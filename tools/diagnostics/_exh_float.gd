extends SceneTree
# temporary: gap between each muffler hanger's top and the nearest bike part that is not the exhaust
const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")
func _init() -> void:
	await process_frame
	for id in Scene.all_ids():
		var built: Dictionary = await Scene.build(self, id)
		if built.car != null or built.spec.vehicle_type == "car":
			built.world.queue_free()
			continue
		await process_frame
		var tris := []
		var bob := []
		var mufflers := 0
		for p in built.layout.pipes:
			if p.kind == "muffler":
				mufflers += 1
		for m in built.world.find_children("*", "MeshInstance3D", true, false):
			var ex := false
			var q: Node = m
			while q != null and q != built.world:
				if q.get_script() != null and str(q.get_script().resource_path).ends_with("model/pipe/exhaust.gd"):
					ex = true
				q = q.get_parent()
			if m.name.begins_with("Bobbin"):
				bob.append(m.global_position + m.global_basis.y.normalized() * 0.05)
			elif not ex and m.mesh != null and m.is_visible_in_tree():
				tris.append(m)
		var line := "%-24s mufflers %d hangers %d" % [id, mufflers, bob.size()]
		for b in bob:
			var best := INF
			var who := ""
			for m in tris:
				var box: AABB = m.global_transform * m.get_aabb()
				var near: Vector3 = b.clamp(box.position, box.end)
				if near.distance_to(b) >= best:
					continue
				var f: PackedVector3Array = m.mesh.get_faces()
				var loc: Transform3D = m.global_transform
				for i in range(0, f.size() - 2, 3):
					var a := loc * f[i]
					var c := loc * f[i + 1]
					var d := loc * f[i + 2]
					for s in [[a, c], [c, d], [d, a]]:
						var x := Geometry3D.get_closest_point_to_segment(b, s[0], s[1]).distance_to(b)
						if x < best:
							best = x
							who = str(built.world.get_path_to(m)).right(50)
			line += " | gap %.0f mm to %s" % [best * 100.0, who]
		print(line)
		built.world.queue_free()
		await process_frame
	quit()
