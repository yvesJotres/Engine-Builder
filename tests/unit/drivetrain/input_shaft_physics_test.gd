extends SceneTree


func _init() -> void:
	var spec := EngineSpec.new()
	spec.gearbox_input_drag_nm = 0.0
	var sim := EngineSim.new()
	var inertia := 0.05
	var dt := 0.001
	var radius := EngineSim.tire_radius_m(spec)
	sim.gear.gear = 0
	sim.gear.gear_ratios = spec.gear_ratios
	sim.omega = 100.0
	sim.gearbox_input_omega = 10.0
	sim.clutch_engage = 0.0
	sim._advance_driveline(dt, spec, 0.0, inertia, 0.0, radius)
	assert(is_equal_approx(sim.omega, 100.0))
	assert(is_equal_approx(sim.gearbox_input_omega, 10.0))
	spec.gearbox_input_drag_nm = 0.02
	sim._advance_driveline(dt, spec, 0.0, inertia, 0.0, radius)
	assert(sim.gearbox_input_omega < 10.0)
	spec.gearbox_input_drag_nm = 0.0
	sim.gearbox_input_omega = 0.0
	sim.clutch_engage = 1.0
	var momentum := inertia * sim.omega
	for i in 1000:
		sim._advance_driveline(dt, spec, 0.0, inertia, 0.0, radius)
	var final_momentum := inertia * sim.omega + spec.gearbox_input_inertia_kgm2 * sim.gearbox_input_omega / spec.primary_ratio
	assert(absf(final_momentum - momentum) < 0.0001)
	assert(absf(sim.omega - sim.gearbox_input_omega * spec.primary_ratio) < 0.01)
	# Clutch friction can only dissipate energy, including at different physics step sizes.
	for step in [1.0 / 1200.0, 1.0 / 3600.0, 1.0 / 28800.0]:
		for engagement in [0.0, 0.3, 1.0]:
			var trial := EngineSim.new()
			trial.gear.gear = 0
			trial.omega = 100.0
			trial.gearbox_input_omega = 50.0
			trial.clutch_engage = engagement
			var energy_before := 0.5 * inertia * pow(trial.omega, 2) + 0.5 * spec.gearbox_input_inertia_kgm2 * pow(trial.gearbox_input_omega, 2)
			trial._advance_driveline(step, spec, 0.0, inertia, 0.0, radius)
			var energy_after := 0.5 * inertia * pow(trial.omega, 2) + 0.5 * spec.gearbox_input_inertia_kgm2 * pow(trial.gearbox_input_omega, 2)
			assert(energy_after <= energy_before + 0.00001)
	sim.gear.gear = 1
	sim.clutch_engage = 0.0
	sim.speed = 5.0
	var ratio := spec.primary_ratio * spec.final_drive * sim.gear.ratio()
	sim._advance_driveline(dt, spec, 0.0, inertia, ratio, radius)
	assert(absf(sim.gearbox_input_omega - sim.speed / radius * spec.final_drive * sim.gear.ratio()) < 0.0001)
	# Selecting a gear couples the independently spinning shaft to the wheel without creating momentum.
	var shift := EngineSim.new()
	shift.cell_mass_kg = 100.0
	shift.gear.gear_ratios = spec.gear_ratios
	shift.gear.gear = 1
	shift.clutch_engage = 0.0
	shift.speed = 5.0
	shift.gearbox_input_omega = 100.0
	shift._input_gear_initialized = true
	shift._input_previous_gear = 0
	var mass := shift.cell_mass_kg + spec.wheel_equivalent_kg()
	var drive := spec.final_drive * shift.gear.ratio() / radius
	var before := mass * shift.speed + spec.gearbox_input_inertia_kgm2 * drive * shift.gearbox_input_omega
	var before_energy := 0.5 * mass * pow(shift.speed, 2) + 0.5 * spec.gearbox_input_inertia_kgm2 * pow(shift.gearbox_input_omega, 2)
	shift._advance_driveline(dt, spec, 0.0, inertia, ratio, radius)
	var after := mass * shift.speed + spec.gearbox_input_inertia_kgm2 * drive * shift.gearbox_input_omega
	assert(absf(after - before) < 0.001)
	var after_energy := 0.5 * mass * pow(shift.speed, 2) + 0.5 * spec.gearbox_input_inertia_kgm2 * pow(shift.gearbox_input_omega, 2)
	assert(after_energy <= before_energy + 0.00001)
	print("input shaft physics: PASS")
	quit()
