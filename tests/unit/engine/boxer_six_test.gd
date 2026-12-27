extends SceneTree

# Regression for the boxer six: three physical throws, cylinders (1,4), (2,5), (3,6) on the same pin,
# and a 360-degree phase separation between each pair. The old V path paired adjacent cylinders.

func _init() -> void:
	var spec := EngineSpec.new()
	spec.layout = "boxer"
	spec.cylinders = 6
	spec.bore_mm = 102.0
	spec.stroke_mm = 81.5
	spec.rod_ratio = 2.5
	spec.compression_ratio = 12.5
	spec.bank_angle = 180.0
	spec.shared_v_crankpins = false
	spec.fire_deg = [0.0, 120.0, 240.0, 360.0, 480.0, 600.0]
	spec.vehicle_type = "car"
	spec.engine_position = "rear"
	spec.drive_wheels = "rwd"
	spec.transmission_type = "dual_clutch"
	spec.gear_ratios = [3.75, 2.38, 1.72, 1.34, 1.11, 0.96, 0.84]
	spec.final_drive = 4.27
	spec.vehicle_kg = 1450.0

	var ok := true
	ok = ok and spec.crank_pin_count() == 3
	ok = ok and spec.crank_mass_kg() > 0.0 and is_finite(spec.crank_mass_kg())
	ok = ok and spec.crank_inertia() > 0.0 and is_finite(spec.crank_inertia())

	var model := EngineModel.new()
	root.add_child(model)
	model.build(spec, "test_boxer")
	ok = ok and model._pin_x.size() == 6
	ok = ok and model._pin_phase.size() == 6
	ok = ok and is_equal_approx(model._pin_x[0], model._pin_x[3])
	ok = ok and is_equal_approx(model._pin_x[1], model._pin_x[4])
	ok = ok and is_equal_approx(model._pin_x[2], model._pin_x[5])
	ok = ok and is_equal_approx(fposmod(model._pin_phase[3], 720.0), fposmod(-spec.fire_deg[3], 720.0))
	ok = ok and is_equal_approx(fposmod(model._pin_phase[3] - model._pin_phase[0], 720.0), 360.0)
	ok = ok and model._crank_node.throws.size() == 3
	var throw_angles := [model._crank_node.pin_angle(0), model._crank_node.pin_angle(1), model._crank_node.pin_angle(2)]
	throw_angles.sort()
	ok = ok and is_equal_approx(throw_angles[0], 0.0) and is_equal_approx(throw_angles[1], 120.0) and is_equal_approx(throw_angles[2], 240.0)
	ok = ok and model._pistons.size() == 6 and model._rods.size() == 6

	var sim := EngineSim.new()
	sim._build_cylinders(spec)
	ok = ok and sim.cylinders.size() == 6
	ok = ok and is_equal_approx(fposmod(sim.cylinders[3].phi - sim.cylinders[0].phi, 720.0), 360.0)

	print("pins x: ", model._pin_x)
	print("phases: ", model._pin_phase)
	print("throws: ", model._crank_node.throws.size(), " angles: ", model._crank_node.pin_angle(0), " ", model._crank_node.pin_angle(1), " ", model._crank_node.pin_angle(2))
	print("sim phis: ", sim.cylinders[0].phi, " ", sim.cylinders[3].phi)
	print("RESULT: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)