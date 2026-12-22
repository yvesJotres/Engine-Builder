extends SceneTree

var _failed := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["kawasaki_ninja_300"]:
		spec.set(key, Presets.PRESETS["kawasaki_ninja_300"][key])
	var engine := EngineModel.new()
	root.add_child(engine)
	# The same spec builds the bank casting without a model-specific preset ID.
	engine.build(spec, "custom")
	var casting := engine._banks[0].get_node_or_null("InlineCylinderCasting") as CSGCombiner3D
	_check(casting != null, "selected bank casting works on a custom bike")
	if casting != null:
		var bores := casting.find_children("CylinderBore*", "CSGCylinder3D", false, false)
		_check(bores.size() == 2, "one bore per cylinder in the shared casting")
		for bore: CSGCylinder3D in bores:
			_check(is_equal_approx(bore.radius * cos(PI / bore.sides) * 2.0, spec.bore_mm * Units.MM_TO_SCENE),
				"shared bore follows the engine spec")
	_check(engine._banks[0].has_node("InlineCylinderBaseGasket"), "base gasket spans the bank")
	_check(not engine._banks[1].has_node("CylinderCover1"), "shared casting replaces the individual jacket")
	var deck := engine.get_node_or_null("CrankcaseMountingDeck")
	_check(deck != null and engine.has_node("CrankcaseDeckWalls"), "a mounting deck closes the gap between the case and block")
	if deck != null:
		_check(deck.find_children("CylinderBore*", "CSGCylinder3D", false, false).size() == 2, "case deck has matching bore registers")
	var ports := engine.exhaust_ports()
	_check(engine._rod_bigs[0].has_node("RodCap"), "four-stroke auto mode uses a split cap")

	spec.block_model = "finned_block"
	spec.rod_model = "pressed_roller"
	engine.build(spec, "custom")
	await process_frame
	_check(engine.exhaust_ports() == ports, "block choice keeps the exhaust ports in place")
	_check(engine._rod_bigs[0].has_node("NeedleRoller") and not engine._rod_bigs[0].has_node("RodCap"),
		"custom four-stroke can select the one-piece rod")
	for bank in engine._banks:
		_check(bank.find_children("CoolingFin*", "MeshInstance3D", false, false).size() >= 4, "every barrel has fins")
		_check(bank.has_node("CylinderCover%d" % engine._banks.find(bank)), "finned barrel has a bore")
	var fin := engine._banks[0].get_node("CoolingFin0") as MeshInstance3D
	engine.set_assembled_view(false)
	_check((fin.material_override as StandardMaterial3D).albedo_color.a < 0.5, "fins fade for inspection")
	engine.set_assembled_view(true)

	var v4 := EngineSpec.new()
	for key in Presets.PRESETS["ducati_panigale_v4"]:
		v4.set(key, Presets.PRESETS["ducati_panigale_v4"][key])
	v4.block_model = "bank_casting"
	var v_engine := EngineModel.new()
	root.add_child(v_engine)
	v_engine.build(v4, "custom")
	var v_castings := v_engine.find_children("BankCylinderCasting", "CSGCombiner3D", true, false)
	_check(v_castings.size() == 2, "V engine casts each bank independently")
	for bank_casting in v_castings:
		_check(bank_casting.find_children("CylinderBore*", "CSGCylinder3D", false, false).size() == 2,
			"V-bank casting contains only its own cylinders")
	var single := EngineSpec.new()
	single.block_model = "bank_casting"
	v_engine.build(single, "custom")
	_check(v_engine._banks[0].has_node("CylinderBaseGasket0"), "single-cylinder bank keeps its base gasket")
	v_engine.free()

	var bike := Drivetrain.new()
	var clutch := Clutch.new()
	root.add_child(bike)
	root.add_child(clutch)
	var crank := engine.crank_position()
	var bounds := engine.chassis_envelope()
	bike.build(Ground.Y, GearboxModel.countershaft_position(crank, spec), Vector3(0, 4, 0), 1.5, false, bounds, spec, "custom")
	clutch.build(crank, spec, engine.primary_gear_x())
	BikeControlLines.build(bike, engine, clutch, bounds, spec)
	var lines := bike.get_node("ControlLines")
	_check(lines.has_node("ThrottleOpen") and lines.has_node("ThrottleClose"), "opening and closing sheaths")
	_check(lines.has_node("ClutchCable") and clutch.find_child("ClutchReleaseArm", true, false) != null, "mechanical clutch linkage")
	_check_terminal(lines.get_node("ThrottleOpen"), bike.to_local(engine.throttle_cable_position()))
	_check_terminal(lines.get_node("ClutchCable"), bike.to_local(clutch.control_position()))
	lines.free()

	spec.throttle_link_model = "ride_by_wire"
	spec.clutch_link_model = "clutch_hydraulic"
	engine.build(spec, "custom")
	await process_frame
	clutch.build(crank, spec, engine.primary_gear_x())
	BikeControlLines.build(bike, engine, clutch, bounds, spec)
	lines = bike.get_node("ControlLines")
	_check(lines.has_node("ThrottleHarness") and not lines.has_node("ThrottleOpen"), "electronic throttle draws a harness")
	_check(lines.has_node("ClutchHydraulicLine") and clutch.find_child("ClutchSlave", true, false) != null, "clutch line connects to a slave cylinder")
	_check_terminal(lines.get_node("ThrottleHarness"), bike.to_local(engine.throttle_cable_position()))
	clutch.free()
	bike.free()
	engine.free()
	print("modular_castings_and_lines_test: %s" % ("FAIL" if _failed else "PASS"))
	quit(int(_failed))


func _check_terminal(sheath: MeshInstance3D, expected: Vector3) -> void:
	var route: PackedVector3Array = sheath.get_meta("route")
	_check(route[-1].is_equal_approx(expected), String(sheath.name) + " meets its hardware anchor")
	_check(route.size() > 10, "soft bends are sampled into a continuous sheath")
	var normals: PackedVector3Array = sheath.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	for direction in normals:
		if not direction.is_finite() or direction.length_squared() < 0.99:
			_check(false, "cable normals remain finite and normalised around bends")
			break


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		print("FAIL " + message)
