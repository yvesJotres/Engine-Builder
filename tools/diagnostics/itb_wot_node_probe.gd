extends SceneTree
# WOT high-rpm node diagnostic: is the coupled ITB node restricting flow at wide-open throttle?
const DT := 1.0 / 2400.0
func _init() -> void:
	await process_frame
	var spec: EngineSpec = DynoRunner.spec_for("honda_cbr1000rrr_sp")
	print("intake_area_scale=%.3f throttle_bore_mm=%.1f throttle_count=%d throttle_body_length_mm=%.1f" % [
		spec.intake_area_scale, spec.throttle_bore_mm, spec.throttle_count, spec.throttle_body_length_mm])
	var sim := EngineSim.new()
	sim.audio_enabled = false
	sim.physics_dt = DT
	sim.fuel.set_kind(spec.fuel)
	# warm up running
	for i in int(1.0 / DT):
		sim.step(DT, spec, 1.0, true, false, false, false, 1.0)
	for rpm in [4000.0, 8000.0, 11000.0, 13000.0, 13900.0]:
		sim.omega = rpm * TAU / 60.0
		sim.running = true
		var revs := 0.0
		var tq: float = 0.0; var ns := 0
		var node_sum: float = 0.0; var sup := 0.0; var drawn := 0.0
		var plate_a := 0.0
		while revs < 12.0:
			sim.omega = rpm * TAU / 60.0
			sim.step(DT, spec, 1.0, true, false, false, false, 1.0)
			revs += rpm / 60.0 * DT
			if revs > 8.0:
				tq += float(sim.cycle_brake_torque); ns += 1
				for c in sim.cylinders: node_sum += float(c.node_p)
				sup = sim.intake.supply_pa
				var dr: float = 0.0
				for ci in sim.cylinders.size(): dr += float(sim.intake.node_drawn(ci))
				drawn = dr
				plate_a = sim.intake.node_plate_area
		var node_mean: float = node_sum / float(maxi(ns,1)) / float(sim.cylinders.size())
		var hp: float = tq * (rpm * TAU / 60.0) / 745.7
		print("rpm %5.0f  node %7.0f Pa  supply %7.0f  node/supply %.3f  drawn %6.2f g/s  plate_a %.5f m2  tq %6.1f Nm  hp %6.1f" % [
			rpm, node_mean, sup, node_mean / sup, drawn * 1000.0, plate_a, tq, hp])
	quit(0)
