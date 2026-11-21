extends SceneTree

# Manifold pressure, rpm and the idle air valve factor every 0.1 s through a start (starter held 1 s, ignition on). Read-only.
# Run: godot --headless --path . -s tools/diagnostics/start_map.gd -- honda_cbr150r_k45r [dry=1]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var spec := DynoRunner.spec_for(args[0])
	var dry := args.has("dry=1")
	var sim := EngineSim.new()
	sim.fuel.set_kind(spec.fuel)
	sim.physics_dt = 1.0 / 2400.0
	var t := 0.0
	var next := 0.0
	print("t   rpm   MAP_kPa  air_x  trim_deg  torque_Nm running")
	while t < 3.0:
		sim.step(sim.physics_dt, spec, 0.0, not dry, t < 1.0, false, false, 1.0)
		if t >= next:
			print("%.1f %5.0f %6.1f %6.2f %6.1f %6.2f %s" % [t, sim.rpm, sim.intake.pressure / 1000.0, sim.ecu.air_factor(), sim.ecu.trim, sim.torque, sim.running])
			next += 0.1
		t += sim.physics_dt
	quit(0)
