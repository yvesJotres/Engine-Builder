extends SceneTree

# Diagnostic: do the gearbox's gears themselves (no case) pass through the engine model's parts?
# Each engine triangle is sampled (corners, edge midpoints, centre); a sample inside a gear's pitch cylinder (x within the gear's
# face, distance from its axis under the pitch radius) is a hit, which proves clipping. It can miss thin overlaps, never invent one.
# Run: godot --headless --path . -s res://tools/diagnostics/probe_gear_vs_engine.gd -- <preset>...


func _init() -> void:
	await process_frame
	for id in Array(OS.get_cmdline_user_args()):
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		var engine := EngineModel.new()
		root.add_child(engine)
		engine.build(spec, id)
		var crank := engine.crank_position()
		var primary_x: float = engine.primary_gear_x()
		var gearbox := GearboxModel.new()
		root.add_child(gearbox)
		gearbox.build(crank, spec, primary_x)
		await process_frame
		await process_frame
		var gears: Array = []
		for c in gearbox.get_children():
			if c is CSGPolygon3D and c.has_meta("pitch_radius") and not (c == gearbox._primary_crank or c == gearbox._primary_clutch):
				var box: AABB = (c as Node3D).global_transform * (c as CSGShape3D).get_aabb()
				gears.append({"x0": box.position.x, "x1": box.end.x, "y": (c as Node3D).global_position.y, "z": (c as Node3D).global_position.z, "r": float(c.get_meta("pitch_radius")) - 0.005})
		var main_z := GearboxModel.mainshaft_position(crank, spec).z
		print("== %s: crank at z %.3f, mainshaft at z %.3f (%.3f behind), %d pair gears" % [id, crank.z, main_z, crank.z - main_z, gears.size()])
		var hits := {}
		var samples := 0
		for n in engine.find_children("*", "Node3D", true, false):
			var meshes: Array = []
			if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
				meshes.append([(n as Node3D).global_transform, (n as MeshInstance3D).mesh])
			elif n is CSGShape3D and (n as CSGShape3D).is_root_shape():
				var listed: Array = (n as CSGShape3D).get_meshes()
				for i in range(0, listed.size() - 1, 2):
					meshes.append([(n as Node3D).global_transform * (listed[i] as Transform3D), listed[i + 1]])
			for m in meshes:
				var faces: PackedVector3Array = (m[1] as Mesh).get_faces()
				for i in range(0, faces.size() - 2, 3):
					var a: Vector3 = (m[0] as Transform3D) * faces[i]
					var b: Vector3 = (m[0] as Transform3D) * faces[i + 1]
					var c: Vector3 = (m[0] as Transform3D) * faces[i + 2]
					for p in [a, b, c, (a + b) * 0.5, (b + c) * 0.5, (a + c) * 0.5, (a + b + c) / 3.0]:
						samples += 1
						for g in gears:
							if p.x > g.x0 and p.x < g.x1 and Vector2(p.y - g.y, p.z - g.z).length() < g.r:
								hits[str(n.name)] = int(hits.get(str(n.name), 0)) + 1
		print("   %d sample points tested; engine parts with a point inside a gear: %d" % [samples, hits.size()])
		for name in hits:
			print("     %s: %d points" % [name, hits[name]])
		gearbox.free()
		engine.free()
	quit()
