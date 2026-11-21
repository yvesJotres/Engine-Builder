extends SceneTree

# Regression: a two-stroke ran away to 15,000+ rpm at a closed throttle with the limiter and the overrun cut both active.
# Cause: TwoStrokeCylinder.advance (and TwoStrokeKernel) took |phi|, the UNWRAPPED crank angle, as the crank speed w. The piston's
# inertia work (m r^2 w^2 ...) and the wall film coefficient (w / WALL_REF_W)^0.8 therefore grew with every turn the engine had made
# instead of with how fast it was turning: a few hundred revolutions in, the motoring cylinder was putting kilonewton-metres in and
# out of the crank. Heywood s2.3 (slider-crank inertia force m r w^2 (cos + cos2/l)) is a function of speed alone.
# Part 1: two cylinders identical in everything but how many turns are on the unwrapped angle must do the same work.
# Part 2: the RD350 started, then held at a closed throttle for 25 s, never exceeds its redline and ends on its idle.
# Run: godot --headless --path . -s res://tests/unit/engine/two_stroke_runaway_test.gd
const DT := 1.0 / 60.0
const AGED_TURNS := 5000.0
const REL_TOL := 1.0e-9
const IDLE_BAND := 0.15
var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _spec(id: String) -> EngineSpec:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[id].keys():
		spec.set(key, Presets.PRESETS[id][key])
	return spec


func _init() -> void:
	await process_frame
	for id in ["yamaha_rd350", "kawasaki_ninja_150rr"]:
		_age_invariance(id)
		_burn_spans_the_real_duration(id)
		_closed_throttle_hold(id)
	print("two_stroke_runaway_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(0 if _fails == 0 else 1)


func _age_invariance(id: String) -> void:
	var spec := _spec(id)
	var fresh := TwoStrokeCylinder.new()
	var aged := TwoStrokeCylinder.new()
	for c in [fresh, aged]:
		c.setup(spec)
		c.start_at(0.0)
	aged.phi += AGED_TURNS * 360.0 # the same crank position, many turns later
	var tank_a := FuelTank.new()
	var tank_b := FuelTank.new()
	var worst := 0.0
	for step in 240:
		var dphi := 9000.0 * 6.0 * DT # 9000 rpm, the speed where the inertia term is largest
		var a: Vector2 = fresh.advance(dphi, DT, 0.6 * 101325.0, 300.0, 350.0, true, tank_a, 1.0, true, step % 7 == 0, 101325.0, 300.0)
		var b: Vector2 = aged.advance(dphi, DT, 0.6 * 101325.0, 300.0, 350.0, true, tank_b, 1.0, true, step % 7 == 0, 101325.0, 300.0)
		worst = maxf(worst, absf(a.x - b.x) / maxf(absf(a.x), 1.0))
	check(worst <= REL_TOL, "%s: cylinder work does not depend on turns already made (worst relative difference %.12f)" % [id, worst])


func _closed_throttle_hold(id: String) -> void:
	var spec := _spec(id)
	var sim := EngineSim.new()
	sim.audio_enabled = false
	var peak := 0.0
	for frame in int(12.0 / DT): # start, starter held well past the catch
		sim.step(DT, spec, 0.0, true, true, false, false, 1.0)
	for frame in int(25.0 / DT):
		sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
		peak = maxf(peak, sim.rpm)
	var target: float = spec.idle_target_rpm
	print("%s: 25 s closed throttle after a 12 s start: peak %.0f rpm, final %.0f rpm (idle %.0f, redline %.0f)" % [id, peak, sim.rpm, target, spec.redline_rpm])
	check(peak <= spec.redline_rpm, "%s never passes its redline at a closed throttle (peak %.0f)" % [id, peak])
	check(sim.running, "%s is still running" % id)
	check(absf(sim.rpm - target) <= target * IDLE_BAND, "%s ends on its idle (%.0f, want %.0f +-%.0f%%)" % [id, sim.rpm, target, IDLE_BAND * 100.0])


# The second defect behind the two-strokes' missing power: advance() read the crank speed as deg/s over TAU instead of over 360, 57
# times too high, so the burn lasted 464 deg at 5000 rpm and the charge never built a pressure. The 10-90 % burn must fit inside the
# burn duration the same relation (Heywood s9.2: tens of crank degrees) gives at the real speed.
func _burn_spans_the_real_duration(id: String) -> void:
	var spec := _spec(id)
	var rpm := 5000.0
	var c := TwoStrokeCylinder.new()
	c.setup(spec)
	c.start_at(0.0)
	var tank := FuelTank.new()
	var dt := 1.0 / 20000.0
	var dphi: float = rpm * 6.0 * dt
	var worst := 0.0
	var angle := 0.0
	var t10 := -1.0
	var t90 := -1.0
	for i in int(12.0 * 360.0 / dphi):
		c.advance(dphi, dt, 101325.0, 300.0, 340.0, true, tank, 1.0, true, false, 101325.0, 600.0)
		angle += dphi
		if c.phi >= 360.0:
			c.phi -= 360.0
		if c._burnt < 0.02:
			t10 = -1.0
			t90 = -1.0
		if t10 < 0.0 and c._burnt >= 0.1:
			t10 = angle
		if t10 >= 0.0 and t90 < 0.0 and c._burnt >= 0.9:
			t90 = angle
			if i > int(6.0 * 360.0 / dphi):
				worst = maxf(worst, t90 - t10)
	var limit := TwoStrokeCylinder.burn_duration_deg(rpm)
	check(worst > 0.0 and worst <= limit, "%s: the 10-90 %% burn at %.0f rpm spans %.1f deg, within the %.1f deg burn duration" % [id, rpm, worst, limit])
