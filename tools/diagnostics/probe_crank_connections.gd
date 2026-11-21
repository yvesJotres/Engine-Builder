extends SceneTree


func _init() -> void:
	await process_frame
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["kawasaki_zx25r"]:
		spec.set(key, Presets.PRESETS["kawasaki_zx25r"][key])
	var engine := EngineModel.new()
	root.add_child(engine)
	engine.build(spec, "kawasaki_zx25r")
	await process_frame
	var crank: Crankshaft = engine._crank_node
	if not engine._timing_chains.is_empty():
		var drive: Dictionary = engine._timing_chains[0]
		print("timing path mm ", drive.length / Units.MM_TO_SCENE)
		var gear := crank.get_node("TimingCrankPulley0") as Node3D
		for journal in crank.journals:
			var mesh := journal.mesh as CylinderMesh
			if absf(gear.position.x - journal.position.x) <= mesh.height * 0.5:
				print("crank sprocket pitch radius %.2f mm, shaft radius %.2f mm, radial clearance %.2f mm" % [
					drive.radius / Units.MM_TO_SCENE, mesh.top_radius / Units.MM_TO_SCENE,
					(drive.radius - mesh.top_radius) / Units.MM_TO_SCENE])
		var cams := engine._cams.filter(func(cam): return cam.node.get_parent() == engine._banks[0])
		if cams.size() == 2:
			print("cam centre spacing %.2f mm, current pitch diameters %.2f mm" % [
				absf(cams[0].node.position.z - cams[1].node.position.z) / Units.MM_TO_SCENE,
				drive.radius * 4.0 / Units.MM_TO_SCENE])
	for web in crank.counterweights:
		var meshes: Array = web.get_meshes()
		if meshes.size() >= 2:
			print("web ", web.name, " at ", web.position, " mesh ", (meshes[1] as Mesh).get_aabb(), " transform ", meshes[0])
	for journal in crank.journals:
		print("journal ", journal.position.x, " length ", (journal.mesh as CylinderMesh).height)
	quit()
