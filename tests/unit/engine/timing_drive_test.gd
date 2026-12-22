extends SceneTree


func _init() -> void:
	await process_frame
	var lobe_spec := EngineSpec.new()
	lobe_spec.cam_lobe_profile = EngineSpec.CamLobeProfile.HALF_SINE
	lobe_spec.intake_lobe_profile = -1
	lobe_spec.exhaust_lobe_profile = -1
	var lobe := EngineModel._lobe_outline(true, lobe_spec)
	var support := -INF
	for point in lobe:
		support = maxf(support, point.dot(Vector2.UP.rotated(deg_to_rad(225.0))))
	assert(absf(support - (EngineModel.CAM_BASE + Cylinder.valve_lift(lobe_spec, true, 450.0) * Units.M_TO_SCENE)) < 0.00001)
	for layout in [["inline", 1, 1], ["inline", 4, 1], ["V", 4, 2], ["W", 16, 4]]:
		for style in ["chain", "belt"]:
			var spec := EngineSpec.new()
			spec.layout = layout[0]
			spec.cylinders = layout[1]
			spec.cam_drive_style = style
			var engine := EngineModel.new()
			root.add_child(engine)
			engine.build(spec)
			var count := 0
			for bank in engine._banks:
				if bank.has_node("TimingChain" if style == "chain" else "TimingBelt"):
					count += 1
			assert(count == layout[2], "%s %s: %d drives" % [layout[0], style, count])
			await process_frame
			if style == "chain":
				for index in engine._timing_chains.size():
					var timing: Dictionary = engine._timing_chains[index]
					_check_pins(engine, timing)
					var bank: Node3D = engine._banks.filter(func(b): return b.has_node("TimingChain"))[index]
					var crank_gear: Node3D = engine._crank_node.get_node("TimingCrankPulley%d" % index)
					_check_sprocket_plane(crank_gear, bank, timing.x)
					_check_path(timing.path, Vector2(engine._crank_y, 0), timing.radius)
					var cam_count := 0
					for cam in engine._cams:
						if cam.node.get_parent() != bank:
							continue
						var gear: Node3D = cam.node.get_node("TimingCamPulley")
						_check_sprocket_plane(gear, bank, timing.x)
						_check_path(timing.path, Vector2(cam.node.position.y, cam.node.position.z), timing.radius * 2.0)
						cam_count += 1
					assert(cam_count == 2)

			for assembled in [false, true]:
				engine.set_assembled_view(assembled)
				for bank in engine._banks:
					var drive := bank.get_node_or_null("TimingChain" if style == "chain" else "TimingBelt") as Node3D
					if drive == null:
						continue
					assert(drive.visible, "%s drive hidden in assembled=%s" % [style, assembled])
					if style == "chain":
						var links := (drive as MultiMeshInstance3D).multimesh
						assert(links.mesh is ArrayMesh and links.mesh.get_faces().size() > 36)
						assert(links.instance_count > 2)
						var guides := bank.find_children("TimingChainGuide*", "MeshInstance3D", false, false)
						assert(guides.size() == 2)
						assert(bank.find_children("GuideStud*", "MeshInstance3D", false, false).size() == 4)
						assert(bank.has_node("TensionerMount"))
						assert(bank.get_node("TimingChainTensioner").visible)
						for guide in guides:
							assert(guide.visible)
				for pulley in engine._crank_node.find_children("TimingCrankPulley*", "Node3D", false, false):
					assert(pulley.visible)
					if style == "chain":
						assert(pulley.has_node("Teeth"))
				for cam in engine._cams:
					for pulley in cam.node.find_children("TimingCamPulley", "Node3D", false, false):
						assert(pulley.visible)
			engine.update_crank(90.0)
			if style == "chain":
				assert(is_equal_approx(engine._timing_chains[0].last, 90.0))
			assert(is_equal_approx(engine._crank_node.rotation.x, -PI / 2.0))
			assert(is_equal_approx(engine._cams[0].node.rotation.x, -PI / 4.0))
			engine.update_crank(719.0)
			var before_wrap: float = engine._timing_crank_travel
			engine.update_crank(1.0)
			assert(is_equal_approx(engine._timing_crank_travel - before_wrap, 2.0))
			engine.free()
	var zx_spec := EngineSpec.new()
	for key in Presets.PRESETS["kawasaki_zx25r"]:
		zx_spec.set(key, Presets.PRESETS["kawasaki_zx25r"][key])
	var zx := EngineModel.new()
	root.add_child(zx)
	zx.build(zx_spec, "kawasaki_zx25r")
	var stator := zx.get_node("AlternatorStator") as Node3D
	var mount := stator.transform
	zx.update_crank(57.0)
	assert(stator.transform == mount and stator.has_node("CopperWindings"))
	await process_frame
	var timing: Dictionary = zx._timing_chains[0]
	var bank: Node3D = zx._banks[0]
	var crank_gear: Node3D = zx._crank_node.get_node("TimingCrankPulley0")
	var outline := (crank_gear.get_node("Teeth") as CSGPolygon3D).polygon
	var root_radius := INF
	for point in outline:
		root_radius = minf(root_radius, point.length() * crank_gear.scale.y)
	assert(root_radius > EngineSpec.MAIN_JOURNAL_RADIUS * Units.M_TO_SCENE)
	var hub := zx._crank_node.get_node("TimingCrankHub0") as MeshInstance3D
	assert(is_equal_approx(hub.position.x, crank_gear.position.x))
	assert((hub.mesh as CylinderMesh).top_radius > EngineSpec.MAIN_JOURNAL_RADIUS * Units.M_TO_SCENE)
	assert((hub.mesh as CylinderMesh).height >= 0.08)
	var flange: MeshInstance3D = zx._crank_node.flywheel_flange
	var flange_start: float = flange.position.x - (flange.mesh as CylinderMesh).height * 0.5
	assert(hub.position.x + (hub.mesh as CylinderMesh).height * 0.5 < flange_start)

	var cam_nodes := zx._cams.filter(func(c): return c.node.get_parent() == bank)
	var cam_distance: float = cam_nodes[0].node.position.distance_to(cam_nodes[1].node.position)
	var gear: Node3D = cam_nodes[0].node.get_node("TimingCamPulley")
	var tooth_tip := Sprocket.tip_radius(24) * gear.scale.y
	assert(cam_distance > 2.0 * tooth_tip)
	_check_path(timing.path, Vector2(zx._crank_y, 0), timing.radius)
	_check_sprocket_plane(zx._crank_node.get_node("TimingCrankPulley0"), bank, timing.x)
	for cam in zx._cams:
		if cam.node.get_parent() == bank:
			_check_path(timing.path, Vector2(cam.node.position.y, cam.node.position.z), timing.radius * 2.0)
			_check_sprocket_plane(cam.node.get_node("TimingCamPulley"), bank, timing.x)
	zx.free()
	var two_stroke := EngineSpec.new()
	two_stroke.stroke_type = "two_stroke"
	var engine := EngineModel.new()
	root.add_child(engine)
	engine.build(two_stroke)
	assert(engine._timing_chains.is_empty())
	assert(not engine._banks[0].has_node("TimingBelt"))
	engine.free()
	print("timing drives: PASS")
	quit()


