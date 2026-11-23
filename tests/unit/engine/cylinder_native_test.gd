extends SceneTree

# The native Cylinder kernel (gdextension/src/cylinder_kernel.cpp) must give the same answers as the GDScript loop.
# Runs the same engine twice, once on each path, through a start, part throttle, a closed throttle and a wide-open rev to the limiter.
#  - The porting gate is the single-step comparison in _compare_one_step(): identical cylinder state in, all state values
#    compared after one advance(). It must agree to ONE_STEP_TOL. This is where a wrong formula or state mapping shows up.
#  - The long run is a smoke test. The editor's and the extension's CRT/libm can differ by one ULP in sin/cos/pow; that
#    difference amplifies through the port resonator, so the two runs cannot stay bit-identical for the whole run. The first
#    MIN_EXACT frames must still agree to REL_TOL, and the mean rpm over the wide-open stage must agree within AVG_TOL.
# Prints FAIL lines and exits non-zero on a mismatch. "-- --gd-twice" compares the GDScript path with itself.
# Run: godot --headless --path . -s tests/unit/engine/cylinder_native_test.gd
const PRESETS := ["honda_cbr150r", "kawasaki_zx25r", "ducati_panigale_v4"]
# Measured against the current physics. Leave margin, not zero. The ITB node (t_ca171b48) adds a stiff butterfly
# volume that amplifies the editor-vs-extension libm ULP difference faster through the port resonator, shortening
# the chaotic exact-agreement horizon. Re-measured GD-vs-native (t_ad4aa02f round 2, capped CCV sigma): honda 600
# (shared manifold, bit-identical), zx25r 29, ducati 120. The cap changed the burn-factor trajectory vs round 1
# (zx25r was 103), so the chaotic horizon moved -- this is trajectory dependence, not a porting error:
#   * the one-step porting gate (_compare_one_step + _compare_one_step_ccv) is BIT-IDENTICAL (diff 0.0) across all
#     presets/phases/wall temps and both CCV variants (capped draw + mean-work stretch), stronger than ONE_STEP_TOL;
#   * a GD-vs-GD run perturbed ~1 ULP per frame in the conserved state (--gd-perturb-ulp) reproduces the native drift
#     EXACTLY: zx25r frame 29 (same torque), ducati 120, honda 600. Native agrees with GD as long as GD agrees with a
#     1-ULP-perturbed copy of itself => the long-run drift is the libm chaos floor, not a porting error.
# (--gd-perturb mixture 1e-10 and --gd-perturb-burn 1e-12 are single-channel floors; they overestimate the horizon
# because they do not excite the stiff node mode the way distributed per-step libm rounding does.)
const MIN_EXACT := {"honda_cbr150r": 80, "kawasaki_zx25r": 20, "ducati_panigale_v4": 75}
const REL_TOL := 1.0e-6
const ONE_STEP_TOL := 1.0e-9
const ONE_STEP_PHASES := [0.0, 90.0, 180.0, 270.0, 360.0, 450.0, 540.0, 630.0]
const AVG_TOL := 0.03
const WOT_FRAMES := 240
const FIELDS := ["phi", "mass", "temp", "pressure", "burn_energy_left", "burn_energy", "port_p", "runner_q", "exhaust_temp",
	"peak_temp", "last_peak_temp", "last_lambda", "fuel_unburnt_kg", "backfire_j", "wall_loss_j", "enthalpy_in_j",
	"enthalpy_out_j", "exhaust_mdot", "exhaust_power", "last_imep", "last_peak_pressure", "last_dp_dtheta", "last_ca10",
	"last_ca50", "last_ca90", "last_burn_10_90", "last_fresh_kg", "last_ivc_temp", "last_residual_fraction",
	"node_p", "node_plate_mass", "node_bypass_mass"]

var failures := 0


func _init() -> void:
	await process_frame
	if not Cylinder.native_available:
		print("SKIP: the CylinderKernel library is not loaded, nothing to compare")
		quit(2)
		return
	if not ClassDB.class_has_method("CylinderKernel", "supports_smooth_seat_ramps"):
		print("FAIL: stale CylinderKernel; advance() would compare GDScript with itself. Rebuild the native library.")
		quit(2)
		return
	for preset in PRESETS:
		_compare(preset)
		_compare_one_step(preset)
		_compare_one_step_ccv(preset)
	if Cylinder._native_config_size < 28:
		print("NOTE: variable wall temperature used script fallback; rebuild native library to test native parity")
	print("cylinder_native_test: %s" % ("PASSED" if failures == 0 else "FAILED (%d problems)" % failures))
	quit(0 if failures == 0 else 1)


