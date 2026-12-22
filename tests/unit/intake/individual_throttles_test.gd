extends SceneTree

# Individual throttle bodies (EngineSpec.individual_throttles): one small volume per cylinder behind its own butterfly.
#  1. The GDScript EngineAir and the native IntakeNative agree, step for step, on every body's pressure and the inflow, under a pulsing draw.
#  2. Air is conserved: what the bodies gain equals inflow minus what the cylinders drew, with no pressure clamp firing.
#  3. A pulse that pushes back out of the runner raises the body above the supply and flows out through the butterfly (reversion).
#  4. One body whose volume is the plenum's reaches the same steady pressure as the shared manifold with the same draw (a plenum is the limit).
#  5. Through EngineSim: a four-cylinder engine on bodies runs, its bodies differ from one another (each sees its own pulse), and the mean is what
#     `intake.pressure` reports. Without the switch the simulator is the one it was (tools/diagnostics/intake_baseline.gd prints identical figures).
# Run: godot --headless --path . -s res://tests/unit/intake/individual_throttles_test.gd

const DT := 1.0 / 2400.0
const SPEC_KEYS := ["electric_compressor", "mechanical_blower", "compressor_map_id", "max_boost_ratio", "compressor_battery_wh", "compressor_power_w",
	"compressor_charge_w", "boost_spool_time", "compressor_inertia_kgm2", "wastegate_type", "wastegate_pressure_ratio",
	"turbine_efficiency", "intake_area_scale", "throttle_bore_mm", "throttle_count", "manifold_volume_scale",
	"compressor_exducer_mm", "compressor_exit_blade_height_mm", "compressor_backsweep_deg", "compressor_slip_factor",
	"compressor_efficiency", "compressor_inducer_area_mm2", "compressor_count", "intercooler_effectiveness", "intercooler_pressure_drop",
	"individual_throttles", "throttle_body_length_mm", "cylinders"]
var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _spec(id: String) -> EngineSpec:
	var spec := EngineSpec.new()
	var p: Dictionary = Presets.PRESETS[id]
	for key in p.keys():
		spec.set(key, p[key])
	spec.individual_throttles = true
	return spec


func _dict(spec: EngineSpec) -> Dictionary:
	var d := {}
	for k in SPEC_KEYS:
		d[k] = spec.get(k)
	return d


# A firing-order-like draw: cylinder i breathes a half-sine pulse once per cycle, offset from its neighbours; kg/s
func _draw(spec: EngineSpec, i: int, t: float, rpm: float, scale: float) -> float:
	var cycle := 120.0 / rpm
	var phase := fposmod(t / cycle - float(i) / spec.cylinders, 1.0)
	return scale * maxf(sin(phase * TAU * 0.5 * 2.0), 0.0) if phase < 0.5 else 0.0


func _init() -> void:
	await process_frame
	if not ClassDB.class_exists("IntakeNative") or not ClassDB.class_exists("IntakeNative") or not IntakeNative.new().has_method("individual_update"):
		print("SKIP: the native library has no individual_update")
		quit(2)
		return
	_parity_and_conservation()
	_reversion()
	_plenum_limit()
	await _through_the_sim()
	print("PASS individual_throttles_test" if _fails == 0 else "FAIL individual_throttles_test %d" % _fails)
	quit(1 if _fails > 0 else 0)


func _parity_and_conservation() -> void:
	for id in ["honda_cbr1000rrr_sp", "kawasaki_zx25r"]:
		for throttle in [0.0, 0.3, 1.0]:
			var spec := _spec(id)
			var air := EngineAir.new()
			air.setup(spec)
			var nat := IntakeNative.new()
			nat.setup(_dict(spec), {})
			var rpm := 6000.0
			var n := spec.cylinders
			var body_volume := PI * pow(maxf(spec.throttle_bore_mm, 1.0) * 0.0005, 2.0) * spec.throttle_body_length_mm * 0.001
			var worst := 0.0
			var worst_mass := 0.0
			for step in 3600:
				var each := PackedFloat64Array()
				var total := 0.0
				for i in n:
					var q := _draw(spec, i, step * DT, rpm, 0.05)
					each.append(q)
					total += q
				var before := 0.0
				for p in air.node_pressure:
					before += p
				air.individual_update(DT, throttle, each, spec, rpm, true, 0.0)
				nat.individual_update(DT, throttle, each, rpm, true, 0.0)
				var after := 0.0
				for p in air.node_pressure:
					after += p
				for i in n:
					worst = maxf(worst, absf(air.node_pressure[i] - nat.node_pressure(i)) / EngineAir.P0)
				worst = maxf(worst, absf(air.pressure - nat.get_pressure()) / EngineAir.P0)
				var floored := false # the floor (5 kPa) is the one place the model adds air; a draw that ignores the vacuum it makes can reach it, so those steps are left out
				for p in air.node_pressure:
					floored = floored or p <= EngineAir.MIN_PRESSURE * 1.0001
				if step > 0 and not floored and absf(after - before) > 0.0:
					# the mass the bodies gained, against what flowed in minus what was drawn
					var gained := (after - before) * body_volume / (EngineAir.R_AIR * air.charge_temp_k)
					var booked := (air.plate_inflow + air.bypass_inflow - total) * DT
					worst_mass = maxf(worst_mass, absf(gained - booked) / maxf(absf(booked), 1e-9))
			check(worst < 1.0e-6, "%s throttle %.1f: native and GDScript bodies agree (worst %s of an atmosphere)" % [id, throttle, String.num_scientific(worst)])
			check(worst_mass < 1.0e-6, "%s throttle %.1f: air is conserved (worst relative error %s)" % [id, throttle, String.num_scientific(worst_mass)])


