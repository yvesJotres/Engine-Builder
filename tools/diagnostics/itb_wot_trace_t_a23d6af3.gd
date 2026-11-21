extends SceneTree
# t_a23d6af3 instrument — where is the WOT pressure drop created?
# Per-cylinder node_p / port_p / runner_q time series + plate inflow vs runner draw,
# on the exact dyno _hold protocol. Run with USE_NATIVE=0 to force the GD twin.
const DT := 1.0 / 2400.0

func _hold(sim: EngineSim, spec: EngineSpec, rpm: float, revs: float) -> void:
	var r := 0.0
	sim.running = true
	while r < revs:
		sim.omega = rpm * TAU / 60.0
		sim.rpm = rpm
		sim.step(DT, spec, 1.0, true, false, true, false, 1.0)
		r += rpm * DT / 60.0

func _init() -> void:
	await process_frame
	var use_native := OS.get_environment("USE_NATIVE") != "0"
	Cylinder.use_native = use_native
	print("path=%s native_state_size=%d config_size=%d" % ["native" if use_native else "gd", Cylinder._native_state_size, Cylinder._native_config_size])
	var spec: EngineSpec = DynoRunner.spec_for("honda_cbr1000rrr_sp")
	var sim := EngineSim.new()
	sim.audio_enabled = false
	sim.physics_dt = DT
	sim.set_audio_layout(ExhaustLayout.build(spec, [], Vector3(0.0, 2.0, 0.0), Ground.Y, Vector3(0.0, 3.0, -5.95)), spec.cylinders)
	_hold(sim, spec, 9000.0, 16.0)
	print("after hold: hp=%.1f tq=%.1f" % [Units.power_kw(sim.cycle_brake_torque, 9000.0) / 0.7457 * EngineSim.DRIVE_EFFICIENCY, sim.cycle_brake_torque])
	for ci in sim.cylinders.size():
		var c: Cylinder = sim.cylinders[ci]
		print("cyl%d node_p=%.0f port_p=%.0f runner_q=%.4f kg/s node_vol=%.5f m3 plate_a=%.5f m2 supply=%.0f" % [
			ci, c.node_p, c.port_p, c.runner_q, c.node_volume, c.node_plate_area, c.node_supply])
	var drawn_tot := 0.0
	for ci in sim.cylinders.size():
		drawn_tot += float(sim.intake.node_drawn(ci))
	print("intake: plate_inflow=%.4f kg/s bypass=%.4f drawn=%.4f pressure=%.0f supply=%.0f" % [
		sim.intake.plate_inflow, sim.intake.bypass_inflow, drawn_tot, sim.intake.pressure, sim.intake.supply_pa])
	# one crank revolution at 0.5 deg resolution: node trajectory per cylinder
	var n := sim.cylinders.size()
	var steps := int(720.0 / (9000.0 * DT / 60.0 * 360.0 / TAU)) # steps per 720 deg
	print("steps per 720deg ~ %d" % steps)
	var deg_per_step := 9000.0 * DT / 60.0 * 360.0 / TAU
	print("deg_per_step=%.3f" % deg_per_step)
	var lines: Array[String] = []
	var np_min := PackedFloat64Array(); np_min.resize(n); np_min.fill(1e9)
	var np_max := PackedFloat64Array(); np_max.resize(n)
	var pp_min := PackedFloat64Array(); pp_min.resize(n); pp_min.fill(1e9)
	var pp_max := PackedFloat64Array(); pp_max.resize(n)
	var rq_min := PackedFloat64Array(); rq_min.resize(n); rq_min.fill(1e9)
	var rq_max := PackedFloat64Array(); rq_max.resize(n); rq_max.fill(-1e9)
	var k := 0
	while k < steps:
		sim.omega = 9000.0 * TAU / 60.0
		sim.rpm = 9000.0
		sim.step(DT, spec, 1.0, true, false, true, false, 1.0)
		for ci in n:
			var c: Cylinder = sim.cylinders[ci]
			np_min[ci] = minf(np_min[ci], c.node_p); np_max[ci] = maxf(np_max[ci], c.node_p)
			pp_min[ci] = minf(pp_min[ci], c.port_p); pp_max[ci] = maxf(pp_max[ci], c.port_p)
			rq_min[ci] = minf(rq_min[ci], c.runner_q); rq_max[ci] = maxf(rq_max[ci], c.runner_q)
		if k % 4 == 0:
			var row := "%6.1fdeg" % (k * deg_per_step)
			for ci in n:
				var c: Cylinder = sim.cylinders[ci]
				row += " | c%d n=%6.0f p=%6.0f q=%7.3f" % [ci, c.node_p, c.port_p, c.runner_q]
			lines.append(row)
		k += 1
	for row in lines:
		print(row)
	# Mass integral at DT2 < MAX_FLOW_DT so the lead takes ONE flow substep per step: node_plate_mass is a
	# per-advance accumulator (reset each advance), so at the protocol DT (sub=2) an outside reader only sees
	# the last substep. Same physics, finer outer step - the conservation gate covers the protocol DT itself.
	# 54 steps of 13.333 deg = exactly 720 deg, so node storage returns to its start phase (steady state).
	var steps2 := 54
	var DT2 := (720.0 / steps2) / 360.0 / (9000.0 / 60.0) # 13.333 deg in seconds at 9000 rpm; < MAX_FLOW_DT -> sub=1
	sim.physics_dt = DT2 # step() is a fixed-step accumulator: physics_dt must equal the call delta for 1 advance/call
	var acc_plate := PackedFloat64Array(); acc_plate.resize(n)
	var acc_draw := PackedFloat64Array(); acc_draw.resize(n)
	for k2 in steps2:
		sim.omega = 9000.0 * TAU / 60.0
		sim.rpm = 9000.0
		sim.step(DT2, spec, 1.0, true, false, true, false, 1.0)
		for ci in n:
			var c: Cylinder = sim.cylinders[ci]
			acc_plate[ci] += c.node_plate_mass + c.node_bypass_mass
			acc_draw[ci] += float(sim.intake.node_drawn(ci)) * DT2
		if k2 < 3:
			var c0: Cylinder = sim.cylinders[0]
			print("dbg k2=%d plate_m=%.6f g drawn_rate=%.4f g/s node_p=%.0f" % [k2, c0.node_plate_mass * 1000.0, float(sim.intake.node_drawn(0)) * 1000.0, c0.node_p])
	for ci in n:
		print("cyl%d over 720deg: plate+bypass=%.4f g drawn=%.4f g | node [%.0f..%.0f] port [%.0f..%.0f] q [%.3f..%.3f]" % [
			ci, acc_plate[ci] * 1000.0, acc_draw[ci] * 1000.0, np_min[ci], np_max[ci], pp_min[ci], pp_max[ci], rq_min[ci], rq_max[ci]])
	quit(0)
