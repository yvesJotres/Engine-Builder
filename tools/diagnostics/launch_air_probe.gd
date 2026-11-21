extends SceneTree
const DT := 1.0 / 60.0
func _init() -> void:
	await process_frame
	var h2: EngineSpec = DynoRunner.spec_for("kawasaki_h2r")
	print("itb=%s bore=%.1f count=%d idle_air_scale=%.2f manifold_vol_scale=%.2f" % [
		h2.individual_throttles, h2.throttle_bore_mm, h2.throttle_count, h2.idle_air_scale, h2.manifold_volume_scale])
	var s := EngineSim.new()
	s.audio_enabled = false
	s.fuel.set_kind(h2.fuel)
	for i in 210:
		s.step(DT, h2, 0.0, true, i < 60, false, false, 1.0)
	s.gear.gear = 1
	s.clutch_pull = 1.0
	var t := 0.0
	for i in 180:
		s.step(DT, h2, 1.0, true, false, true, false, 1.0)
		t += DT
		if i % 15 == 0:
			print("t " + str(snappedf(t, 0.01)) + " rpm " + str(int(s.rpm)) + " lthr " + str(snappedf(s.ecu._launch_throttle, 0.001)) + " MAP_Pa " + str(int(s.intake.pressure)) + " fresh_mg " + str(snappedf(s.cylinders[0].last_fresh_kg * 1e6, 0.01)) + " fuel_gs " + str(snappedf(s.fuel_flow * 1000.0, 0.1)) + " node0_Pa " + str(int(s.intake.node_pressure(0))))
	quit(0)
