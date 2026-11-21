extends SceneTree

# t_64c477db gas-exchange diagnostic: gate-protocol 21-point curve PLUS a per-cycle
# gas-exchange ledger (overlap push-back, exhaust backflow, residual, IVC state, throat Mach).
# Measurement only — reads kernel state, changes no model. Same hold protocol as
# dyno_full_curve.gd / dyno_regression_test.gd (dt=1/2400, 16 held revs, wheel hp = crank x 0.93).
# Run: godot --headless --path . -s res://tools/diagnostics/gas_exchange_diag.gd -- <preset> <rpm,rpm,...|all> [key=value ...] [wave=1] [exhaust=1] [bp=0]
#   wave=1    : opt-in 1D intake runner (IntakeRunnerGas, GDScript path)
#   exhaust=1 : opt-in 1D exhaust pipe solver (sim.exhaust_solver)
#   bp=0      : mean backpressure pumping friction off (cylinder boundary unchanged: P0)

func _init() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("usage: gas_exchange_diag.gd -- <preset> <rpm,rpm,...|all> [overrides] [wave=1] [exhaust=1] [bp=0]")
		quit(2)
		return
	var preset: String = args[0]
	if not Presets.PRESETS.has(preset):
		printerr("no preset " + preset)
		quit(2)
		return
	var spec := EngineSpec.new()
	for k in Presets.PRESETS[preset]:
		if k in spec:
			spec.set(k, Presets.PRESETS[preset][k])
	var wave := false
	var pipe := false
	var bp_on := true
	for i in range(2, args.size()):
		var a: String = args[i]
		if a == "wave=1":
			wave = true
			continue
		if a == "exhaust=1":
			pipe = true
			continue
		if a == "bp=0":
			bp_on = false
			continue
		var kv: PackedStringArray = a.split("=")
		if kv[1] == "true" or kv[1] == "false":
			spec.set(kv[0], kv[1] == "true")
		else:
			spec.set(kv[0], float(kv[1]))
	var rpms: Array[float] = []
	var refs: Dictionary = {}
	if args[1] == "all":
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/dyno/%s.json" % preset))
		for s in data.get("power_samples", []):
			var rpm := float(s[0])
			var measured := float(s[1])
			if rpm <= 3000.0 or measured <= 3.0 or rpm >= spec.redline_rpm * 0.99:
				continue
			rpms.append(rpm)
			refs[rpm] = measured
	else:
		for rpm_s in args[1].split(","):
			rpms.append(float(rpm_s))
	var sim := EngineSim.new()
	sim.audio_enabled = false
	sim.physics_dt = 1.0 / 2400.0
	sim.backpressure_enabled = bp_on
	sim.set_audio_layout(ExhaustLayout.build(spec, [], Vector3(0.0, 2.0, 0.0), Ground.Y, Vector3(0.0, 3.0, -5.95)), spec.cylinders)
	if pipe:
		sim.exhaust_solver = true
	if wave:
		sim.step(sim.physics_dt, spec, 0.0, false, false, true, false, 1.0)
		for c in sim.cylinders:
			c.intake_wave = IntakeRunnerGas.new(c.runner_length, c.runner_area)
	var ivo := spec.intake_open_deg()
	var ivc := spec.intake_close_deg()
	var evo := spec.exhaust_open_deg()
	var evc := spec.exhaust_close_deg()
	print("preset=%s overrides=[%s] wave=%s pipe=%s bp=%s dt=%.6f native=%s throat_mm2=%.1f port_k=%.2f overlap_seat_deg=%.2f ivo=%.2f ivc=%.2f evo=%.2f evc=%.2f" % [
		preset, " ".join(args.slice(2)), str(wave), str(pipe), str(bp_on), sim.physics_dt,
		str(Cylinder.native_available and Cylinder.use_native), spec.intake_port_throat_mm2, spec.intake_port_loss_k,
		evc - ivo, ivo, ivc, evo, evc])
	print("# curve")
	print("rpm ref_hp sim_wheel_hp delta_pct")
	var curve: Array[String] = []
	var ledger: Array[String] = []
	var sum_abs := 0.0
	var worst := 0.0
	var worst_at := 0.0
	var n := 0
	for rpm in rpms:
		var dt := sim.physics_dt
		var revs := 0.0
		sim.running = true
		# instrumentation state, cylinder 0, last 4 revolutions (2 full cycles)
		var ov_prev := 0.0
		var ov_bank: Array[float] = []
		var exback := 0.0
		var exback_cycles := 0
		var exback_acc := 0.0
		var pp_min := 1e9
		var mach_max := 0.0
		var curtain_max := 0.0
		var bp_acc := 0.0
		var bp_n := 0
		var phi_prev := -1.0
		var window := false
		while revs < 16.0:
			sim.omega = rpm * TAU / 60.0
			sim.rpm = rpm
			sim.step(dt, spec, 1.0, true, false, true, false, 1.0)
			revs += rpm * dt / 60.0
			if revs >= 12.0 and sim.cylinders.size() > 0:
				window = true
				var c0: Cylinder = sim.cylinders[0]
				# kernel-integrated overlap push-back: _overlap_out accumulates at kernel
				# substep resolution and is zeroed at IVC; a drop banks the cycle total.
				var ov := c0._overlap_out
				if ov < ov_prev - 1e-12 and ov_prev > 0.0:
					ov_bank.append(ov_prev)
				ov_prev = ov
				# exhaust-side backflow estimate at sim-step resolution (mean path: p_ex=P0)
				var in_lift := Cylinder.valve_lift(spec, true, c0.phi)
				var ex_lift := Cylinder.valve_lift(spec, false, c0.phi)
				if in_lift > 0.0 and ex_lift > 0.0:
					var p_ex_b := Cylinder.P0
					var t_ex_b := Cylinder.T0
					if pipe and sim.exhaust != null:
						p_ex_b = sim.exhaust.port_pressure(0)
						t_ex_b = sim.exhaust.port_temperature(0)
					if p_ex_b > c0.pressure:
						var a_ex := minf(2.0 * PI * c0.exhaust_valve_d * ex_lift, 0.5 * PI * c0.exhaust_valve_d * c0.exhaust_valve_d) * c0.valve_cd * Cylinder.discharge_cd(ex_lift, c0.exhaust_valve_d) / (Cylinder.CD_VALVE * Cylinder.CD_VALVE)
						exback_acc += Cylinder.mass_flow(a_ex, p_ex_b, t_ex_b, c0.pressure, c0.temp) * dt
				if phi_prev >= 0.0 and c0.phi < phi_prev - 360.0:
					exback_cycles += 1
					exback += exback_acc
					exback_acc = 0.0
				phi_prev = c0.phi
				pp_min = minf(pp_min, c0.port_p)
				var rho_port := c0.port_p / (Cylinder.R * Cylinder.T0)
				var a_sound := sqrt(Cylinder.G * Cylinder.R * Cylinder.T0)
				mach_max = maxf(mach_max, absf(c0.runner_q) / maxf(rho_port * c0.port_throat_area * a_sound, 1e-9))
				curtain_max = maxf(curtain_max, minf(2.0 * PI * c0.intake_valve_d * in_lift, 0.5 * PI * c0.intake_valve_d * c0.intake_valve_d))
				bp_acc += sim.backpressure_gauge_pa
				bp_n += 1
		var tq := sim.cycle_brake_torque
		var ve := EngineMetrics.volumetric_efficiency(sim)
		var fresh := 0.0
		var resid_f := 0.0
		for c in sim.cylinders:
			fresh += c.last_fresh_kg
			resid_f += c.last_residual_fraction
		fresh = fresh / maxf(float(sim.cylinders.size()), 1.0) * 1e6
		resid_f /= maxf(float(sim.cylinders.size()), 1.0)
		var c0: Cylinder = sim.cylinders[0]
		var hp := Units.power_kw(tq, rpm) / 0.7457
		var got := hp * EngineSim.DRIVE_EFFICIENCY
		var imep := EngineMetrics.imep_pa(sim)
		var bmep := EngineMetrics.bmep_pa(sim)
		var fmep := EngineMetrics.fmep_pa(sim)
		var ovpush := 0.0
		for v in ov_bank:
			ovpush += v
		ovpush = ovpush / maxf(float(ov_bank.size()), 1.0) * 1e6
		var exback_mg := exback / maxf(float(exback_cycles), 1.0) * 1e6
		# required figures from the reference, undoing the x0.93 wheel factor;
		# VE_req scales the model VE by the IMEP ratio (IMEP/mg flatness checked in the ledger)
		var ref_hp: float = refs.get(rpm, 0.0)
		var imep_req := 0.0
		var ve_req := 0.0
		var fresh_req := 0.0
		var delta := 0.0
		if ref_hp > 0.0:
			var crank_kw := ref_hp * 0.7457 / EngineSim.DRIVE_EFFICIENCY
			var tq_req := crank_kw * 1000.0 / (rpm * TAU / 60.0)
			imep_req = tq_req * 4.0 * PI / (spec.displacement_cc * 1e-6)
			ve_req = ve * imep_req / maxf(imep, 1.0)
			fresh_req = fresh * imep_req / maxf(imep, 1.0)
			delta = (got - ref_hp) / ref_hp
			sum_abs += absf(delta)
			if absf(delta) > absf(worst):
				worst = delta
				worst_at = rpm
			n += 1
			curve.append("%.0f %.2f %.2f %+.2f" % [rpm, ref_hp, got, delta * 100.0])
		ledger.append("%.0f %.2f %.3f %.1f %.3f %.1f %.2f %.2f %.1f %.1f %.2f %.2f %.2f %.2f %.1f %.1f %.3f %.0f %.1f %.2f %.3f %.1f %.0f %.0f" % [
			rpm, tq, ve, fresh, resid_f, c0._residual_kg * 1e6, ovpush, exback_mg,
			c0._ivc_p / 1000.0, c0._ivc_t - 273.15, c0.compression_ratio_effective(),
			imep / 1e5, bmep / 1e5, fmep / 1e5,
			bp_acc / maxf(float(bp_n), 1.0) / 1000.0, pp_min / 1000.0, mach_max,
			curtain_max * 1e6, hp, imep_req / 1e5, ve_req, fresh_req,
			EngineMetrics.exhaust_temp_c(sim), EngineMetrics.o2_lambda(sim)])
	for line in curve:
		print(line)
	if n > 0:
		print("n=%d mean_abs_pct=%.2f worst_pct=%+.2f at %.0f rpm" % [n, sum_abs / float(n) * 100.0, worst * 100.0, worst_at])
	print("# ledger")
	print("rpm tq ve fresh_mg resid_frac resid_mg ovpush_mg exback_mg ivc_p_kpa ivc_t_c eff_cr imep_bar bmep_bar fmep_bar bp_kpa portp_min_kpa mach_throat curtain_mm2 hp_crank imep_req_bar ve_req fresh_req_mg egt_c lambda")
	for line in ledger:
		print(line)
	quit(0)
