extends SceneTree

# Cycle-to-cycle combustion variability (t_ad4aa02f).
#
# The burn duration carries a physically-motivated cyclic dispersion: sigma = gain * x_residual * (S_L_ref / S_L),
# drawn from a seeded xorshift32 PRNG as a bounded Irwin-Hall(4) variate, so the 10-90 burn duration of successive
# firing cycles varies like a real SI engine (idle COV of a few percent) instead of being identical every cycle.
# This test pins the mechanism:
#   - variation is PRESENT (COV of the 10-90 burn duration above a floor) and BOUNDED (factor stays in [0.5, 1.5]);
#   - it is DETERMINISTIC: the same seed replays the identical sequence; a different seed gives a different one;
#   - gain = 0 disables it exactly (zero dispersion);
#   - the GDScript and native twins both carry it (the one-step porting gate in cylinder_native_test covers formula parity).
#
# Run: godot --headless --path . -s tests/unit/engine/combustion_variability_test.gd

const PRESET := "kawasaki_ninja_300"
const RPM := 3000.0
const CYCLES := 80
const FACTOR_LO := 0.5
const FACTOR_HI := 1.5

var _fails := 0
var _checks := 0


func _init() -> void:
	await process_frame
	var spec := EngineSpec.new()
	var p: Dictionary = Presets.PRESETS[PRESET]
	for key in p.keys():
		spec.set(key, p[key])
	var native := Cylinder.native_available
	# Same seed twice: bit-identical replay. Different seed: a different sequence. Gain 0: no dispersion.
	var a := _burns(spec, 12345, 0.6, native)
	var b := _burns(spec, 12345, 0.6, native)
	var c := _burns(spec, 98765, 0.6, native)
	var off := _burns(spec, 12345, 0.0, native)
	_check(a.size() >= 20, "enough firing cycles sampled (got %d)" % a.size())
	_check(a == b, "same seed replays the identical burn-duration sequence")
	_check(a != c, "a different seed gives a different sequence")
	var cov := _cov(a)
	# the burn follows the trapped burnt gas, so the first cycles settle: judge the second half
	var cov_off := _cov(off.slice(off.size() / 2))
	print("burn-duration COV: gain0.6=%.3f%%  gain0=%.4f%%  (n=%d)" % [cov * 100.0, cov_off * 100.0, a.size()])
	_check(cov > 0.003, "variation is present: COV %.3f%% above the 0.3%% floor" % (cov * 100.0))
	_check(cov < 0.15, "variation is bounded: COV %.3f%% below 15%%" % (cov * 100.0))
	_check(cov_off < 0.0005, "gain=0 disables dispersion: COV %.4f%% ~ 0" % (cov_off * 100.0))
	# Bounded factor: every burn duration stays within [0.5, 1.5] of the median (the clamp on the draw).
	var med := _median(a)
	var lo := med * FACTOR_LO
	var hi := med * FACTOR_HI
	var in_range := true
	for v in a:
		if v < lo * 0.98 or v > hi * 1.02:
			in_range = false
	_check(in_range, "every burn duration stays inside the [0.5, 1.5] factor clamp about the median")
	# The GDScript twin carries the same mechanism (presence + determinism), independent of the native library.
	if native:
		var gd := _burns(spec, 12345, 0.6, false)
		var gd2 := _burns(spec, 12345, 0.6, false)
		_check(gd == gd2, "GDScript path is deterministic for a fixed seed")
		_check(_cov(gd) > 0.003, "GDScript path also shows the dispersion (COV %.3f%%)" % (_cov(gd) * 100.0))
	# Mean-work stretch guard (round 2, t_ad4aa02f). eps = 0.5*kappa*sigma^2, kappa = -b*W''/W', clamped to
	# [0, CCV_STRETCH_MAX]. MEASURED: the ideal-gas work-potential surrogate is CONCAVE in burn duration
	# (W'' < 0) across the firing envelope -- corroborated by the solver's own IMEP-vs-burn fit (c2 < 0,
	# ccv_work_probe). Concave W means zero-mean scatter LOWERS E[W] (Jensen), so the non-negative stretch
	# guard evaluates to 0 here: it is a correct guard that is INACTIVE in this concave regime. Mean-work
	# neutrality at the shipped cap is therefore delivered by the small validity-bounded scatter near a work
	# extremum (probe: dIMEP -0.54%, within ~1 SEM), NOT by active stretch compensation. Pin that truth.
	var cs := Cylinder.new()
	cs.setup(spec.bore_mm, spec.stroke_mm, spec.compression_ratio, spec.reciprocating_kg(), spec.rod_over_crank_radius())
	var d := cs._ccv_work_derivs(21.0, -1.0) # idle-like geometry: b ~ 21 deg, spark ~ TDC
	_check(d.z < 0.0, "work potential concave in burn duration at idle (W''=%.6f < 0) => non-negative stretch inactive" % d.z)
	var e0 := cs._ccv_mean_stretch(0.0, 21.0, -1.0)
	var e15 := cs._ccv_mean_stretch(0.15, 21.0, -1.0)
	var e23 := cs._ccv_mean_stretch(2.3, 21.0, -1.0)
	_check(e0 == 0.0, "sigma=0 => zero stretch (gain0 neutrality)")
	_check(e15 >= 0.0 and e15 <= Cylinder.CCV_STRETCH_MAX and e23 >= 0.0 and e23 <= Cylinder.CCV_STRETCH_MAX, "stretch guard bounded in [0, cap] (eps15=%.4f eps23=%.4f)" % [e15, e23])
	if _fails == 0:
		print("combustion_variability_test: PASSED (%d checks)" % _checks)
		quit(0)
	else:
		push_error("combustion_variability_test: %d of %d checks failed" % [_fails, _checks])
		quit(1)


