extends SceneTree

# At idle the vacuum pulls exhaust back in past the exhaust valve. It must come back as hot gas, not as 300 K air: cold gas
# is dense, and it used to leave the ZX-25R's cylinder at 250 K when the valve closed. Both solver paths.
# Run: godot --headless --path . -s res://tests/unit/engine/exhaust_return_heat_test.gd
const DT := 1.0 / 7200.0


func _init() -> void:
	await process_frame
	var fails := 0
	for native in ([false, true] if Cylinder.native_available else [false]):
		Cylinder.use_native = native
		var spec := EngineSpec.new()
		var preset: Dictionary = Presets.PRESETS["kawasaki_zx25r"]
		for key in preset.keys():
			spec.set(key, preset[key])
		var sim := EngineSim.new()
		sim.audio_enabled = false
		sim.physics_dt = DT
		var back_kg := 0.0
		var back_j := 0.0
		var closed := 0
		var closed_temp := 0.0
		for i in int(2.5 / DT):
			var before: float = fposmod(sim.cylinders[0].phi, 720.0) if not sim.cylinders.is_empty() else 0.0
			sim.step(DT, spec, 0.0, true, not sim.running, false, false, 1.0)
			if i < int(2.0 / DT):
				continue
			var c: Cylinder = sim.cylinders[0]
			if c.exhaust_mdot < 0.0:
				back_kg -= c.exhaust_mdot * DT
				back_j -= c.exhaust_power * DT
			if before < c.exhaust_close and fposmod(c.phi, 720.0) >= c.exhaust_close:
				closed += 1
				closed_temp += c._residual_temp
		var ok := sim.running and closed > 0 and back_kg > 0.0
		if ok:
			ok = back_j / back_kg > GasProperties.h(1.0, 400.0) and closed_temp / closed > 400.0
		if not ok:
			fails += 1
		print("%s native %s: %.0f kJ/kg returning, %.0f K at exhaust closing" % ["ok  " if ok else "FAIL", native, back_j / maxf(back_kg, 1.0e-12) / 1000.0, closed_temp / maxi(closed, 1)])
	print("exhaust_return_heat_test: ", "PASS" if fails == 0 else "FAIL")
	quit(0 if fails == 0 else 1)
