extends SceneTree

const OilPressure = preload("res://scripts/sim/oil_pressure.gd")

func _init() -> void:
	var cold := OilPressure.solve(6000.0, 1e-6, 1.0, 0.2, 0.1, 1e-9, 100000.0, 1e-9)
	assert(is_equal_approx(cold.pressure_pa, 133333.3333333333))
	assert(absf(cold.pump_flow_m3_s - cold.gallery_flow_m3_s - cold.relief_flow_m3_s) < 1e-12)
	var warm := OilPressure.solve(6000.0, 1e-6, 1.0, 0.1, 0.1, 1e-9, 100000.0, 1e-9)
	assert(is_equal_approx(warm.pressure_pa, 100000.0))
	assert(warm.relief_flow_m3_s == 0.0)
	assert(OilPressure.solve(0.0, 1e-6, 1.0, 0.1, 0.1, 1e-9, 100000.0, 1e-9).pressure_pa == 0.0)
	assert(OilPressure.solve(6000.0, 1e-6, 1.0, 0.0, 0.1, 1e-9, 100000.0, 1e-9).is_empty())
	assert(OilPressure.solve(NAN, 1e-6, 1.0, 0.1, 0.1, 1e-9, 100000.0, 1e-9).is_empty())
	# the two data sheet points come back, and cold oil is thicker than warm
	assert(absf(OilPressure.viscosity_pa_s(40.0) - 85.9e-6 * 849.0) < 1e-5)
	assert(absf(OilPressure.viscosity_pa_s(100.0) - 13.4e-6 * 849.0) < 1e-5)
	assert(OilPressure.viscosity_pa_s(20.0) > OilPressure.viscosity_pa_s(40.0))
	for c in [20.0, 40.0, 60.0, 80.0, 100.0, 120.0]:
		print("viscosity ", c, " C: ", snappedf(OilPressure.viscosity_pa_s(c) * 1000.0, 0.1), " mPa.s")
	var spec := EngineSpec.new()
	var sim := EngineSim.new()
	sim._update_oil_pressure(spec)
	assert(sim.oil_pressure_result.is_empty())
	spec.oil_pressure_enabled = true
	assert(not spec.validation_problem().is_empty())
	spec.oil_pump_ratio = 0.5
	spec.oil_pump_displacement_m3_rev = 1e-6
	spec.oil_pump_efficiency = 1.0
	spec.oil_viscosity_pa_s = OilPressure.viscosity_pa_s(100.0) # the conductances are quoted at 100 C
	spec.oil_viscosity_min_c = 90.0
	spec.oil_viscosity_max_c = 110.0
	spec.oil_gallery_conductance_m3_s_pa = 1e-9
	spec.oil_relief_pressure_pa = 100000.0
	spec.oil_relief_conductance_m3_s_pa = 1e-9
	sim.step(1.0 / 60.0, spec, 0.0, false, false, false, false, 1.0)
	assert(sim.oil_pressure_result.pressure_pa == 0.0)
	sim.step(0.05, spec, 0.0, false, true, false, false, 1.0)
	assert(sim.rpm > 0.0 and sim.oil_pressure_result.pressure_pa > 0.0)
	spec.oil_viscosity_min_c = 101.0
	sim.step(0.01, spec, 0.0, false, false, false, false, 1.0)
	assert(sim.oil_pressure_result.is_empty())
	spec.oil_viscosity_min_c = 90.0
	spec.oil_pressure_enabled = false
	sim.step(0.01, spec, 0.0, false, false, false, false, 1.0)
	assert(sim.oil_pressure_result.is_empty())
	spec.oil_pressure_enabled = true
	sim.rpm = 12000.0
	sim.oil_c = 100.0
	sim._update_oil_pressure(spec)
	assert(is_equal_approx(sim.oil_pressure_result.pressure_pa, 100000.0))
	sim.oil_c = 111.0
	sim._update_oil_pressure(spec)
	assert(sim.oil_pressure_result.is_empty())
	spec.oil_pressure_enabled = false
	sim.oil_c = 100.0
	sim._update_oil_pressure(spec)
	assert(sim.oil_pressure_result.is_empty())
	print("oil pressure: PASS")
	quit()
