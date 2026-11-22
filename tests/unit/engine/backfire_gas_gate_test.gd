extends SceneTree

# G4 — backfire GAS-STATE gate + GD/native parity (acceptance for t_a3336eab R1).
#
# Physics: a rev-bomb is unburnt charge igniting in HOT exhaust gas. The gate is
#   t_mix = 0.5*(cylinder gas T at mid-exhaust + exhaust-port blowdown T) > 900 K
#   AND unlit burnable charge > 0. The old port-WALL heat gate was a category
#   error: the wall is a slow thermal mass (measured 374..416 K after a 5 s WOT
#   soak + 2 s at the limiter) while the blowdown gas is 1430..1650 K — the wall
#   can never reach 900 K in normal operation, so the gate was dead and the
#   Fireblade never backfired. Wall heat now only DRIVES film evaporation (G1).
#
# This gate proves:
#   1. GD and native produce the SAME backfire events (count + joules) on the
#      same preset/scenario — the twin kernels agree on the new gate.
#   2. The gate fires on GAS temperature, not wall: pops occur while the wall is
#      still < 900 K (the old dead-gate regime) and the logged exhaust_temp at
#      ignition exceeds the 900 K gate.
#   3. The accepted 5 s WOT soak + 2 s limiter scenario produces a substantial
#      number of pops (the Fireblade rev-bomb), not zero.
#
# TEMPLATE PARITY — why release is banded, not strict (t_17d4f647, leader ruling
# 2026-11-22 07:32). DO NOT read the release tolerances as weakness:
#   The twin kernels are the SAME source, but debug and release templates compile
#   different libm/FP codegen. ULP-seeded divergence (documented in
#   cylinder_native_test.gd:7-9) grows through the chaotic free-rev integration;
#   one flipped 900 K crossing then cascades through the gate's positive feedback
#   (cylinder_kernel.cpp:833 — exhaust_temp = y.temp on the ignition stroke), so
#   event COUNT is not a structural invariant across build templates.
#   Mutation evidence (this scenario, Fireblade): pre-G4 release dll (sha256
#   3ac9bae2…) fires 0 native events — the dead wall gate; rebuilt release dll
#   (sha256 11dc43c2…) fires 450 vs GD 417; debug-native fires 417 (strict parity
#   holds there only as a contingent threshold landing).
#   Measured GD-vs-release spread at HEAD 45dc716 (probe_t17d4f647, 2026-11-22):
#     count +7.914% (417->450), total energy +7.082% (168889.734->180850.489 J),
#     mean event -0.7707% (405.011->401.890 J),
#     bulk quantiles p in [0.05,0.95] (0.001 grid): max rel dev 0.040080% @p=0.875,
#     low tail p<0.03: up to 91.96% — threshold-grazing small pops (21 vs 31
#     events, 3.32% vs 4.48% of total energy); this tail IS the chaos,
#     debug-native bulk max rel dev 1.674e-06 (ULP only — the spread is
#     template-induced, not a formula difference).
#   Release criterion (ruling): (a) occurrence verdict per scenario identical
#   (zero/many; the fuel-cut zero scenario is EXACT zero — a stray pop there is a
#   defect, not chaos), (b) total energy within +/-10% (mandated), (c) per-event
#   energy distribution: bulk quantiles within 0.0802% = 2 x measured 0.040080%,
#   mean event within 1.5414% = 2 x measured 0.770689%; the sub-5% tail is
#   excluded from the quantile band (chaos lives there) and its aggregate is
#   bounded by (b), (d) no-clipping invariant in BOTH templates.
#   Defect sensitivity: any wrong energy formula moves the BULK O(1-100%) >>
#   0.0802%; a gate missing the burnable conjunct pops in the fuel-cut scenario
#   (hot gas 1602 K, zero unlit charge); the old wall gate fails occurrence
#   (0 vs many). Only ULP-scale threshold chaos passes all four.
#   Audio (d): the live chain (blowdown -> ExhaustSound pulse + pop voice added
#   AFTER the tanh shaper, engine_sound.gd:310) measured peak 0.998640
#   (-0.012 dBFS), 0 of 352800 samples >= 1.0, identical GD/native and
#   debug/release. Headroom is thin by construction — this gate catches any
#   future pop stack that crosses 0 dBFS. Recording must not feed back:
#   audio-on events/joules must equal audio-off exactly.
#
# Run (debug, strict — default):
#   godot --headless --path . --quit-after 20000 -s res://tests/unit/engine/backfire_gas_gate_test.gd
# Run (release, banded): repoint windows.debug.x86_64 in gdextension/engine_sim.gdextension
#   at the template_release dll in a detached worktree, then
#   ENGINE_SIM_GATE_TEMPLATE=release godot --headless ... (same -s).
#   In a real template_release export OS.has_feature("template_release") selects
#   release mode automatically; the env var overrides for the repoint protocol.