func _check(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FAIL " + msg)


# Drive one cylinder at a fixed speed, wide open, firing, and collect the 10-90 burn duration of each closed cycle.
func _burns(spec: EngineSpec, seed: int, gain: float, native: bool) -> Array:
	Cylinder.use_native = native
	var cy := Cylinder.new()
	cy.ccv_seed = seed
	cy.ccv_gain = gain
	cy.setup(spec.bore_mm, spec.stroke_mm, spec.compression_ratio, spec.reciprocating_kg(), spec.rod_over_crank_radius())
	cy.set_cams(spec)
	cy.start_at(0.0)
	cy.flow_step_deg = Cylinder.STEP_DEG
	var tank := FuelTank.new()
	tank.set_kind(spec.fuel)
	var dphi := 1.0
	var dt := dphi / (RPM * 6.0) # crank deg/s = rpm * 360 / 60
	var burns: Array = []
	var io := cy.intake_open
	var prev := cy.phi
	for i in CYCLES * 720:
		cy.advance(dphi, dt, Cylinder.P0, 300.0, 700.0, true, tank, 1.0, true)
		# A cycle closes when the crank crosses intake_open (where _close_cycle books the burn). phi is monotonic.
		if floorf((cy.phi - io) / 720.0) > floorf((prev - io) / 720.0) and cy.last_burn_10_90 > 0.0:
			burns.append(cy.last_burn_10_90)
		prev = cy.phi
	Cylinder.use_native = true
	return burns


func _cov(v: Array) -> float:
	if v.size() < 2:
		return 0.0
	var m := _mean(v)
	if m <= 0.0:
		return 0.0
	var s := 0.0
	for x in v:
		s += (x - m) * (x - m)
	return sqrt(s / (v.size() - 1)) / m


func _mean(v: Array) -> float:
	var s := 0.0
	for x in v:
		s += x
	return s / maxf(1.0, float(v.size()))


func _median(v: Array) -> float:
	if v.is_empty():
		return 0.0
	var s := v.duplicate()
	s.sort()
	return float(s[s.size() / 2])
