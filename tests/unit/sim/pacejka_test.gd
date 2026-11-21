extends SceneTree

# Pacejka MF 6.2 steady-state pure-longitudinal tyre (natural-feel plan Task 1.1).
# The acceptance numbers come from docs/NATURAL_FEEL_PLAN.md: peak Fx at kappa=0.12 ~ 1.05*Fz +/-5 %,
# locked Fx at kappa=1.0 ~ 0.75*Fz +/-5 %. They are checked as written - no tolerance is widened here.
# The flag-off path must be bit-identical to the legacy Wheel.mu curve (regression contract).
# Yves's ruling 2026-11-20 (via steve, task t_0707bf3e): PDX1 to the documented 1.05 target, PVX2 defect
# fixed, peak location pinned at kappa=0.12. The two checks below the acceptance points are the regression
# tests for that ruling: peak location, and bounded force off nominal load (the PVX2=1e5 blow-up).
# Run: godot --headless --path . -s res://tests/unit/sim/pacejka_test.gd

const FLAG := "physics/pacejka_enabled"
const FZ_TEST := 1000.0 # N, = Wheel.PACEJKA_FZ0_N so dfz = 0 for the acceptance points

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	var w := Wheel.new()
	w.load_n = FZ_TEST

	# ---- flag OFF: identical to the legacy curve, everywhere ----
	ProjectSettings.set_setting(FLAG, false)
	var slips := [-1.0, -0.5, -0.3, -0.12, -0.05, 0.0, 0.05, 0.12, 0.3, 0.5, 1.0]
	var identical := true
	for s in slips:
		if w.tyre_mu(s) != Wheel.mu(s):
			identical = false
	check(identical, "flag off: tyre_mu is bit-identical to the legacy Wheel.mu over the slip sweep")
	w.resync(20.0)
	for i in 30:
		w.advance(1.0 / 60.0, 20.0, 400.0)
	var legacy_grip := Wheel.mu(w.slip()) * w.load_n
	check(w.grip_force() == legacy_grip, "flag off: grip_force matches the legacy arithmetic exactly")

	# ---- flag ON: the acceptance points, measured and reported ----
	ProjectSettings.set_setting(FLAG, true)
	var fx12: float = w._pacejka_Fx(0.12, FZ_TEST)
	var fx10: float = w._pacejka_Fx(1.0, FZ_TEST)
	var d12 := (fx12 / FZ_TEST - 1.05) / 1.05 * 100.0
	var d10 := (fx10 / FZ_TEST - 0.75) / 0.75 * 100.0
	print("measured: Fx(0.12)/Fz = %.6f (target 1.05, delta %+.3f%%, band [0.9975, 1.1025])" % [fx12 / FZ_TEST, d12])
	print("measured: Fx(1.0)/Fz  = %.6f (target 0.75, delta %+.3f%%, band [0.7125, 0.7875])" % [fx10 / FZ_TEST, d10])
	check(absf(fx12 - 1.05 * FZ_TEST) <= 0.05 * 1.05 * FZ_TEST,
		"peak Fx at kappa=0.12 is 1.05*Fz +/-5%% (measured %.4f*Fz, delta %+.3f%%)" % [fx12 / FZ_TEST, d12])
	check(absf(fx10 - 0.75 * FZ_TEST) <= 0.05 * 0.75 * FZ_TEST,
		"locked Fx at kappa=1.0 is 0.75*Fz +/-5%% (measured %.4f*Fz, delta %+.3f%%)" % [fx10 / FZ_TEST, d10])

	# where the curve actually peaks (informational: the plan assumes kappa=0.12)
	var best_mu := 0.0
	var best_k := 0.0
	for i in range(1, 2001):
		var k := float(i) / 2000.0
		var m: float = w._pacejka_Fx(k, FZ_TEST) / FZ_TEST
		if m > best_mu:
			best_mu = m
			best_k = k
	print("measured: true peak mu = %.6f at kappa = %.4f" % [best_mu, best_k])

	# ---- ruling regression 1: the peak sits at the documented slip, kappa = 0.12 ----
	# The plan's acceptance is "peak Fx at kappa=0.12", not just a force value somewhere near it.
	# Grid resolution is 0.0005, so +/-0.01 is 20 grid steps - tight, not brittle.
	check(absf(best_k - 0.12) <= 0.01,
		"the curve peaks at kappa=0.12 +/-0.01 (measured %.4f)" % best_k)

	# ---- ruling regression 2: bounded force off nominal load (the PVX2=1e5 blow-up) ----
	# Braking transfers load, so dfz != 0 in normal use. With the plan's PVX2=1e5 these points were
	# +/-1e7 N; a pure-Fx tyre mu must stay O(1). Bound [0, 1.2] is a blow-up guard, not an acceptance band.
	var sane := true
	for Fz in [500.0, 1500.0]:
		for k in [0.12, 1.0]:
			var m: float = w._pacejka_Fx(k, Fz) / Fz
			print("measured: off-nominal Fz=%.0f N kappa=%.2f -> mu = %.6f" % [Fz, k, m])
			if m < 0.0 or m > 1.2:
				sane = false
	check(sane, "off-nominal loads (dfz=+/-0.5) give bounded mu in [0, 1.2], no Svx blow-up")

	# ---- routing: mu(kappa) goes through Pacejka when the flag is on ----
	check(absf(w.tyre_mu(0.12) * FZ_TEST - fx12) < 1e-9, "flag on: tyre_mu routes through _pacejka_Fx at the current load")
	check(absf(w.tyre_mu(-0.12) - w.tyre_mu(0.12)) < 1e-12, "the routed curve is symmetric, like the legacy one")

	# ---- fallbacks and guards ----
	var saved: Dictionary = w.pacejka_coeffs.duplicate()
	w.pacejka_coeffs = {}
	check(w.tyre_mu(0.12) == Wheel.mu(0.12), "empty coefficient set falls back to the legacy curve even with the flag on")
	w.pacejka_coeffs = saved
	w.load_n = 0.0
	check(w.tyre_mu(0.12) == 0.0, "zero vertical load gives zero grip, no divide by zero")
	w.load_n = FZ_TEST
	ProjectSettings.set_setting(FLAG, false)
	check(w.tyre_mu(0.12) == Wheel.mu(0.12), "flag toggled back off returns to the legacy curve without a rebuild")

	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)