func _run(preset: String, native: bool, lambda: float = 1.0, perturb_burn: bool = false, perturb_ulp: bool = false) -> Dictionary:
	Cylinder.use_native = native
	var spec := EngineSpec.new()
	var p: Dictionary = Presets.PRESETS[preset]
	for key in p.keys():
		spec.set(key, p[key])
	var sim := EngineSim.new()
	var log := {"torque": [], "rpm": [], "fuel": [], "fields": [], "flow": []}
	var script := [[0.0, true, 90], [0.2, false, 150], [0.0, false, 120], [1.0, false, WOT_FRAMES]] # throttle, starter, frames
	for stage in script:
		for i in int(stage[2]):
			sim.step(1.0 / 60.0, spec, stage[0], true, stage[1], false, false, lambda)
			if perturb_burn and not native:
				# Burn-duration channel noise floor: the libm ULP difference between the twins enters through
				# burn timing, not mixture. Perturb the carried burn factor by 1e-12 relative each frame.
				for c in sim.cylinders:
					c._ccv_factor *= 1.0 + 1.0e-12
			if perturb_ulp and not native:
				# Distributed libm-ULP noise floor: nudge every cylinder's conserved state by ~1 ULP each frame,
				# mimicking the editor-vs-extension sin/cos/pow rounding that drives the long-run drift. _u and
				# mass are the independent energy/mass states (temp/pressure are derived from them each step).
				for c in sim.cylinders:
					c._u *= 1.0 + 2.2e-16
					c.mass *= 1.0 + 2.2e-16
			log.torque.append(sim.torque)
			log.rpm.append(sim.rpm)
			log.fuel.append(sim.fuel.mass_kg)
	for c in sim.cylinders:
		var row := []
		for f in FIELDS:
			row.append(c.get(f))
		log.fields.append(row)
		var bins := []
		for k in 24:
			bins.append(c.exhaust_flow_at(k * 30.0))
		log.flow.append(bins)
	Cylinder.use_native = true
	return log


func _close(a: float, b: float) -> bool:
	return absf(a - b) <= REL_TOL * maxf(1.0, maxf(absf(a), absf(b)))


func _close_tol(a: float, b: float, tol: float) -> bool:
	return absf(a - b) <= tol * maxf(1.0, maxf(absf(a), absf(b)))


# One identical cylinder state, one advance() call, both paths. This is the porting gate: it removes the chaotic
# long-run amplification and compares the model directly.
func _compare_one_step(preset: String) -> void:
	var spec := EngineSpec.new()
	var p: Dictionary = Presets.PRESETS[preset]
	for key in p.keys():
		spec.set(key, p[key])
	var bad := 0
	for wall_temp in [320.0, 420.0, 500.0]:
		for phase in ONE_STEP_PHASES:
			var gd := _one_step(spec, phase, false, wall_temp)
			var nat := _one_step(spec, phase, true, wall_temp)
			for f in FIELDS:
				if not _close_tol(gd[f], nat[f], ONE_STEP_TOL):
					bad += 1
					print("FAIL %s one-step phase %s wall %s %s: gdscript %s native %s" % [preset, str(phase), str(wall_temp), f, str(gd[f]), str(nat[f])])
					break
	if bad > 0:
		failures += bad
		print("%s one-step: %d phase(s) differ" % [preset, bad])


func _one_step(spec: EngineSpec, phase: float, native: bool, wall_temp: float = Cylinder.WALL_TEMP) -> Dictionary:
	Cylinder.use_native = native
	var c := Cylinder.new()
	c.wall_temp_k = wall_temp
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
	# Exercise the coupled ITB node orifice (t_ca171b48): real supply + plate/bypass areas so the one-step gate
	# covers the node filling-emptying solve, not just the sealed-node (area=0) algebra. Ignored when node_volume=0.
	c.node_supply = 95000.0
	c.node_p = 80000.0
	c.node_plate_area = 0.0005
	c.node_bypass_area = 0.00002
	var tank := FuelTank.new()
	tank.set_kind(spec.fuel)
	c.advance(2.0, 1.0 / 6000.0, Cylinder.P0, 300.0, 720.0, true, tank, 1.0, false, false, Cylinder.P0, 300.0)
	var row := {}
	for f in FIELDS:
		row[f] = c.get(f)
	Cylinder.use_native = true
	return row


# CCV porting gate (t_ad4aa02f round 2): the plain one-step gate starts with zero residual, so sigma=0 and
# neither the capped draw nor the mean-work stretch ever runs there. These two variants force them:
#  - "draw": start 1 deg before intake close with a dilute trapped charge; the 2 deg step crosses IVC, so
#    ccv_draw runs (flame-speed sigma, CCV_SIGMA_MAX cap, factor clamp) in both twins.
#  - "stretch": start mid-burn with a carried sigma/factor; the burn site applies the second-order
#    mean-work stretch in both twins. This is where a formula or operation-order porting error shows up.
const CCV_FIELDS := ["_ccv_factor", "_ccv_sigma"]


func _compare_one_step_ccv(preset: String) -> void:
	var spec := EngineSpec.new()
	var p: Dictionary = Presets.PRESETS[preset]
	for key in p.keys():
		spec.set(key, p[key])
	var bad := 0
	for variant in ["draw", "stretch"]:
		var gd := _one_step_ccv(spec, variant, false)
		var nat := _one_step_ccv(spec, variant, true)
		var worst := 0.0
		var worst_f := ""
		for f in FIELDS + CCV_FIELDS:
			var d := absf(gd[f] - nat[f]) / maxf(1.0, absf(gd[f]))
			if d > worst:
				worst = d
				worst_f = f
			if not _close_tol(gd[f], nat[f], ONE_STEP_TOL):
				bad += 1
				print("FAIL %s ccv-one-step %s %s: gdscript %s native %s" % [preset, variant, f, str(gd[f]), str(nat[f])])
				break
		print("  ccv-one-step %s %s: worst rel diff %s in %s" % [preset, variant, str(worst), worst_f])
	if bad > 0:
		failures += bad
		print("%s ccv one-step: %d variant(s) differ" % [preset, bad])


