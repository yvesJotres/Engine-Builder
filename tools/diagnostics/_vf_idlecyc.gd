extends SceneTree
# temporary: inside single idle cycles. args: preset [key=value ...]
func _init() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var spec := EngineSpec.new()
	for k in Presets.PRESETS[args[0]]:
		spec.set(k, Presets.PRESETS[args[0]][k])
	var solver := false
	for i in range(1, args.size()):
		var kv := args[i].split("=")
		if kv[0] == "gd":
			Cylinder.use_native = false
		elif kv[0] == "energy":
			pass # read by the frozen copy's cylinder.gd
		elif kv[0] == "coarse":
			pass
		elif kv[0] == "solver":
			solver = true
		elif kv[0] == "runner1d":
			Cylinder.use_runner_1d = kv[1] == "1"
		else:
			spec.set(kv[0], float(kv[1]))
	var sim := EngineSim.new()
	sim.audio_enabled = false
	sim.exhaust_solver = solver
	sim.set_audio_layout(ExhaustLayout.build(spec), spec.cylinders)
	for i in 900:
		sim.step(1.0 / 60.0, spec, 0.0, true, i < 180, false, false, 1.0)
	var pops := sim.backfire_count
	for i in 300:
		sim.step(1.0 / 60.0, spec, 0.0, true, false, false, false, 1.0)
	pops = sim.backfire_count - pops
	var pops2 := sim.backfire_count
	var c: Cylinder = sim.cylinders[0]
	var last := fposmod(c.phi, 720.0)
	var r := {}
	var sums := {}
	var n := 0
	var bad := 0
	var rpm_lo := 1e9
	var rpm_hi := 0.0
	var worst := []
	var ex := 0.0; var fuel0: float = sim.fuel_tank.mass_kg if sim.get("fuel_tank") != null else 0.0; var phi0 := c.phi; var steps := 0; var m0 := c.mass
	var runner_t := 0.0; var thr_t := 0.0; var hotmax := 0.0
	var pn := PackedFloat64Array(); pn.resize(24); pn.fill(0.0)
	var cy := pn.duplicate(); var cnt := pn.duplicate(); var inm := pn.duplicate()
	sim.physics_dt = 1.0 / 7200.0 if not "coarse" in args else sim.physics_dt
	var seen := c.phi
	for i in int(8.0 * 7200.0):
		sim.step(1.0 / 7200.0, spec, 0.0, true, false, false, false, 1.0)
		rpm_lo = minf(rpm_lo, sim.rpm)
		rpm_hi = maxf(rpm_hi, sim.rpm)
		var p := fposmod(c.phi, 720.0)
		ex += c.exhaust_mdot * 1e6 / 7200.0; steps += 1
		hotmax = maxf(hotmax, c._back_temp)
		var b := mini(int(p / 30.0), 23)
		pn[b] += c.node_p / 1000.0; cy[b] += c.pressure / 1000.0; cnt[b] += 1.0
		if c.phi != seen:
			inm[b] += (c.node_plate_mass + c.node_bypass_mass) * 1e6
		seen = c.phi
		if last < c.exhaust_open and p >= c.exhaust_open:
			r["burnt_evo"] = c._burnt
		if last < c.intake_open and p >= c.intake_open:
			r["cyl_ivo_kpa"] = c.pressure / 1000.0
			r["port_ivo_kpa"] = c.port_p / 1000.0
			r["node_ivo_kpa"] = c.node_p / 1000.0
			r["mass_ivo_mg"] = c.mass * 1e6
			r["temp_ivo"] = c.temp
			r["exh_in_mg"] = 0.0
		if p >= c.intake_open and p <= c.exhaust_close and r.has("exh_in_mg"):
			r["exh_in_mg"] -= c.exhaust_mdot * 1e6 / 7200.0
			r["back_mg"] = maxf(r.get("back_mg", 0.0), c._back_kg * 1e6)
		if last < c.exhaust_close and p >= c.exhaust_close:
			r["resid_evc_mg"] = c._residual_kg * 1e6
			r["node_evc_kpa"] = c.node_p / 1000.0
		if last < c.intake_close and p >= c.intake_close and r.has("resid_evc_mg") and r.has("burnt_evo"):
			r["node_ivc_kpa"] = c.node_p / 1000.0
			r["trap_mg"] = c.mass * 1e6
		if last > 600.0 and p < 120.0 and r.has("trap_mg"):
			r["resid"] = c.last_residual_fraction
			r["fresh_mg"] = c.last_fresh_kg * 1e6
			r["ca50"] = c.last_ca50
			r["b1090"] = c.last_burn_10_90
			r["rpm"] = sim.rpm
			r["spark"] = sim.ecu.get("spark_advance") if sim.ecu.get("spark_advance") != null else -1.0
			for k in r:
				sums[k] = sums.get(k, 0.0) + float(r[k])
			n += 1
			if r["burnt_evo"] < 0.5:
				bad += 1
				if worst.size() < 3:
					worst.append(r.duplicate())
			r = {}
		last = p
	var o := "%s | pops/5s %d (fine step, 8 s: %d) cycles %d part-burnt<50%% %d rpm %.0f-%.0f |" % [" ".join(args), pops, sim.backfire_count - pops2, n, bad, rpm_lo, rpm_hi]
	for k in sums:
		o += " %s %.3f" % [k, sums[k] / maxf(n, 1)]
	print(o)
	var l1 := "   node kPa by 30 deg:"; var l2 := "   cylinder kPa:"; var tot := 0.0
	for b in 24:
		l1 += " %d:%.0f" % [b * 30, pn[b] / maxf(cnt[b], 1.0)]; l2 += " %d:%.0f" % [b * 30, cy[b] / maxf(cnt[b], 1.0)]; tot += inm[b]
	var cyc := (c.phi - phi0) / 720.0
	print("   steps %d cycles by angle %.1f (phi per step %.3f) net exhaust mg/cycle %.1f, cyl mass change %.1f, back temp max %.0f" % [steps, cyc, (c.phi - phi0) / steps, ex / cyc, (c.mass - m0) * 1e6, hotmax])
	print(l1); print(l2)
	print("   air past throttle per cycle mg %.1f, closed-valve part %.1f, node volume cc %.0f runner cc %.0f, idle bypass mm2 %.2f" % [tot / maxf(n, 1), (tot - inm[11] - inm[12] - inm[13] - inm[14] - inm[15] - inm[16] - inm[17] - inm[18] - inm[19]) / maxf(n, 1), c.node_volume * 1e6, c.runner_area * c.runner_length * 1e6, sim.intake.bypass_area * 1e6])
	for w in worst:
		print("   bad: ", w)
	quit()
