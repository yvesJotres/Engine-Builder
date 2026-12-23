extends SceneTree
# temporary: valve shut, air fed past the throttle: does the pressure rise by the mass that went in?
func _init() -> void:
	await process_frame
	var spec := EngineSpec.new()
	for k in Presets.PRESETS["honda_cbr1000rrr_sp"]:
		spec.set(k, Presets.PRESETS["honda_cbr1000rrr_sp"][k])
	for native in [true, false]:
		for one_d in [true, false]:
			for steps in [300, 3000]:
				Cylinder.use_native = native
				Cylinder.use_runner_1d = one_d
				var c := Cylinder.new()
				c.setup(spec.bore_mm, spec.stroke_mm, spec.compression_ratio)
				c.set_cams(spec)
				c.phi = 600.0
				c.node_p = 50000.0
				c.node_supply = Cylinder.P0
				c.node_plate_area = 0.0
				c.node_bypass_area = 3.8e-6
				var tank := FuelTank.new()
				var h: float = 0.06 / steps
				var got := 0.0
				var p0 := 0.0
				var t := 0.0
				var g0 := 0.0
				for i in steps:
					# turn very slowly: 600 to 640 deg, intake shut (closes 598), exhaust shut
					c.advance(40.0 / steps, h, c.node_p, 300.0, 700.0, false, tank, 1.0, false, false)
					got += (c.node_plate_mass + c.node_bypass_mass) * 1e6
					t += h
					if p0 == 0.0 and t > 0.02:
						p0 = c.node_p
						g0 = got
				var v: float = c.node_volume + c.runner_area * c.runner_length
				var want: float = (got - g0) * 1e-6 * Cylinder.R * 300.0 / v
				print("native %s 1D %s steps %d: %.1f mg in, pressure rose %.2f kPa (port %.2f), isothermal %.2f, adiabatic %.2f" % [native and Cylinder.native_available, one_d, steps, got - g0, (c.node_p - p0) / 1000.0, c.port_p / 1000.0, want / 1000.0, want * 1.4 / 1000.0])
	quit()