const PRESET := "honda_cbr1000rrr_sp"
const DT := 1.0 / 60.0 # engine_sim physics_dt

# Release bands — derived from the measured spread above, NOT round numbers.
const RELEASE_TOTAL_TOL := 0.10        # ruling (b): mandated +/-10%
const RELEASE_QUANTILE_TOL := 0.000802 # ruling (c): 2 x 0.0004008 bulk max (p=0.875)
const RELEASE_MEAN_TOL := 0.015414     # ruling (c): 2 x 0.00770689 mean dev
const Q_LO := 0.05                     # bulk band excludes the threshold-grazing tail
const Q_HI := 0.95
const Q_STEP := 0.025                  # 37 points; includes the measured worst p=0.875

var _fails := 0
var _release_mode := false


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("  PASS  " + msg)
	else:
		_fails += 1
		print("  FAIL  " + msg)


func _gate_mode() -> String:
	var m := OS.get_environment("ENGINE_SIM_GATE_TEMPLATE")
	if m == "release" or m == "debug":
		return m
	return "release" if OS.has_feature("template_release") else "debug"


func _spec(spark_cut: bool) -> EngineSpec:
	var spec := EngineSpec.new()
	var props := {}
	for p in spec.get_property_list():
		props[p.name] = true
	for key in Presets.PRESETS[PRESET]:
		if props.has(key):
			spec.set(key, Presets.PRESETS[PRESET][key])
	spec.launch_control = false
	spec.overrun_pop = false # isolate the LIMITER rev-bomb, not decel pops
	spec.decel_cut = true
	spec.redline_rpm = 9000.0
	spec.limiter_spark_cut = spark_cut # false = fuel-cut limiter: no unlit charge
	return spec


func _quantile(sorted: Array, p: float) -> float:
	var i := p * float(sorted.size() - 1)
	var lo := int(i)
	var hi := mini(lo + 1, sorted.size() - 1)
	return float(sorted[lo]) + (float(sorted[hi]) - float(sorted[lo])) * (i - float(lo))


