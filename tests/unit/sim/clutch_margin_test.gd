extends SceneTree

# The clutch must hold more torque than the engine makes, or it cannot pull the engine down to the new gear's speed after an upshift and the rpm
# slides back instead of snapping. With the default capacity equal to the engine's peak torque (about 0.1 N.m per cc, 25 N.m for a 250) the CBR250RR
# SP QS took 0.22 s to settle after a quick upshift; with 1.5 times that it takes about 0.06 s (diagnostic sweep in tools/diagnostics/shift_probe.gd).
#  1. Unit: the default capacity is CLUTCH_SAFETY_FACTOR x 0.1 N.m/cc x displacement for an engine large enough to exceed the 25.2 N.m floor, and a preset's own
#     clutch_capacity_nm still wins.
#  2. End to end: a quick upshift at wide open throttle brings the engine to within 4 percent of the new gear's rpm in 0.12 s or less. The rpm is
#     taken at the rear wheel, not the road: the tyre slips a few percent on the shift, which says nothing about the clutch.
# Run: godot --headless --path . -s res://tests/unit/sim/clutch_margin_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _spec(id: String) -> EngineSpec:
	var s := EngineSpec.new()
	for k in Presets.PRESETS[id]:
		s.set(k, Presets.PRESETS[id][k])
	return s


func _init() -> void:
	await process_frame
	var sim := EngineSim.new()
	var s := _spec("honda_cbr250rr_sp_qs")
	s.clutch_capacity_nm = 0.0
	var want := s.displacement_cc * EngineSim.CLUTCH_NM_PER_CC * EngineSim.CLUTCH_SAFETY_FACTOR
	check(absf(sim.clutch_capacity(s) - want) < 1e-9, "default capacity %.2f N.m, expected %.2f (0.1 N.m/cc x %.1f x %.1f cc)" % [sim.clutch_capacity(s), want, EngineSim.CLUTCH_SAFETY_FACTOR, s.displacement_cc])
	check(sim.clutch_capacity(s) > 1.4 * s.displacement_cc * EngineSim.CLUTCH_NM_PER_CC, "the clutch holds well over the engine's peak torque class")
	s.clutch_capacity_nm = 80.0
	check(sim.clutch_capacity(s) == 80.0, "a preset's own capacity wins")
	s.slipper_clutch = true
	check(absf(sim.clutch_capacity(s, -1.0) - 40.0) < 1e-9, "the slipper still cuts the capacity on the overrun")

	var aprilia := _spec("aprilia_rsv4_1100_factory")
	check(is_equal_approx(sim.clutch_capacity(aprilia, -1.0), 94.5), "the RSV4 uses its 35% preset ramp")
	check(is_equal_approx(sim.clutch_capacity(aprilia, 1.0), 270.0), "the ramp does not reduce drive capacity")

	# end to end: a quick upshift, 3 -> 4 at wide open throttle
	var spec := _spec("honda_cbr250rr_sp_qs")
	var e := EngineSim.new()
	e.physics_dt = 1.0 / 2400.0
	e.fuel.set_kind(spec.fuel)
	var g := 0
	while (not e.running or e.rpm < spec.idle_target_rpm * 1.5) and g < 40 * 2400:
		e.step(e.physics_dt, spec, 0.0, true, true, false, false, 1.0)
		g += 1
	var ratio: float = spec.primary_ratio * float(spec.gear_ratios[2]) * spec.final_drive
	e.speed = 7000.0 * TAU / 60.0 / ratio * EngineSim.tire_radius_m(spec)
	e.gear.gear = 3
	e.clutch_engage = 1.0
	var t := 0.0
	var shifted_at := 1.5
	var settled := -1.0
	var shifted := false
	while t < 3.0:
		if t >= shifted_at and not shifted:
			shifted = true
			e.gear.gear = 4
			e.ecu.trigger_quickshifter(spec)
		e.step(e.physics_dt, spec, 1.0, true, false, false, false, 1.0)
		t += e.physics_dt
		if shifted and settled < 0.0:
			var new_ratio: float = spec.primary_ratio * float(spec.gear_ratios[3]) * spec.final_drive
			var target := e.axle.carrier_omega() * new_ratio * 60.0 / TAU
			if absf(e.rpm - target) <= 0.04 * target:
				settled = t - shifted_at
	check(settled > 0.0 and settled <= 0.12, "the engine settles to the new gear's rpm %.3f s after a quick upshift (limit 0.12 s)" % settled)
	print("clutch_margin_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(1 if _fails > 0 else 0)
