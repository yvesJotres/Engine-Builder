extends SceneTree

# t_ca171b48 — ITB closed-throttle mass balance (numerics gate instrument).
# Crank a Fireblade to catch, then COMMANDED-SHUT throttle. Per substep the node step books
#   Δnode_mass = (plate_inflow + bypass_inflow - Σ node_drawn) * dt
# where plate/bypass_inflow are the exact linearised orifice flows the step used (engine_air.gd
# _step_throttle_bodies). Any positive residual is mass CREATED by a pressure clamp. Also logs
# node pressure extrema, floor/port-clamp firings, runner flow, torque sign and fresh charge.
# Run: godot --headless --path . -s res://tools/diagnostics/itb_mass_balance_probe.gd
const DT := 1.0 / 4800.0
const PRESET := "honda_cbr1000rrr_sp"

func _init() -> void:
	await process_frame
	var spec: EngineSpec = DynoRunner.spec_for(PRESET)
	var sim := EngineSim.new()
	sim.audio_enabled = false
	sim.physics_dt = DT
	sim.fuel.set_kind(spec.fuel)
	var n := spec.cylinders
	var body_area := PI * pow(maxf(spec.throttle_bore_mm, 1.0) * 0.0005, 2.0)
	var vol := body_area * maxf(spec.throttle_body_length_mm, 1.0) * 0.001
	var runner_vol := PI * pow(spec.runner_bore_mm * 0.0005, 2.0) * spec.runner_length_m
	print("itb=%s bore=%.1f body_len=%.1f V_node=%.6f V_runner=%.6f runner_L=%.3f idle_air_scale=%.2f" % [
		spec.individual_throttles, spec.throttle_bore_mm, spec.throttle_body_length_mm, vol, runner_vol, spec.runner_length_m, spec.idle_air_scale])
	# crank to catch
	var guard := 0
	while (not sim.running or sim.rpm < spec.idle_target_rpm * 1.2) and guard < 20 * 4800:
		sim.step(DT, spec, 0.0, true, true, false, false, 1.0)
		guard += 1
	print("caught after %.2f s at %.0f rpm; now SHUT throttle" % [guard / 4800.0, sim.rpm])
	var p_before := PackedFloat64Array()
	for i in n:
		p_before.append(sim.cylinders[i].node_p)
	var mass_err_sum := 0.0
	var mass_err_abs := 0.0
	var mass_created := 0.0 # positive residual only (clamp rectification)
	var floor_hits := 0
	var port_lo_hits := 0
	var port_hi_hits := 0
	var node_lo := 1e12
	var node_hi := -1e12
	var q_lo := 1e12
	var q_hi := -1e12
	var drawn_sum := 0.0
	var bypass_sum := 0.0
	var plate_sum := 0.0
	var tq_sum := 0.0
	var fresh_sum := 0.0
	var samples := 0
	var steps := int(6.0 * 4800.0)
	var sec_drawn := 0.0
	var sec_bypass := 0.0
	var sec_err := 0.0
	var sec_floor := 0
	for s in steps:
		sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
		var tk: float = sim.intake.charge_temp_k
		var dp_mass := 0.0
		var drawn := 0.0
		for i in n:
			var pa: float = sim.cylinders[i].node_p
			dp_mass += (pa - p_before[i]) * vol / (EngineAir.R_AIR * tk)
			p_before[i] = pa
			node_lo = minf(node_lo, pa)
			node_hi = maxf(node_hi, pa)
			if pa <= EngineAir.MIN_PRESSURE * 1.0001:
				floor_hits += 1
				sec_floor += 1
			drawn += sim.intake.node_drawn(i)
			var c: Cylinder = sim.cylinders[i]
			q_lo = minf(q_lo, c.runner_q)
			q_hi = maxf(q_hi, c.runner_q)
			if c.port_p <= 1000.001:
				port_lo_hits += 1
			if c.port_p >= 3.0 * sim.intake.supply_pa - 1.0:
				port_hi_hits += 1
		var inflow: float = sim.intake.plate_inflow + sim.intake.bypass_inflow
		var booked := (inflow - drawn) * DT
		var err := dp_mass - booked # >0 = mass created
		mass_err_sum += err
		mass_err_abs += absf(err)
		mass_created += maxf(err, 0.0)
		drawn_sum += drawn * DT
		bypass_sum += sim.intake.bypass_inflow * DT
		plate_sum += sim.intake.plate_inflow * DT
		sec_drawn += drawn * DT
		sec_bypass += sim.intake.bypass_inflow * DT
		sec_err += err
		tq_sum += sim.torque
		fresh_sum += sim.cylinders[0].last_fresh_kg * 1000.0
		samples += 1
		if (s + 1) % 4800 == 0:
			print("t %.1f rpm %6.0f tq %7.1f drawn %6.2f g/s bypass %6.2f g/s node[%.0f..%.0f]Pa err %+8.3f mg/s floor %d" % [
				(s + 1) / 4800.0, sim.rpm, sim.torque, sec_drawn * 1000.0, sec_bypass * 1000.0,
				node_lo, node_hi, sec_err * 1e6, sec_floor])
			sec_drawn = 0.0
			sec_bypass = 0.0
			sec_err = 0.0
			sec_floor = 0
			node_lo = 1e12
			node_hi = -1e12
	print("== 6 s shut-throttle summary (%d substeps)" % steps)
	print("mean torque %.1f N*m  mean fresh %.1f mg  mean rpm %.0f" % [tq_sum / samples, fresh_sum / samples, sim.rpm])
	print("drawn %.3f g  bypass %.3f g  plate %.3f g  (over 6 s)" % [drawn_sum * 1000.0, bypass_sum * 1000.0, plate_sum * 1000.0])
	print("mean drawn %.2f g/s  mean bypass %.2f g/s" % [drawn_sum / 6.0 * 1000.0, bypass_sum / 6.0 * 1000.0])
	print("mass error net %+.3f mg  abs %.3f mg  created(+ only) %.3f mg" % [mass_err_sum * 1e6, mass_err_abs * 1e6, mass_created * 1e6])
	print("node floor hits %d  port lo(1kPa) hits %d  port hi(3xsupply) hits %d" % [floor_hits, port_lo_hits, port_hi_hits])
	print("runner_q range [%.4f .. %.4f] kg/s" % [q_lo, q_hi])
	quit(0)
