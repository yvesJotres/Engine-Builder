extends SceneTree


func _init() -> void:
	await process_frame
	for id in Presets.PRESETS:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		var engine := EngineModel.new()
		root.add_child(engine)
		engine.build(spec, id)
		for child in engine._balancer.get_children():
			if child is MeshInstance3D and child.mesh is CylinderMesh:
				assert(child.mesh.height > 0.0, "%s: zero-length balancer part" % id)
		if spec.stroke_type != "two_stroke":
			for drive in engine._timing_chains:
				assert(drive.radius > EngineSpec.MAIN_JOURNAL_RADIUS * Units.M_TO_SCENE)
			for bank in engine._banks:
				var cams := engine._cams.filter(func(c): return c.node.get_parent() == bank and c.node.has_node("TimingCamPulley"))
				if cams.size() == 2:
					var gear: Node3D = cams[0].node.get_node("TimingCamPulley")
					var tip := Sprocket.tip_radius(24) * gear.scale.y
					assert(cams[0].node.position.distance_to(cams[1].node.position) > tip * 2.0, "%s: cam sprocket overlap" % id)
			for angle in range(0, 720, 5):
				engine.update_crank(float(angle))
				for valve in engine._valves:
					var piston: Node3D = engine._pistons[valve.cyl]
					var crown := piston.position.y + EngineModel.PISTON_CROWN * spec.bore_mm * Units.MM_TO_SCENE
					var face := valve.node.get_child(0) as MeshInstance3D
					var bounds: AABB = valve.node.transform * face.transform * face.mesh.get_aabb()
					assert(bounds.position.y > crown, "%s: piston and valve face intersect at %d degrees" % [id, angle])
		engine.free()
	print("engine piston and valve clearance: PASS")
	quit()