func _one_step_ccv(spec: EngineSpec, variant: String, native: bool) -> Dictionary:
	Cylinder.use_native = native
	var c := Cylinder.new()
	c.ccv_gain = 0.6
	c.ccv_seed = 12345 # applied by setup(); must precede it
	c.setup(spec.bore_mm, spec.stroke_mm, spec.compression_ratio, spec.reciprocating_kg(), spec.rod_over_crank_radius())
	c.set_cams(spec)
	c.flow_step_deg = Cylinder.STEP_DEG
	c.last_residual_fraction = 0.35
	c.last_lambda = 1.0
	var ign := 720.0
	if variant == "draw":
		c.start_at(c.intake_close - 1.0)
		c.pressure = 95000.0
		c.temp = 350.0
	else:
		c.start_at(5.0)
		c.pressure = 300000.0
		c.temp = 900.0
		c.burn_energy = 100.0
		c.burn_energy_left = 90.0
		c._ccv_sigma = 0.12
		c._ccv_factor = 1.1
		ign = 0.0
	c.mass = c.pressure * c.volume(c.phi) / (Cylinder.R * c.temp)
	c._u = c.mass * Cylinder.CV * c.temp
	c.port_p = 90000.0
	c.runner_q = 0.0
	var tank := FuelTank.new()
	tank.set_kind(spec.fuel)
	c.advance(2.0, 1.0 / 6000.0, Cylinder.P0, 300.0, ign, true, tank, 1.0, false, false, Cylinder.P0, 300.0)
	var row := {}
	for f in FIELDS + CCV_FIELDS:
		row[f] = c.get(f)
	Cylinder.use_native = true
	return row


func _mean_tail(values: Array) -> float:
	var sum := 0.0
	for i in range(values.size() - WOT_FRAMES, values.size()):
		sum += values[i]
	return sum / WOT_FRAMES


func _compare(preset: String) -> void:
	var gd := _run(preset, false)
	# "-- --gd-perturb" runs the GDScript path against itself with a 1e-10 difference in mixture: the size of drift that chaos alone gives
	var ua := OS.get_cmdline_user_args()
	var gd_vs_gd := ua.has("--gd-twice") or ua.has("--gd-perturb") or ua.has("--gd-perturb-burn") or ua.has("--gd-perturb-ulp")
	var nat := _run(preset, not gd_vs_gd,
		1.0 + (1.0e-10 if ua.has("--gd-perturb") else 0.0),
		ua.has("--gd-perturb-burn"), ua.has("--gd-perturb-ulp"))
	var frames: int = gd.torque.size()
	var first_bad := -1
	for i in frames:
		for key in ["torque", "rpm", "fuel"]:
			if not _close(gd[key][i], nat[key][i]):
				first_bad = i
				print("note: %s %s drifts apart at frame %d: gdscript %s native %s" % [preset, key, i, str(gd[key][i]), str(nat[key][i])])
				break
		if first_bad >= 0:
			break
	var exact_frames := frames if first_bad < 0 else first_bad
	var need: int = MIN_EXACT[preset]
	var bad := 0
	if exact_frames < need:
		bad += 1
		print("FAIL %s: the two paths agree for %d frames, need at least %d" % [preset, exact_frames, need])
	if first_bad < 0: # no drift: every public state value and the exhaust flow must also agree
		for ci in gd.fields.size():
			for fi in FIELDS.size():
				if not _close(gd.fields[ci][fi], nat.fields[ci][fi]):
					bad += 1
					print("FAIL %s cylinder %d %s: gdscript %s native %s" % [preset, ci, FIELDS[fi], str(gd.fields[ci][fi]), str(nat.fields[ci][fi])])
			for k in 24:
				if not _close(gd.flow[ci][k], nat.flow[ci][k]):
					bad += 1
					print("FAIL %s cylinder %d exhaust flow bin %d: gdscript %s native %s" % [preset, ci, k, str(gd.flow[ci][k]), str(nat.flow[ci][k])])
	# Mean rpm over the wide-open stage. Mean torque is not compared: at the rev limiter it swings from run to run (two GDScript
	# runs a 1e-10 apart in mixture already differ by more than 10x there), so it says nothing about the port.
	var a := _mean_tail(gd.rpm)
	var b := _mean_tail(nat.rpm)
	if absf(a - b) / maxf(absf(a), 1.0) > AVG_TOL:
		bad += 1
		print("FAIL %s mean rpm over the wide-open stage: gdscript %s native %s" % [preset, str(a), str(b)])
	failures += bad
	print("%s: %d frames, exact for %d, %d problems" % [preset, frames, exact_frames, bad])