func _check_pins(engine: EngineModel, drive: Dictionary) -> void:
	var links: MultiMesh = drive.mesh
	var pitch: float = drive.length / links.instance_count
	# The dummy renderer does not store MultiMesh transforms. Capture the submitted values.
	var placements := []
	placements.resize(links.instance_count)
	var start: Transform3D
	for degrees in [0.0, 17.5, 360.0]:
		engine._update_timing_chain(drive, degrees, placements)
		if degrees == 0.0:
			start = placements[0]
		for i in links.instance_count:
			var a: Transform3D = placements[i]
			var b: Transform3D = placements[(i + 1) % links.instance_count]
			if DisplayServer.get_name() != "headless":
				assert(a.is_equal_approx(links.get_instance_transform(i)))
			var pin := Vector3.BACK * pitch * 0.5
			assert((a * pin).distance_to(b * -pin) < 0.00001)
	assert(start.origin.distance_to(placements[12].origin) < 0.00001)
	engine._update_timing_chain(drive, 0.0)


func _check_path(path: PackedVector2Array, centre: Vector2, radius: float) -> void:
	var nearest := INF
	for point in path:
		nearest = minf(nearest, absf(point.distance_to(centre) - radius))
	assert(nearest < 0.001, "timing path misses sprocket pitch circle")


func _check_sprocket_plane(gear: Node3D, bank: Node3D, chain_x: float) -> void:
	var teeth := gear.get_node("Teeth") as CSGPolygon3D
	var mesh: Mesh = teeth.get_meshes()[1]
	var box: AABB = teeth.transform * mesh.get_aabb()
	var gear_x: float = bank.to_local(gear.to_global(box.get_center())).x
	assert(absf(gear_x - chain_x) < 0.001, "sprocket is not centred in timing chain")