# Run the accepted scenario: start, 5 s WOT free-rev to the limiter (builds hot
# blowdown + port film), then 2 s held at the limiter with spark cut (or fuel cut).
# audio=true additionally drives the LIVE app's sound chain (main.gd wiring:
# blowdown flow + pop voice, exhaust_solver off) and measures the output peak.
func _run(native: bool, spark_cut: bool, audio: bool) -> Dictionary:
	Cylinder.use_native = native
	var sim := EngineSim.new()
	sim.audio_enabled = audio
	var spec := _spec(spark_cut)
	var sound: EngineSound = null
	# dict accumulator: GDScript lambdas capture primitives by value, dicts by ref
	var acc := {"peak": 0.0, "clipped": 0, "nsamples": 0, "heard": 0}
	if audio:
		sound = EngineSound.new()
		sound.setup(spec, ExhaustLayout.build(spec))
		acc.heard = sim.backfire_count
	var frames_per_step := int(DT * EngineSound.RATE)
	var drive_audio := func(throttle: float) -> void:
		if sound == null:
			return
		sound.rpm = sim.rpm
		sound.drive.update_from(sim, spec, throttle)
		sound.set_conditions(sim.o2_lambda(), sim.exhaust_temp_c(), sim.backpressure_pa())
		if sim.uses_pipe_sound():
			sound.push_flow(sim.exhaust.take_flow())
		else:
			sound.push_flow(sim.take_blowdown())
		sound.push_intake_flow(sim.take_intake_flow())
		if sim.backfire_count != acc.heard:
			acc.heard = sim.backfire_count
			if not sim.exhaust_solver:
				sound.backfire(sim.last_backfire_j)
		var buf := sound.render(frames_per_step)
		for s in buf:
			var m := maxf(absf(s.x), absf(s.y))
			acc.peak = maxf(acc.peak, m)
			if m >= 1.0:
				acc.clipped += 1
		acc.nsamples += buf.size()
	for i in 60: # start
		sim.step(DT, spec, 0.0, true, true, true, false, 1.0)
		drive_audio.call(0.0)
	for i in 300: # 5 s WOT free-rev to the limiter
		sim.step(DT, spec, 1.0, true, false, false, false, 1.0)
		drive_audio.call(1.0)
	sim.backfire_log_enabled = true
	sim.backfire_log_clear()
	var wall_max := 0.0
	var ex_max := 0.0
	var n0 := sim.backfire_count
	for i in 120: # 2 s held at the limiter
		sim.step(DT, spec, 1.0, true, false, false, false, 1.0)
		drive_audio.call(1.0)
		for c in sim.cylinders:
			wall_max = maxf(wall_max, c._port_heat)
			ex_max = maxf(ex_max, c.exhaust_temp)
	var events := 0
	var joules := 0.0
	var hot_pops := 0
	var energies := []
	for e in sim.backfire_log:
		if e.path == "valve":
			events += 1
			joules += e.energy_j
			energies.append(e.energy_j)
			if e.get("exhaust_temp_k", 0.0) > e.get("gate_k", 0.0):
				hot_pops += 1
	Cylinder.use_native = true
	if sound != null:
		sound.free()
	return {"events": events, "joules": joules, "wall_max": wall_max, "ex_max": ex_max,
		"hot_pops": hot_pops, "count_delta": sim.backfire_count - n0, "energies": energies,
		"audio_peak": acc.peak, "audio_clipped": acc.clipped, "audio_samples": acc.nsamples}


# GD-vs-native parity on the hot (many-pops) scenario. Debug: STRICT, unchanged.
# Release: banded per the ruling — occurrence, total, bulk distribution, semantics.
func _parity(gd: Dictionary, nat: Dictionary) -> void:
	# (a) occurrence verdict — both modes
	_check((gd.events > 0) == (nat.events > 0),
		"occurrence verdict identical (gd=%d native=%d)" % [gd.events, nat.events])
	if _release_mode:
		# distribution stats need events on both sides; a zero side already
		# failed the occurrence verdict above (old-wall-gate mutation: 0 vs 417)
		if gd.events == 0 or nat.events == 0:
			return
		# (b) total pop energy within +/-10%
		var dtotal := absf(nat.joules - gd.joules) / maxf(gd.joules, 1.0)
		_check(dtotal <= RELEASE_TOTAL_TOL,
			"total energy within 10%% (gd=%.3f native=%.3f, dev %+.3f%%)" % [gd.joules, nat.joules, dtotal * 100.0])
		# (c) per-event energy distribution: bulk quantiles + mean
		var g: Array = gd.energies.duplicate()
		var n: Array = nat.energies.duplicate()
		g.sort()
		n.sort()
		var worst := 0.0
		var worst_p := 0.0
		var p := Q_LO
		while p <= Q_HI + 1e-9:
			var qg := _quantile(g, p)
			if qg > 0.0:
				var d := absf(_quantile(n, p) - qg) / qg
				if d > worst:
					worst = d
					worst_p = p
			p += Q_STEP
		_check(worst <= RELEASE_QUANTILE_TOL,
			"bulk quantile max dev %.4f%% @p=%.3f <= 0.0802%% (2x measured 0.040080%%)" % [worst * 100.0, worst_p])
		var mg: float = float(gd.joules) / float(gd.events)
		var mn: float = float(nat.joules) / float(nat.events)
		var dmean := absf(mn - mg) / maxf(mg, 1e-9)
		_check(dmean <= RELEASE_MEAN_TOL,
			"mean event dev %+.3f%% <= 1.5414%% (2x measured 0.770689%%) (gd=%.3f native=%.3f J)" % [dmean * 100.0, mg, mn])
	else:
		_check(gd.events == nat.events, "event count gd=%d native=%d" % [gd.events, nat.events])
		_check(absf(nat.joules - gd.joules) <= 1e-4 * maxf(gd.joules, 1.0),
			"event joules gd=%.6f native=%.6f" % [gd.joules, nat.joules])
	# gas-state semantics — template-independent physics, both modes
	_check(nat.hot_pops > 0, "native pops ignite above the gas gate (hot_pops=%d)" % nat.hot_pops)
	_check(nat.wall_max < 900.0, "pops occur with wall < 900K (wall_max=%.0fK) — gas gate, not wall" % nat.wall_max)
	_check(nat.ex_max > 900.0, "blowdown gas exceeds the gate (ex_max=%.0fK)" % nat.ex_max)
	_check(nat.count_delta == nat.events, "backfire_count matches logged valve events (%d)" % nat.count_delta)


