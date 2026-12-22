extends SceneTree

# t_4054abd5 run83: attribute the red launch_control_test H2R hold (rpm 2990 vs target 9000).
# Replays the exact test sequence and prints the control state every 0.25 s.
const DT := 1.0 / 60.0

func _init() -> void:
	await process_frame
	var h2: EngineSpec = DynoRunner.spec_for("kawasaki_h2r")
	var hsim := EngineSim.new()
	hsim.audio_enabled = false
	hsim.fuel.set_kind(h2.fuel)
	for i in 90:
		hsim.step(DT, h2, 0.0, true, i < 60, false, false, 1.0)
	for i in 120:
		hsim.step(DT, h2, 0.0, true, false, false, false, 1.0)
	print("after idle: rpm %.0f running %s launch %s" % [hsim.rpm, hsim.running, hsim.ecu.is_launch_active()])
	hsim.gear.gear = 1
	hsim.clutch_pull = 1.0
	var t := 0.0
	for i in 180:
		hsim.step(DT, h2, 1.0, true, false, true, false, 1.0)
		t += DT
		if i % 15 == 0:
			print("t %.2f rpm %7.0f run %s launch %s lthr %.3f bias %.3f trim %6.2f clutch %.3f spd %5.1f kmh lim %s tq %7.1f boost %.2f air %.3f overrun %s" % [
				t, hsim.rpm, hsim.running, hsim.ecu.is_launch_active(),
				hsim.ecu._launch_throttle, hsim.ecu._launch_bias, hsim.ecu.trim,
				hsim.clutch_engage, hsim.speed * 3.6, hsim.limiter_active,
				hsim.torque, hsim.intake.boost_ratio if hsim.intake != null else -1.0,
				hsim.ecu.air_factor(), hsim.ecu.overrun()])
	print("final: rpm %.0f target %.0f" % [hsim.rpm, h2.launch_rpm])
	quit(0)
