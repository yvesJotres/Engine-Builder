extends SceneTree

# t_ca171b48 regression — the coupled ITB throttle-body node must conserve mass at shut throttle,
# motor (negative torque) above idle on a closed throttle, and cold-crank/first-fire must work.
# Before the fix the node pressure floor rectified the staggered node<->runner ring into ~40 g/s of
# CREATED air, giving positive torque at shut throttle and a rough idle. The node now lives in the
# cylinder kernel and is solved implicitly with the runner/port (denominator > 1, no floor).
# Covers acceptance gates 1 + 2 and the leader starter-hold acceptance, permanently.
# Run: godot --headless --path . -s res://tests/unit/engine/itb_node_conservation_test.gd
const DT := 0.999 * Cylinder.MAX_FLOW_DT # one flow substep per step: the sim reports only the last substep's draw
const PRESET := "honda_cbr1000rrr_sp"

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if ok:
		print("ok " + msg)
	else:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	var spec: EngineSpec = DynoRunner.spec_for(PRESET)
	var sim := EngineSim.new()
	sim.audio_enabled = false
	sim.physics_dt = DT
	sim.fuel.set_kind(spec.fuel)
	# spec.cylinders, NOT sim.cylinders.size(): the cylinder array is built lazily on the first step
	# (_build_cylinders), so at construction it is empty and n would be 0 -> the drawn/storage sums
	# below would silently skip every cylinder and read 0 (t_ca171b48 run93 instrument fix).
	var n := spec.cylinders
	var vol := PI * pow(maxf(spec.throttle_bore_mm, 1.0) * 0.0005, 2.0) * maxf(spec.throttle_body_length_mm, 1.0) * 0.001

	# 1. STARTER-HOLD first-fire (leader acceptance): from rest, hold the starter, the engine must catch.
	var guard := 0
	while (not sim.running or sim.rpm < spec.idle_target_rpm * 0.6) and guard < int(4.0 / DT):
		sim.step(DT, spec, 0.0, true, true, false, false, 1.0)
		guard += 1
	check(sim.running and sim.rpm > spec.idle_target_rpm * 0.5,
		"starter-hold first-fire (rpm %.0f after %.2f s)" % [sim.rpm, guard * DT])

	# 2. Rev above idle wide open, then shut the throttle: the engine must MOTOR (negative mean torque).
	while sim.rpm < 3000.0 and guard < int(20.0 / DT):
		sim.step(DT, spec, 1.0, true, false, false, false, 1.0)
		guard += 1
	var p_start := PackedFloat64Array()
	for c in sim.cylinders:
		p_start.append(c.node_p)
	var tq_sum := 0.0
	var samples := 0
	var node_sum := 0.0
	var drawn_kg := 0.0
	var inflow_kg := 0.0
	for i in int(1.0 / DT):
		sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
		tq_sum += sim.torque
		samples += 1
		var dr: float = 0.0
		for ci in n: dr += float(sim.intake.node_drawn(ci))
		drawn_kg += dr * DT
		inflow_kg += (sim.intake.plate_inflow + sim.intake.bypass_inflow) * DT
		for c in sim.cylinders:
			node_sum += c.node_p
	var mean_tq := tq_sum / float(maxi(samples, 1))
	check(mean_tq < 0.0, "closed-throttle above-idle motoring torque (mean %.2f N*m)" % mean_tq)

	# 3. GATE 1: at shut throttle the body cannot be pumped above the supply (no clamp-created head). The time mean: an instant
	# can pass it, gas pushed back by the valve raises the small body's pressure for a moment.
	var node_mean := node_sum / float(maxi(samples, 1) * n)
	check(node_mean < sim.intake.supply_pa,
		"mean node pressure below supply (mean %.0f Pa, supply %.0f Pa)" % [node_mean, sim.intake.supply_pa])

	# 4. GATE 1: mass conserved across the intake — cylinder draw == plate+bypass inflow + node storage depletion.
	var tk: float = sim.intake.charge_temp_k if sim.intake.charge_temp_k > 0.0 else EngineAir.T0
	var storage_kg := 0.0
	for ci in n:
		storage_kg += (p_start[ci] - sim.cylinders[ci].node_p) * vol / (Cylinder.R * tk)
	var residual := drawn_kg - inflow_kg - storage_kg
	check(absf(residual) < 0.02 * maxf(drawn_kg, 1e-6) + 1e-5,
		"intake mass balance (drawn %.3f g, inflow %.3f g, storage %.3f g, residual %.4f g)" % [
			drawn_kg * 1000.0, inflow_kg * 1000.0, storage_kg * 1000.0, residual * 1000.0])

	print("itb_node_conservation_test: %s" % ("PASSED" if _fails == 0 else "FAILED (%d problems)" % _fails))
	quit(0 if _fails == 0 else 1)
