extends SceneTree


func check_preset(id: String) -> void:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[id]:
		spec.set(key, Presets.PRESETS[id][key])
	var model := EngineModel.new()
	root.add_child(model)
	model.build(spec, id)
	var pan := model.get_node("OilPan") as MeshInstance3D
	var case := model.get_node("CrankcaseCover") as MeshInstance3D
	var pump := model.get_node("OilPumpHousing") as MeshInstance3D
	var strainer := model.get_node("OilPickupStrainer") as MeshInstance3D
	assert(model._banks[0].has_node("InlineCylinderCasting"))
	assert(model._banks[0].has_node("InlineCylinderBaseGasket"))
	var head := model._banks[0].get_node("InlineCylinderHead") as CSGCombiner3D
	assert(head.find_children("IntakePort*", "CSGCylinder3D", false, false).size() == 2)
	assert(head.find_children("ExhaustPort*", "CSGCylinder3D", false, false).size() == 2)
	for bank in model._banks:
		assert(bank.find_children("CylinderCover*", "CSGCombiner3D", false, false).is_empty())
	var coolant_header := model.get_node("CoolingSchematicHeadHeader") as MeshInstance3D
	var coolant_header_start: Vector3 = coolant_header.get_meta("from")
	var coolant_header_end: Vector3 = coolant_header.get_meta("to")
	var water_pump := model.get_node("CoolingSchematicWaterPump") as MeshInstance3D
	var inlet_header := model.get_node("CoolingSchematicInletHeader") as MeshInstance3D
	var inlet_start: Vector3 = inlet_header.get_meta("from")
	var inlet_end: Vector3 = inlet_header.get_meta("to")
	assert(inlet_end == water_pump.position)
	for i in spec.cylinders:
		var bore := model._banks[i].get_node("BoreSurface%d" % i) as MeshInstance3D
		var jacket := model._banks[i].get_node("CoolingSchematicJacket%d" % i) as MeshInstance3D
		assert(jacket.position == bore.position)
		assert(jacket.mesh.get_aabb().size.x > bore.mesh.get_aabb().size.x)
		assert(is_equal_approx(jacket.mesh.get_aabb().size.y, bore.mesh.get_aabb().size.y))
		assert(is_equal_approx(inlet_start.y, jacket.position.y - jacket.mesh.get_aabb().size.y * 0.5))
		assert(is_equal_approx(inlet_start.z, -spec.bore_mm * Units.MM_TO_SCENE * 0.55))
		assert(jacket.position.x >= inlet_start.x and jacket.position.x <= inlet_end.x)
		var passage := model.get_node("CoolingSchematicHeadPassage%d" % i) as MeshInstance3D
		var passage_start: Vector3 = passage.get_meta("from")
		var passage_end: Vector3 = passage.get_meta("to")
		assert(is_equal_approx(passage_start.x, jacket.position.x))
		assert(is_equal_approx(passage_start.y, jacket.position.y + jacket.mesh.get_aabb().size.y * 0.5))
		assert(is_equal_approx(passage_start.z, -spec.bore_mm * Units.MM_TO_SCENE * 0.55))
		assert(is_equal_approx(passage_end.y, coolant_header_start.y) and is_equal_approx(passage_end.z, coolant_header_start.z))
		assert(passage_end.x >= coolant_header_start.x and passage_end.x <= coolant_header_end.x)
	var pan_bounds := pan.transform * pan.get_aabb()
	var upright := Basis(Vector3.RIGHT, deg_to_rad(spec.slant_deg))
	var mount: Vector3 = case.get_meta("sump_floor")
	var centre: Vector3 = upright * (pan.position - case.position)
	var half: Vector3 = (pan.mesh as BoxMesh).size * 0.5
	assert((upright * pan.basis).is_equal_approx(Basis.IDENTITY)) # level with the bike
	assert(absf(centre.y + half.y - mount.x) < 0.0001) # seated on the sump floor
	assert(centre.z - half.z >= mount.y - 0.0001 and centre.z + half.z <= mount.z + 0.0001) # wholly on the flat
	assert((pan.mesh as BoxMesh).get_aabb().has_point(pan.transform.affine_inverse() * strainer.position))
	assert((model.transform * pan_bounds).position.y > Ground.Y)
	var pickup := model.get_node("OilSchematicPickup") as MeshInstance3D
	var feed := model.get_node("OilSchematicPumpFeed") as MeshInstance3D
	var gallery := model.get_node("OilSchematicMainGallery") as MeshInstance3D
	assert(pickup.get_meta("from") == strainer.position and pickup.get_meta("to") == pump.position)
	assert(feed.get_meta("from") == pump.position)
	var gallery_start: Vector3 = gallery.get_meta("from")
	var gallery_end: Vector3 = gallery.get_meta("to")
	var feed_end: Vector3 = feed.get_meta("to")
	var crank_sweep := maxf(spec.counterweight_radius_m(), spec.web_arm_radius_m()) * Units.M_TO_SCENE
	assert(-gallery_start.z - (gallery.mesh as CylinderMesh).top_radius > crank_sweep)
	assert(feed_end.x >= gallery_start.x and feed_end.x <= gallery_end.x)
	assert(is_equal_approx(feed_end.y, gallery_start.y) and is_equal_approx(feed_end.z, gallery_start.z))
	for i in (model._crank_node as Crankshaft).journals.size():
		var branch := model.get_node("OilSchematicBearing%d" % i) as MeshInstance3D
		var branch_start: Vector3 = branch.get_meta("from")
		var branch_end: Vector3 = branch.get_meta("to")
		var journal: MeshInstance3D = (model._crank_node as Crankshaft).journals[i]
		assert(is_equal_approx(branch_start.x, journal.position.x) and is_equal_approx(branch_start.z, gallery_start.z))
		assert(is_equal_approx(branch_end.x, journal.position.x) and is_equal_approx(-branch_end.z, (journal.mesh as CylinderMesh).top_radius * 1.45))
	model.set_assembled_view(false)
	assert(pump.visible and strainer.visible and gallery.visible and coolant_header.visible and water_pump.visible and inlet_header.visible)
	assert(model._banks[0].get_node("CoolingSchematicJacket0").visible)
	model.update_crank(430.0)
	var rotor_error := fposmod(rad_to_deg(model._oil_pump_rotor.rotation.y) - model._rotation_direction * 210.0 + 180.0, 360.0) - 180.0
	assert(absf(rotor_error) < 0.001)
	# both gears exist and turn oppositely about the model's x axis
	var driver := model._crank_node.get_node("OilPumpDriveGear") as Node3D
	var driven := model._oil_pump_rotor.get_node("OilPumpDrivenGear") as Node3D
	var spin := func(gear: Node3D) -> Basis: # in the model's frame; global transforms are not live during _init
		var basis := gear.basis
		var node := gear.get_parent() as Node3D
		while node != model:
			basis = node.basis * basis
			node = node.get_parent() as Node3D
		return basis
	var driver_before: Basis = spin.call(driver)
	var before: Basis = spin.call(driven)
	model.update_crank(440.0)
	var turn := func(a: Basis, b: Basis) -> float: return a.y.normalized().signed_angle_to(b.y.normalized(), Vector3.RIGHT)
	var in_turn: float = turn.call(driver_before, spin.call(driver))
	var out_turn: float = turn.call(before, spin.call(driven))
	assert(in_turn * out_turn < 0.0 and absf(out_turn / in_turn + 21.0 / 43.0) < 0.001)
	model.set_assembled_view(true)
	assert(pan.visible and not pump.visible and not strainer.visible and not gallery.visible and not coolant_header.visible and not water_pump.visible and not inlet_header.visible)
	assert(not model._banks[0].get_node("CoolingSchematicJacket0").visible)
	model.free()


func _init() -> void:
	for id in ["honda_cbr250rr", "honda_cbr250rr_2020", "honda_cbr250rr_sp_qs"]:
		check_preset(id)
	print("mc51_oil_parts_test: PASS")
	quit()
