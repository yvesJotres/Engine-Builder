extends SceneTree

# t_70e61aba: the exhaust-flow recording path (cylinder.gd / cylinder_kernel.cpp) must be bounded for ANY crank input.
#
# Mechanism: advance() subdivides the crank window into flow substeps. The crank-angle term of _flow_steps /
# flow_steps was ceil(|dphi|/max_deg) with NO cap, so an absurd crank speed made the substep count (and thus the
# frame cost) grow without bound. The bin walk that records each substep's exhaust flow into the 90-cell / 720 deg
# bank was likewise uncapped in the window span. The fix caps the angle term at the bank cell count (one flow
# sample per bin is the finest history the bank can record) and replaces any window covering >= 720 deg with a
# single constant fill: a full-cycle window writes every bin the same m_out/sdt, so the fill is the EXACT final
# state of the walk, not an approximation. Cap = cell count, derived from the bank geometry, not a magic number.
#
# These tests prove: (a) normal windows are untouched and GD/native agree bit-for-bit, (b) a full-cycle window
# yields a uniform finite bank on both paths, (c) absurd crank windows and an absurd whole-frame omega terminate
# inside a frame budget with finite state on both paths. Pre-fix the absurd cases never return (test hangs = red)
# and the full-cycle bank is not uniform; post-fix they finish in milliseconds.
#
# INVARIANT CHOSEN (leader verification 2026-11-22 16:07, option a): at unreachable dphi the bank SHOULD be
# uniform. Justification: the walk WRITES (assigns, never accumulates) the same m_out/sdt into every bin its
# window spans; a >= 720 deg window spans >= BINS+1 consecutive indices, covering every residue mod BINS, so
# its EXACT final state is the constant bank. Capping the substep budget at BINS makes every absurd window
# resolve as full-cycle substeps, so uniformity is the walk's own write rule carried to the limit -- not a
# separate approximation and not a rejection path. Absurd dphi is unreachable in operation (the limiter keeps
# dphi <= ~19 deg/substep); the invariant defines the semantics there. Every ceili argument is clamped in float
# BEFORE the int cast, identically in both twins (no UB for any finite input). Measured post-fix on the capped
# tree: GD dphi=1e6 and 1e9 advance in 2 ms, native 0 ms, EngineSim omega=1e7 step 3 ms (bin_bound_green.log).
#
# Run: godot --headless --path . -s tests/unit/engine/exhaust_bin_bound_test.gd

const BUDGET_MS := 500 # one advance() call
const SIM_BUDGET_MS := 1500 # one EngineSim.step at absurd omega
const SENTINEL := -1.0
const PARITY_TOL := 1.0e-6

var failures := 0


func _init() -> void:
	await process_frame
	_small_window_unchanged()
	_normal_parity()
	_full_cycle_fill()
	_absurd_bounded()
	_sim_absurd_rpm()
	print("exhaust_bin_bound_test: %s" % ("PASSED" if failures == 0 else "FAILED (%d problems)" % failures))
	quit(0 if failures == 0 else 1)


func _fail(msg: String) -> void:
	failures += 1
	print("FAIL " + msg)


func _cyl(phase: float) -> Cylinder:
	var spec := EngineSpec.new()
	var c := Cylinder.new()
	c.setup(spec.bore_mm, spec.stroke_mm, spec.compression_ratio, spec.reciprocating_kg(), spec.rod_over_crank_radius())
	c.set_cams(spec)
	c.start_at(phase)
	c.flow_step_deg = Cylinder.STEP_DEG
	c.pressure = 40000.0
	c.temp = 320.0
	c.mass = c.pressure * c.volume(c.phi) / (Cylinder.R * c.temp)
	c._u = c.mass * Cylinder.CV * c.temp
	c.port_p = 90000.0
	c.runner_q = 0.0
	return c


func _advance(c: Cylinder, dphi: float) -> void:
	var tank := FuelTank.new()
	tank.set_kind("ron95")
	# spark=false: no combustion, so the state evolution is smooth (motored + port exchange) and GD/native track.
	c.advance(dphi, 1.0 / 4800.0, Cylinder.P0, 300.0, 720.0, true, tank, 1.0, false, false, Cylinder.P0, 300.0)


# Read the bank cells directly (no exhaust_flow_at interpolation, which would smear across bin boundaries).
func _bins(c: Cylinder) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in Cylinder.EXHAUST_FLOW_BINS:
		if c._native_bins:
			out.append(float(c._st[Cylinder.S_BINS + i]))
		else:
			out.append(c._exhaust_flow_cycle[i])
	return out


func _paths() -> Array:
	var paths := [false]
	if Cylinder.native_available:
		paths.append(true)
	else:
		print("NOTE: CylinderKernel not loaded; GDScript path only")
	return paths


