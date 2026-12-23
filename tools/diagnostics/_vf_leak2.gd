extends SceneTree
# temporary: running engine, script path: mass and heat in one intake tract through a cycle
func _init() -> void:
	await process_frame
	var spec := EngineSpec.new()
	for k in Presets.PRESETS["honda_cbr1000rrr_sp"]:
		spec.set(k, Presets.PRESETS["honda_cbr1000rrr_sp"][k])
	Cylinder.use_native = false
	var sim := EngineSim.new()
	sim.audio_enabled = false
	sim.exhaust_solver = true
	sim.set_audio_layout(ExhaustLayout.build(spec), spec.cylinders)
	for i in 420:
		sim.step(1.0 / 60.0, spec, 0.0, true, i < 180, false, false, 1.0)
	var c: Cylinder = sim.cylinders[0]
	var into := 0.0
	var last := 999.0
	var sub: float = EngineSim.SUBSTEPS
	print("rpm %.0f native %s runner %s cells %d intake closes %.0f opens %.0f, step %.6f" % [sim.rpm, Cylinder.use_native, c._runner != null, c.runner_cells, c.intake_close, c.intake_open, 1.0 / 7200.0 / sub])
	var deg := 0.0
	var next := -1.0
	while deg < 1500.0:
		var a := c.phi
		sim.step(1.0 / 7200.0, spec, 0.0, true, false, false, false, 1.0)
		if c.phi != a:
			into += (c.node_plate_mass + c.node_bypass_mass) * sub * 1e6
		deg += c.phi - a
		var p := fposmod(c.phi, 720.0)
		if deg >= next:
			next = deg + 30.0
			var rm := c._runner.air_mass() * 1e6
			var tm := c._runner.air_mass()
			var hot := ""
			for i in c._runner.cell_count():
				hot += " %.0f" % (c._runner._pressure(i) / (c._runner._rho[i] * 287.0))
			print("%4.0f deg node %.1f kPa valve %.1f runner %.0f mg node %.0f mg in so far %.1f T%s bellmouth %.1f mg" % [p, c.node_p / 1000.0, c._runner.valve_pressure() / 1000.0, rm, c.node_p * c.node_volume / (287.0 * 300.0) * 1e6, into, hot, c._runner.bellmouth_kg * 1e6])
	quit()
