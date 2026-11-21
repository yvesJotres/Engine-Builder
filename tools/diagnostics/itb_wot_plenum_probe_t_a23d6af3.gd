extends SceneTree
# t_a23d6af3 — where does the ITB-on vs ITB-off WOT hp gap come from? The node branch (ON) is fixed and
# transparent (node/supply=1.000); OFF is the untouched shared-plenum path. Measure the shared plenum
# pressure trajectory at WOT: if mean pm < supply, the gap is plenum fill-emptying dynamics, not the node.
const DT := 1.0 / 2400.0

func _hold(sim: EngineSim, spec: EngineSpec, rpm: float, revs: float) -> void:
	sim.running = true
	var r := 0.0
	while r < revs:
		sim.omega = rpm * TAU / 60.0
		sim.rpm = rpm
		sim.step(DT, spec, 1.0, true, false, true, false, 1.0)
		r += rpm * DT / 60.0

func _init() -> void:
	await process_frame
	for id in ["yamaha_yzf_r1m", "honda_cbr1000rrr_sp"]:
		var rpm := 13000.0 if id == "yamaha_yzf_r1m" else 13900.0
		for itb_on in [true, false]:
			var spec: EngineSpec = DynoRunner.spec_for(id)
			spec.individual_throttles = itb_on
			var sim := EngineSim.new()
			sim.audio_enabled = false
			sim.physics_dt = DT
			sim.set_audio_layout(ExhaustLayout.build(spec, [], Vector3(0.0, 2.0, 0.0), Ground.Y, Vector3(0.0, 3.0, -5.95)), spec.cylinders)
			_hold(sim, spec, rpm, 16.0)
			var sup: float = sim.intake.supply_pa
			var pmin := 1e9
			var pmax := -1e9
			var psum := 0.0
			var n := 0
			var steps := int(720.0 / (rpm * DT / 60.0 * 360.0))
			for k in steps:
				sim.omega = rpm * TAU / 60.0
				sim.rpm = rpm
				sim.step(DT, spec, 1.0, true, false, true, false, 1.0)
				var p: float = sim.intake.pressure if not itb_on else float(sim.cylinders[0].node_p)
				pmin = minf(pmin, p); pmax = maxf(pmax, p); psum += p; n += 1
			var hp := Units.power_kw(sim.cycle_brake_torque, rpm) / 0.7457 * EngineSim.DRIVE_EFFICIENCY
			print("%s ITB=%s hp=%.1f | %s over 720deg: min=%.0f mean=%.0f max=%.0f Pa | mean/supply=%.4f (supply=%.0f)" % [
				id, "ON " if itb_on else "OFF", hp, "node_p[c0]" if itb_on else "plenum_p", pmin, psum / n, pmax, (psum / n) / sup, sup])
	quit(0)