# A sub-cycle window writes exactly the bins it spans and leaves the rest alone — on both paths.
func _small_window_unchanged() -> void:
	for native in _paths():
		Cylinder.use_native = native
		# 15 deg from TDC: bins 0-1 written, 2..89 untouched
		var c := _cyl(0.0)
		c._exhaust_flow_cycle.fill(SENTINEL)
		_advance(c, 15.0)
		var b := _bins(c)
		for i in Cylinder.EXHAUST_FLOW_BINS:
			var touched := i <= 1
			if touched and b[i] == SENTINEL:
				_fail("native=%s 15deg window: bin %d not written" % [str(native), i])
			if not touched and b[i] != SENTINEL:
				_fail("native=%s 15deg window: bin %d overwritten" % [str(native), i])
		# 600 deg from 100 deg: bins 12..87 written, the rest untouched (still the loop path, < 720 deg)
		c = _cyl(100.0)
		c._exhaust_flow_cycle.fill(SENTINEL)
		_advance(c, 600.0)
		b = _bins(c)
		for i in Cylinder.EXHAUST_FLOW_BINS:
			var touched2 := i >= 12 and i <= 87
			if touched2 and b[i] == SENTINEL:
				_fail("native=%s 600deg window: bin %d not written" % [str(native), i])
			if not touched2 and b[i] != SENTINEL:
				_fail("native=%s 600deg window: bin %d overwritten" % [str(native), i])
	Cylinder.use_native = true


# Normal windows: GD and native must agree on the bank AND the carried state (the cap must not bite here).
func _normal_parity() -> void:
	if not Cylinder.native_available:
		return
	for phase in [0.0, 100.0, 350.0, 719.0]:
		for dphi in [5.0, 15.0, 90.0, 600.0]:
			Cylinder.use_native = false
			var cg := _cyl(phase)
			_advance(cg, dphi)
			var bg := _bins(cg)
			Cylinder.use_native = true
			var cn := _cyl(phase)
			_advance(cn, dphi)
			var bn := _bins(cn)
			for i in Cylinder.EXHAUST_FLOW_BINS:
				if absf(bg[i] - bn[i]) > PARITY_TOL * maxf(1.0, absf(bg[i])):
					_fail("parity phase=%s dphi=%s bin %d: GD %s vs native %s" % [str(phase), str(dphi), i, str(bg[i]), str(bn[i])])
			for f in ["phi", "mass", "temp", "pressure"]:
				var vg: float = cg.get(f)
				var vn: float = cn.get(f)
				if absf(vg - vn) > PARITY_TOL * maxf(1.0, absf(vg)):
					_fail("parity phase=%s dphi=%s %s: GD %s vs native %s" % [str(phase), str(dphi), f, str(vg), str(vn)])
	Cylinder.use_native = true


# A window covering >= 720 deg writes every bin the same flow: the final bank is uniform and finite.
# Post-cap these windows subdivide to <= 90 substeps each spanning >= 720 deg, so the fill path fires.
# Pre-cap the substep count is ~dphi/10 (huge) and the bank is NOT uniform -> red.
func _full_cycle_fill() -> void:
	for native in _paths():
		Cylinder.use_native = native
		for dphi in [1.0e5, 1.0e6]:
			var c := _cyl(100.0)
			c._exhaust_flow_cycle.fill(SENTINEL)
			_advance(c, dphi)
			var b := _bins(c)
			for i in Cylinder.EXHAUST_FLOW_BINS:
				if not is_finite(b[i]):
					_fail("native=%s dphi=%s bin %d not finite" % [str(native), str(dphi), i])
				if b[i] != b[0]:
					_fail("native=%s dphi=%s: full-cycle bank not uniform at bin %d (%s vs %s)" % [str(native), str(dphi), i, str(b[i]), str(b[0])])
	Cylinder.use_native = true


# Absurd crank windows must terminate inside the budget on both paths, with finite state.
func _absurd_bounded() -> void:
	for native in _paths():
		Cylinder.use_native = native
		for dphi in [1.0e6, 1.0e9]:
			var c := _cyl(100.0)
			var t0 := Time.get_ticks_msec()
			_advance(c, dphi)
			var ms := Time.get_ticks_msec() - t0
			if ms > BUDGET_MS:
				_fail("native=%s dphi=%s took %d ms (budget %d)" % [str(native), str(dphi), ms, BUDGET_MS])
			for f in ["phi", "mass", "temp", "pressure"]:
				if not is_finite(c.get(f)):
					_fail("native=%s dphi=%s: %s not finite" % [str(native), str(dphi), f])
			var b := _bins(c)
			for i in Cylinder.EXHAUST_FLOW_BINS:
				if not is_finite(b[i]):
					_fail("native=%s dphi=%s bin %d not finite" % [str(native), str(dphi), i])
			print("ok   native=%s dphi=%s advance in %d ms" % [str(native), str(dphi), ms])
	Cylinder.use_native = true


# The whole frame must terminate even if the crank arrives absurd (defense in depth behind the crank fix).
func _sim_absurd_rpm() -> void:
	Cylinder.use_native = true
	var spec := EngineSpec.new()
	var sim := EngineSim.new()
	sim.step(1.0 / 60.0, spec, 0.0, true, false, false, false, 1.0)
	sim.omega = 1.0e7 # ~9.5e7 rpm: no engine can turn this; the frame must still return
	var t0 := Time.get_ticks_msec()
	sim.step(1.0 / 60.0, spec, 0.0, true, false, false, false, 1.0)
	var ms := Time.get_ticks_msec() - t0
	if ms > SIM_BUDGET_MS:
		_fail("EngineSim.step at absurd omega took %d ms (budget %d)" % [ms, SIM_BUDGET_MS])
	if not is_finite(sim.omega) or not is_finite(sim.rpm):
		_fail("EngineSim omega/rpm not finite after absurd-omega step")
	print("ok   EngineSim.step at omega=1e7 in %d ms" % ms)