# (d) no-clipping invariant + recording-does-not-feed-back, per implementation.
func _audio_check(off: Dictionary, on: Dictionary, label: String) -> void:
	_check(on.audio_samples > 0, "%s rendered %d samples" % [label, on.audio_samples])
	_check(on.audio_clipped == 0, "%s no sample >= 1.0 (clipped=%d)" % [label, on.audio_clipped])
	_check(on.audio_peak < 1.0, "%s peak %.6f < 1.0 (%.2f dBFS)" % [
		label, on.audio_peak, 20.0 * log(maxf(on.audio_peak, 1e-12)) / log(10.0)])
	_check(on.events == off.events and on.joules == off.joules,
		"%s recording does not feed back (events %d=%d, joules %.6f=%.6f)" % [
			label, on.events, off.events, on.joules, off.joules])


func _init() -> void:
	await process_frame
	_release_mode = _gate_mode() == "release"
	print("G4 backfire gas-state gate — %s" % ("RELEASE (banded)" if _release_mode else "DEBUG (strict)"))
	var gd := _run(false, true, false)
	var nat := _run(true, true, false)
	print("GD    : events=%d E=%.3fJ wall_max=%.0fK ex_max=%.0fK hot_pops=%d" % [gd.events, gd.joules, gd.wall_max, gd.ex_max, gd.hot_pops])
	print("native: events=%d E=%.3fJ wall_max=%.0fK ex_max=%.0fK hot_pops=%d" % [nat.events, nat.joules, nat.wall_max, nat.ex_max, nat.hot_pops])
	_check(gd.events > 100, "GD scenario produces a substantial rev-bomb (got %d)" % gd.events)
	_parity(gd, nat)
	# zero-pop scenario: fuel-cut limiter. Gas is hot (gate COULD fire) but no
	# fuel is left unlit — the burnable>0 conjunct must hold. Exact zero in both
	# modes: a stray pop here is a defect, not threshold chaos.
	var gdf := _run(false, false, false)
	var natf := _run(true, false, false)
	print("fuelcut GD    : events=%d wall_max=%.0fK ex_max=%.0fK" % [gdf.events, gdf.wall_max, gdf.ex_max])
	print("fuelcut native: events=%d wall_max=%.0fK ex_max=%.0fK" % [natf.events, natf.wall_max, natf.ex_max])
	_check(gdf.ex_max > 900.0 and natf.ex_max > 900.0,
		"fuel-cut scenario gas is hot (gd=%.0fK native=%.0fK) — zero is not vacuous" % [gdf.ex_max, natf.ex_max])
	_check(gdf.events == 0 and natf.events == 0,
		"fuel-cut limiter: zero pops both implementations (gd=%d native=%d)" % [gdf.events, natf.events])
	_check(gdf.joules == 0.0 and natf.joules == 0.0, "fuel-cut limiter: zero joules both implementations")
	# (d) no-clipping invariant — live audio chain, both implementations, this template
	var gda := _run(false, true, true)
	var nata := _run(true, true, true)
	_audio_check(gd, gda, "GD audio")
	_audio_check(nat, nata, "native audio")
	print("\n%s (%d failures) mode=%s" % ["PASS" if _fails == 0 else "FAIL", _fails, "release" if _release_mode else "debug"])
	quit(0 if _fails == 0 else 1)