func _reversion() -> void:
	var spec := _spec("kawasaki_zx25r")
	var air := EngineAir.new()
	air.setup(spec)
	var each := PackedFloat64Array([-0.02, 0.0, 0.0, 0.0])
	var peak := 0.0
	var flowed_out := false
	for step in 300:
		air.individual_update(DT, 0.6, each, spec, 4000.0, true, 0.0)
		peak = maxf(peak, air.node_pressure[0])
		if air.plate_inflow < 0.0:
			flowed_out = true
	check(peak > air.supply_pa, "a pulse pushed back out of the runner lifts its body above the supply (%.0f vs %.0f Pa)" % [peak, air.supply_pa])
	check(flowed_out, "and the air leaves through the butterfly to the airbox")
	check(air.node_pressure[1] < peak, "the other bodies do not feel it")


func _plenum_limit() -> void:
	# One cylinder, a body as large as the plenum (0.5 L), the same total area and the same idle air: a steady draw settles at the same pressure.
	var spec := _spec("honda_cbr150r")
	spec.cylinders = 1
	spec.throttle_count = 1
	var plenum_volume := 5.0e-4
	var area := PI * pow(spec.throttle_bore_mm * 0.0005, 2.0)
	spec.throttle_body_length_mm = plenum_volume / area * 1000.0
	var a := EngineAir.new()
	a.setup(spec)
	var b := EngineAir.new()
	b.setup(spec)
	var each := PackedFloat64Array([0.004])
	for step in 48000:
		a.individual_update(DT, 0.3, each, spec, 3000.0, true, 0.0)
		b.manifold_update(DT, 0.3, 0.004, spec, 3000.0, true, 0.0)
	check(absf(a.pressure - b.pressure) / b.pressure < 0.002, "one big body equals the plenum: %.1f vs %.1f Pa" % [a.pressure, b.pressure])


func _through_the_sim() -> void:
	var spec := _spec("kawasaki_zx25r")
	spec.throttle_count = spec.cylinders
	var sim := EngineSim.new()
	sim._sync_wheels(spec)
	var differ := 0.0
	for i in 240:
		sim.step(1.0 / 60.0, spec, 0.25 if i > 90 else 0.0, true, i < 50, false, false, 1.0)
		if i > 150:
			var lo := 1.0e9
			var hi := 0.0
			for c in spec.cylinders:
				var p: float = sim.intake.node_pressure(c)
				lo = minf(lo, p)
				hi = maxf(hi, p)
			differ = maxf(differ, hi - lo)
	check(sim.rpm > 300.0, "the engine on throttle bodies runs: %.0f rpm" % sim.rpm)
	if sim.intake.has_method("supply_update") and Cylinder._native_state_size >= 150:
		var plate := PI * pow(spec.throttle_bore_mm * 0.0005, 2) * spec.intake_area_scale * (1.0 - cos(0.25 * PI / 2.0))
		for c in sim.cylinders:
			check(absf(c.node_plate_area - plate) < 1.0e-10, "one butterfly per coupled intake node")
	check(differ > 50.0, "each body sees its own pulse (spread %.0f Pa)" % differ)
	var mean := 0.0
	for c in spec.cylinders:
		mean += sim.intake.node_pressure(c)
	check(absf(mean / spec.cylinders - sim.intake.pressure) < 1.0e-6, "intake.pressure is the mean of the bodies")
