extends SceneTree

# t_4054abd5 run83: attribute the red launch_control_test H2R hold (rpm 2990 vs target 9000).
# Full crank+idle trace, then the launch hold with fuel/burn observables.
const DT := 1.0 / 60.0

func _init() -> void:
	await process_frame
	var h2: EngineSpec = DynoRunner.spec_for("kawasaki_h2r")
	print("spec: decel_cut %s overrun_pop %s idle %.0f idle_air_ki %.2f idle_air_scale %.2f launch_rpm %.0f" % [
		h2.decel_cut, h2.overrun_pop, h2.idle_target_rpm, h2.idle_air_ki, h2.idle_air_scale, h2.launch_rpm])
	var hsim := EngineSim.new()
	hsim.audio_enabled = false
	hsim.fuel.set_kind(h2.fuel)
	var t := 0.0
	for i in 210:
		hsim.step(DT, h2, 0.0, true, i < 60, false, false, 1.0)
		t += DT
		if i % 15 == 0:
			print("idle t %.2f rpm %7.0f run %s overrun %s air %.3f trim %6.2f fuel_flow %6.2f g/s" % [
				t, hsim.rpm, hsim.running, hsim.ecu.overrun(), hsim.ecu.air_factor(), hsim.ecu.trim, hsim.fuel_flow * 1000.0])
	print("after idle: rpm %.0f running %s launch %s" % [hsim.rpm, hsim.running, hsim.ecu.is_launch_active()])
	hsim.gear.gear = 1
	hsim.clutch_pull = 1.0
	t = 0.0
	for i in 180:
		hsim.step(DT, h2, 1.0, true, false, true, false, 1.0)
		t += DT
		if i % 15 == 0:
			var burns := []
			for c in hsim.cylinders:
				burns.append("%.0f" % c.burn_energy)
			print("launch t %.2f rpm %7.0f overrun %s lthr %.3f trim %6.2f fuel %6.2f g/s tq %7.1f burn_J [%s]" % [
				t, hsim.rpm, hsim.ecu.overrun(), hsim.ecu._launch_throttle, hsim.ecu.trim,
				hsim.fuel_flow * 1000.0, hsim.torque, ",".join(burns)])
	print("final: rpm %.0f target %.0f" % [hsim.rpm, h2.launch_rpm])
	quit(0)
