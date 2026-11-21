extends SceneTree

# Held-rpm WOT loss ledger. Neutral, throttle 1.0, crank speed pinned each fine step. Prints VE, IMEP, gross/pumping split
# (integral of p dV from cylinder 0, sampled every STEP_DEG), friction, brake MEP and the Taylor inlet Mach index.
# Run: godot --headless --path . -s tools/diagnostics/agent_ledger_held.gd -- ducati_panigale_v4 7000,10000,13000 [key=value]

const IntakeRunnerGas := preload("res://scripts/intake/intake_runner_gas.gd")
const STEP_DEG := 2.0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var preset_id := args[0]
	var spec := DynoRunner.spec_for(preset_id)
	for i in range(2, args.size()):
		var kv: PackedStringArray = args[i].split("=")
		spec.set(kv[0], float(kv[1]))
	print("preset %s bore %.1f stroke %.1f vd %.1f cc cr %.1f valve_cd %.2f intake %.1f x2 lift %.1f exh %.1f lift %.1f" % [preset_id, spec.bore_mm, spec.stroke_mm, spec.displacement_cc, spec.compression_ratio, spec.valve_cd, spec.intake_valve_mm, spec.intake_lift_mm, spec.exhaust_valve_mm, spec.exhaust_lift_mm])
	print("rpm, VE, IMEPnet_kPa, gross_kPa, pump_kPa, fric_kPa(imep-bmep), BMEP_kPa, bhp(held,cyc), Sp_m/s, Z_curtain, Z_full2valve, lambda, intake_kPa, CA50, burn1090")
	for r in args[1].split(","):
		_run(spec, float(r))
	quit(0)


func _run(spec: EngineSpec, target: float) -> void:
	var sim := EngineSim.new()
	sim.fuel.set_kind(spec.fuel)
	sim.exhaust_solver = OS.get_environment("LEDGER_WAVES") == "1"
	var h := 1.0 / 60.0
	var frames := 0
	while not sim.running and frames < 3600:
		sim.step(h, spec, 0.0, true, true, false, false, 1.0)
		frames += 1
	if OS.get_environment("LEDGER_INTAKE") == "1":
		for c in sim.cylinders:
			c.intake_wave = IntakeRunnerGas.new(c.runner_length, c.runner_area, float(OS.get_environment("LEDGER_CELL")) if OS.get_environment("LEDGER_CELL") != "" else 0.01)
	var w := target * TAU / 60.0
	# warm up coarse (dyno step) holding rpm
	sim.physics_dt = 1.0 / 2400.0
	for i in int(3.0 * 2400.0):
		sim.omega = w
		sim.rpm = target
		sim.step(sim.physics_dt, spec, 1.0, true, false, false, false, 1.0)
	sim.physics_dt = STEP_DEG / (6.0 * target)
	var cyl: Cylinder = sim.cylinders[0]
	var pump := 0.0
	var gross := 0.0
	var n_cyc := 0
	var steps_per_cycle := int(720.0 / STEP_DEG)
	var imep_s := 0.0
	var bmep_s := 0.0
	var ve_s := 0.0
	var lam_s := 0.0
	var ip_s := 0.0
	var ca50_s := 0.0
	var b_s := 0.0
	var n_meas := 0
	var prev_phi := cyl.phi
	var prev_p := cyl.pressure
	var prev_v := cyl.volume(cyl.phi)
	var work_gross := 0.0
	var work_pump := 0.0
	var cycles_done := 0
	var pk_p := 0.0
	var pk_phi := 0.0
	var total_steps := steps_per_cycle * 30
	for s in total_steps:
		sim.omega = w
		sim.rpm = target
		sim.step(sim.physics_dt, spec, 1.0, true, false, false, false, 1.0)
		var phi := cyl.phi
		var p: float = cyl.pressure
		var v: float = cyl.volume(phi)
		var dv := v - prev_v
		var pm := 0.5 * (p + prev_p)
		# firing TDC is phi 0: 540..720 + 0..180 compression+power (gross), 180..540 exhaust+intake (pumping)
		var a := fposmod(prev_phi, 720.0)
		if a < 180.0 or a >= 540.0:
			work_gross += pm * dv
		else:
			work_pump += pm * dv
		if fposmod(phi, 720.0) < fposmod(prev_phi, 720.0):
			if s > steps_per_cycle * 5:
				gross += work_gross / cyl.swept
				pump += work_pump / cyl.swept
				cycles_done += 1
				imep_s += EngineMetrics.imep_pa(sim)
				bmep_s += EngineMetrics.bmep_pa(sim)
				ve_s += EngineMetrics.volumetric_efficiency(sim)
				var l := sim.o2_lambda()
				lam_s += l if l < 50.0 else 0.0
				ip_s += sim.intake.pressure
				ca50_s += EngineMetrics.ca50_deg(sim)
				b_s += EngineMetrics.burn_10_90_deg(sim)
			work_gross = 0.0
			work_pump = 0.0
		if p > pk_p and s > steps_per_cycle * 5:
			pk_p = p
			pk_phi = fposmod(phi, 720.0)
		prev_phi = phi
		prev_p = p
		prev_v = v
	var n := float(maxi(cycles_done, 1))
	var imep := imep_s / n
	var bmep := bmep_s / n
	var vd := EngineMetrics.swept_m3(sim)
	var bhp := Units.w_to_hp(bmep * vd * target / 120.0)
	var sp := 2.0 * spec.stroke_mm * 0.001 * target / 60.0
	var ap := PI * 0.25 * pow(spec.bore_mm * 0.001, 2.0)
	var d := spec.intake_valve_mm * 0.001
	var lift := spec.intake_lift_mm * 0.001
	var ai_curtain := minf(2.0 * PI * d * lift, 0.5 * PI * d * d)
	var ai_full := 0.5 * PI * d * d
	var a_s := 343.0
	print("%5d  VE %.3f  imep %.0f  gross %.0f  pump %.0f  fric %.0f  bmep %.0f  bhp %.1f  Sp %.1f  Z_cur %.3f  Z_full %.3f  lam %.3f  Pint %.1f  ca50 %.1f  b1090 %.1f  (cycles %d, peak p at phi %.0f)" % [target, ve_s / n, imep / 1000.0, gross / n / 1000.0, pump / n / 1000.0, (imep - bmep) / 1000.0, bmep / 1000.0, bhp, sp, ap / ai_curtain * sp / (spec.valve_cd * a_s), ap / ai_full * sp / (spec.valve_cd * a_s), lam_s / n, ip_s / n / 1000.0, ca50_s / n, b_s / n, cycles_done, pk_phi])
