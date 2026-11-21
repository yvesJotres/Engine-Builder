extends SceneTree
# t_ca171b48 run93 — isolate the WOT dyno move on the ITB bikes.
# Same hold protocol as dyno_regression_test.gd (_hold: forced omega, 16 revs, cycle_brake_torque,
# audio layout set). For each ITB bike print rear-wheel hp at 3 rpm with the coupled ITB node ON
# (shipping) vs individual_throttles OFF (shared manifold), plus mean node pressure / supply at WOT.
# If OFF restores the pre-ITB power and ON sits node<<supply, the coupled node over-restricts WOT flow.
const DT := 1.0 / 2400.0

func _hold(sim: EngineSim, spec: EngineSpec, rpm: float) -> float:
	var revs := 0.0
	sim.running = true
	while revs < 16.0:
		sim.omega = rpm * TAU / 60.0
		sim.rpm = rpm
		sim.step(DT, spec, 1.0, true, false, true, false, 1.0)
		revs += rpm * DT / 60.0
	return sim.cycle_brake_torque

func _rear_hp(tq: float, rpm: float) -> float:
	return Units.power_kw(tq, rpm) / 0.7457 * EngineSim.DRIVE_EFFICIENCY

func _bike(id: String, rpms: Array) -> void:
	print("\n== %s" % id)
	for itb_on in [true, false]:
		var spec: EngineSpec = DynoRunner.spec_for(id)
		spec.individual_throttles = itb_on
		var sim := EngineSim.new()
		sim.audio_enabled = false
		sim.physics_dt = DT
		sim.set_audio_layout(ExhaustLayout.build(spec, [], Vector3(0.0, 2.0, 0.0), Ground.Y, Vector3(0.0, 3.0, -5.95)), spec.cylinders)
		var line := "ITB=%s " % ("ON " if itb_on else "OFF")
		for rpm in rpms:
			var tq := _hold(sim, spec, rpm)
			var hp := _rear_hp(tq, rpm)
			var node_mean := 0.0
			var sup: float = sim.intake.supply_pa
			for c in sim.cylinders:
				node_mean += float(c.node_p)
			node_mean /= float(maxi(sim.cylinders.size(), 1))
			line += " | %5.0fhp=%6.1f node/sup=%.3f" % [rpm, hp, node_mean / maxf(sup, 1.0)]
		print(line)

func _init() -> void:
	await process_frame
	_bike("yamaha_yzf_r1m", [4200.0, 9400.0, 13000.0])
	_bike("honda_cbr1000rrr_sp", [4000.0, 9000.0, 13900.0])
	quit(0)