extends SceneTree

# t_a23d6af3 regression — the coupled ITB node must be TRANSPARENT at wide-open throttle.
# The t_ca171b48 implicit node solve dropped the inflow linearization offset: the numerator
# needs (pn + Cn*(fp0 + fb0 - S_in*pn - Q0)) because f(pn_new) = fp0 + S_in*(pn_new - pn).
# Without -S_in*pn the discrete fixed point demands fp = Q + |S_in|*pn — a spurious mass
# source that pinned the node at ~0.75 supply and choked WOT flow 25-57% on the ITB bikes
# (R1M 74.1 hp vs 110.4 shared @13000). This test pins: node/supply >= 0.98 at WOT, node
# bounded by supply, plate+bypass mass == runner draw over a full 720 deg cycle, and
# GD/native parity of the coupled solve. Closed-throttle conservation lives in
# itb_node_conservation_test.gd — one solver, both gates.
# Run: godot --headless --path . -s res://tests/unit/engine/itb_wot_transparency_test.gd
const DT := 1.0 / 2400.0 # dyno _hold protocol step

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if ok:
		print("ok " + msg)
	else:
		_fails += 1
		print("FAIL " + msg)


func _hold(sim: EngineSim, spec: EngineSpec, rpm: float, revs: float) -> void:
	sim.running = true
	var r := 0.0
	while r < revs:
		sim.omega = rpm * TAU / 60.0
		sim.rpm = rpm
		sim.step(DT, spec, 1.0, true, false, true, false, 1.0)
		r += rpm * DT / 60.0


# WOT hold on the dyno protocol, then one exact 720 deg cycle at a finer outer step so the
# lead takes ONE flow substep per advance (DT2 < MAX_FLOW_DT) and the per-advance mass
# accumulators (node_plate_mass / node_bypass_mass) are complete for an outside reader.
# 54 steps of 13.333 deg = exactly 720 deg: node storage returns to its start phase.
func _wot_case(preset: String, rpm: float) -> Dictionary:
	var spec: EngineSpec = DynoRunner.spec_for(preset)
	var sim := EngineSim.new()
	sim.audio_enabled = false
	sim.physics_dt = DT
	sim.set_audio_layout(ExhaustLayout.build(spec, [], Vector3(0.0, 2.0, 0.0), Ground.Y, Vector3(0.0, 3.0, -5.95)), spec.cylinders)
	_hold(sim, spec, rpm, 16.0)
	var n := spec.cylinders
	var steps2 := 54
	var DT2 := (720.0 / steps2) / 360.0 / (rpm / 60.0)
	sim.physics_dt = DT2
	var ratio_sum := 0.0
	var node_hi := 0.0
	var plate_m := PackedFloat64Array()
	var bypass_m := PackedFloat64Array()
	var drawn_kg := PackedFloat64Array()
	plate_m.resize(n); bypass_m.resize(n); drawn_kg.resize(n)
	for k in steps2:
		sim.omega = rpm * TAU / 60.0
		sim.rpm = rpm
		sim.step(DT2, spec, 1.0, true, false, true, false, 1.0)
		var sup: float = sim.intake.supply_pa
		for ci in n:
			var c: Cylinder = sim.cylinders[ci]
			ratio_sum += c.node_p / sup
			if c.runner_q >= 0.0: # a runner pushing air back out lifts the body above supply by the plate's own pressure drop
				node_hi = maxf(node_hi, c.node_p)
			plate_m[ci] += c.node_plate_mass
			bypass_m[ci] += c.node_bypass_mass
			drawn_kg[ci] += float(sim.intake.node_drawn(ci)) * DT2
	var hp := Units.power_kw(sim.cycle_brake_torque, rpm) / 0.7457 * EngineSim.DRIVE_EFFICIENCY
	var worst_res := 0.0
	for ci in n:
		var res := absf(plate_m[ci] + bypass_m[ci] - drawn_kg[ci])
		worst_res = maxf(worst_res, res / maxf(drawn_kg[ci], 1e-9))
	return {"ratio": ratio_sum / float(n * steps2), "node_hi": node_hi,
		"supply": sim.intake.supply_pa, "hp": hp, "mass_res": worst_res,
		"node_mean": ratio_sum / float(n * steps2) * sim.intake.supply_pa}


func _init() -> void:
	await process_frame
	check(Cylinder._native_state_size >= 150,
		"coupled node path active in rebuilt kernel (_native_state_size=%d)" % Cylinder._native_state_size)

	# 1. WOT transparency on both ITB bikes at their gate rpm points.
	var r1m := _wot_case("yamaha_yzf_r1m", 13000.0)
	check(r1m.ratio >= 0.98, "R1M @13000 WOT node/supply >= 0.98 (mean %.4f, was 0.751)" % r1m.ratio)
	check(r1m.node_hi <= r1m.supply * 1.02, "R1M node bounded by supply (hi %.0f Pa)" % r1m.node_hi)
	var fb := _wot_case("honda_cbr1000rrr_sp", 9000.0)
	check(fb.ratio >= 0.98, "Fireblade @9000 WOT node/supply >= 0.98 (mean %.4f, was 0.756)" % fb.ratio)
	check(fb.node_hi <= fb.supply * 1.02, "Fireblade node bounded by supply (hi %.0f Pa)" % fb.node_hi)

	# 2. WOT mass balance: plate+bypass over the cycle == runner draw (node storage net zero).
	check(fb.mass_res < 0.02, "Fireblade WOT 720deg mass balance (worst cyl residual %.3f%%)" % (fb.mass_res * 100.0))
	check(r1m.mass_res < 0.02, "R1M WOT 720deg mass balance (worst cyl residual %.3f%%)" % (r1m.mass_res * 100.0))

	# 3. GD/native parity of the coupled solve (the GD twin carries the identical numerator).
	Cylinder.use_native = false
	var fb_gd := _wot_case("honda_cbr1000rrr_sp", 9000.0)
	Cylinder.use_native = true
	check(absf(fb_gd.hp - fb.hp) < 0.002 * fb.hp,
		"GD/native WOT hp parity (native %.2f, gd %.2f)" % [fb.hp, fb_gd.hp])
	check(absf(fb_gd.node_mean - fb.node_mean) < 1e-4 * fb.supply,
		"GD/native WOT node pressure parity (native %.1f Pa, gd %.1f Pa)" % [fb.node_mean, fb_gd.node_mean])

	print("itb_wot_transparency_test: %s" % ("PASSED" if _fails == 0 else "FAILED (%d problems)" % _fails))
	quit(0 if _fails == 0 else 1)
