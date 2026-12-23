extends SceneTree

# ZX-25R air cleaner, injectors, rail feed and the tank that arches over them.

var _fails := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL ", what)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var tank := FuelTankModel.new()
	root.add_child(tank)
	for id in ["kawasaki_zx25r", "kawasaki_zx25r_se", "honda_v3r900"]:
		var model := EngineModel.new()
		root.add_child(model)
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		model.build(spec, id)
		await process_frame
		var box := model.intake_envelope()
		tank.set_capacity(spec.fuel_capacity_l)
		tank.place(model.highest_y() + 0.4, (model.crank_position().z + model.throttle_position().z) * 0.5)
		tank.fit_zx25r(box)
		if id == "honda_v3r900":
			_check(model.get_node_or_null("AirCleaner") == null and box.size == Vector3.ZERO, id + ": no ZX-25R parts")
			_check(tank.feed_position() == tank.outlet_position() and tank.get_node_or_null("FuelPump") == null, id + ": plain tank")
		else:
			_check(model.get_node_or_null("AirCleaner/Element") != null and model.get_node_or_null("AirCleaner/RamAirDuct") != null, id + ": air cleaner")
			for i in spec.cylinders:
				_check(model.get_node_or_null("Injector%d" % i) != null and model.get_node_or_null("Ignition/InjectorWire%d" % i) != null, id + ": injector %d" % i)
			for part in ["ThrottleRack/ThrottleMotor", "ThrottleRack/MapSensor0", "ThrottleRack/MapSensor1", "ThrottleRack/AirSwitchingValve", "AirCleaner/Resonator", "AirCleaner/IntakeAirTempSensor", "Ignition/SensorWire2"]:
				_check(model.get_node_or_null(part) != null, id + ": " + part)
			var ecu := model.get_node("Ignition/Ecu") as Node3D
			_check(ecu.position.y > (model.get_node("AirCleaner") as Node3D).position.y + 0.5, id + ": ECU on the lid")
			_check(tank.get_node_or_null("FuelPump/Nipple") != null and tank.feed_position().y > model.fuel_feed_positions()[0].y, id + ": pump above the rail")
			# no point of the tank skin may sit inside the air cleaner and ECU box
			var inside := 0
			var shell := tank.get_node("TankShell") as MeshInstance3D
			for v: Vector3 in shell.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				if box.has_point(tank.position + v * tank.scale.x):
					inside += 1
			_check(inside == 0, id + ": %d tank points inside the air cleaner" % inside)
		model.free()
	print("RESULT: ", "PASS" if _fails == 0 else "FAIL %d" % _fails)
	quit(mini(_fails, 1))
