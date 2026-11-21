extends SceneTree

# Diagnostic: do the exhaust pipes (and the rest of the bike) pass through the gearbox's gears themselves, with the case ignored?
# Each gear is covered by thin strips that follow its tip circle; every triangle of the other parts is tested against them.
# Run: godot --headless --path . -s res://tools/diagnostics/probe_gear_vs_exhaust.gd -- <preset>...


func _strips(box: AABB, radius: float, centre_y: float, centre_z: float) -> Array[AABB]:
	var out: Array[AABB] = []
	var count := 16
	for k in count:
		var z0 := -radius + 2.0 * radius * float(k) / count
		var z1 := -radius + 2.0 * radius * float(k + 1) / count
		var nearest := 0.0 if z0 < 0.0 and z1 > 0.0 else minf(absf(z0), absf(z1))
		var half_y := sqrt(maxf(radius * radius - nearest * nearest, 0.0))
		out.append(AABB(Vector3(box.position.x, centre_y - half_y, centre_z + z0), Vector3(box.size.x, 2.0 * half_y, z1 - z0)))
	return out


func _init() -> void:
	await process_frame
	for id in Array(OS.get_cmdline_user_args()):
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		var engine := EngineModel.new()
		root.add_child(engine)
		engine.build(spec, id)
		var bounds := engine.chassis_envelope()
		var half_width := maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25)
		var bike := Drivetrain.new()
		root.add_child(bike)
		var crank := engine.crank_position()
		bike.build(Ground.Y, GearboxModel.countershaft_position(crank, spec), Vector3(0, engine.highest_y() + 0.4, 0), half_width, spec.abs_hardware(), bounds, spec, id)
		var primary_x: float = -engine.primary_gear_x() if bike._chain_x < 0.0 else engine.primary_gear_x()
		var gearbox := GearboxModel.new()
		root.add_child(gearbox)
		gearbox.build(crank, spec, primary_x, bike._chain_x, false)
		var exhaust := Exhaust.new()
		root.add_child(exhaust)
		exhaust.build(ExhaustLayout.build(spec, engine.exhaust_ports(), crank, Ground.Y, bike.rear_axle, engine.exhaust_port_directions(), bike._rear_axle_span))
		await process_frame
		await process_frame
		var strips: Array[AABB] = []
		for c in gearbox.get_children():
			if c is CSGPolygon3D and c.has_meta("tip_radius"):
				var box: AABB = (c as Node3D).global_transform * (c as CSGShape3D).get_aabb()
				strips.append_array(_strips(box, float(c.get_meta("tip_radius")), (c as Node3D).global_position.y, (c as Node3D).global_position.z))
		var whole := strips[0]
		for s in strips:
			whole = whole.merge(s)
		var hits := {}
		for parent in [engine, bike, exhaust]:
			var others: Array = []
			TriBox.collect(parent, others, whole.grow(0.02))
			for entry in others:
				var faces: PackedVector3Array = entry.faces
				var xf: Transform3D = entry.xf
				for i in range(0, faces.size() - 2, 3):
					var found := false
					for s in strips:
						if TriBox.intersects(xf * faces[i], xf * faces[i + 1], xf * faces[i + 2], s.position + s.size * 0.5, s.size * 0.5):
							found = true
							break
					if found:
						hits[entry.name] = true
						break
		print("%s: %d strips round the gears; parts through the gears: %d" % [id, strips.size(), hits.size()])
		for name in hits:
			print("     %s" % name)
		for node in [engine, bike, gearbox, exhaust]:
			node.free()
	quit()
