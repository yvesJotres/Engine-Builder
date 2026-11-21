extends SceneTree

# DrivenAxle rear-drive tyre routed through physics/pacejka_enabled (Task 1.1 follow-up, task t_9f33f769).
# Contract:
#   flag OFF -> bit-identical to the pre-change driven axle. Two proofs: (1) _tyre_force equals the legacy
#               arithmetic signf(s)*Wheel.mu(s)*load exactly over a slip x load grid (incl. zero load);
#               (2) a 600-step trace of both differentials on split grip, captured on the UNTOUCHED tree
#               2026-11-20 with the flag off, replayed here with exact float equality. The trace covers
#               stuck hold, spin-up past the limit, spin-down through zero into negative slip (engine
#               braking), weak-side re-stick via KAPPA_STICK, and stuck hold after re-stick. The strong
#               side chatters around s=0 at dt=1/240 (explicit Euler vs the stiff near-zero slip slope,
#               pre-existing and flag-independent; engine_sim runs 2400 Hz where it is stable).
#   flag ON  -> the slipping force equals signf(s) * Wheel.tyre_mu(s) * effective_load at matched slip/load,
#               with effective_load = grip*load passed as Fz (MF load sensitivity on the drive tyre),
#               checked both directly on a grid and every step through advance() on both differentials
#               (slip sampled pre-step, exactly as advance() evaluates it before integrating omega).
# No new coefficients: the axle evaluates through a Wheel instance carrying the ruling pacejka_coeffs.
# The trace floats are embedded as raw float64 bytes (base64), NOT decimal literals: GDScript's decimal
# literal parsing is 1-ulp lossy (measured: 102.03211486205527 parses to the neighbour double), which
# would fake a bit-identity failure. The probe is deterministic across processes (verified by diff).
# Run: godot --headless --path . -s res://tests/unit/sim/driven_axle_pacejka_test.gd

const FLAG := "physics/pacejka_enabled"
const DT := 1.0 / 240.0
const V := 10.0 # m/s, road speed held fixed so the trace is deterministic
const SLIPS := [-1.0, -0.5, -0.3, -0.12, -0.02, 0.0, 0.02, 0.12, 0.3, 0.5, 1.0]
const LOADS := [0.0, 500.0, 800.0, 1000.0, 1500.0, 4000.0]

# Pre-change capture (flag OFF, untouched tree, 2026-11-20), every 5th of 600 steps:
# 120 samples x [force_each_l, force_each_r, omega_l, omega_r] as float64 LE bytes, plus stuck flags.
# Torque schedule: 300 N.m [0,40), 3000 [40,160), -3000 [160,320), 0 [320,480), 300 [480,600).
const TRACE_OPEN_B64 := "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"
const TRACE_OPEN_STICK := [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1]
const TRACE_LOCKED_B64 := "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AAAAAKuqqqqqqkBAq6qqqqqqQEAAAAAAAAAAAAAAAAAAAAAAq6qqqqqqQECrqqqqqqpAQAAAAAAAAAAAAAAAAAAAAACrqqqqqqpAQKuqqqqqqkBAAAAAAAAAAAAAAAAAAAAAAKuqqqqqqkBAq6qqqqqqQEAAAAAAAAAAAAAAAAAAAAAAq6qqqqqqQECrqqqqqqpAQAAAAAAAAAAAAAAAAAAAAACrqqqqqqpAQKuqqqqqqkBAAAAAAAAAAAAAAAAAAAAAAKuqqqqqqkBAq6qqqqqqQEAAAAAAAAAAAAAAAAAAAAAAq6qqqqqqQECrqqqqqqpAQAAAAAAAAAAAAAAAAAAAAACrqqqqqqpAQKuqqqqqqkBAAAAAAAAAAAAAAAAAAAAAAKuqqqqqqkBAq6qqqqqqQEAAAAAAAAAAAAAAAAAAAAAAq6qqqqqqQECrqqqqqqpAQAAAAAAAAAAAAAAAAAAAAACrqqqqqqpAQKuqqqqqqkBAq6qqqqoKikBVVVVVVdVkQKuqqqqqqkBAq6qqqqqqQECrqqqqqgqKQFVVVVVV1WRAq6qqqqqqQECrqqqqqqpAQKuqqqqqCopAVVVVVVXVZECrqqqqqqpAQKuqqqqqqkBAq6qqqqoKikBVVVVVVdVkQKuqqqqqqkBAq6qqqqqqQECrqqqqqgqKQFVVVVVV1WRAq6qqqqqqQECrqqqqqqpAQKuqqqqqCopAVVVVVVXVZECrqqqqqqpAQKuqqqqqqkBAq6qqqqoKikBVVVVVVdVkQKuqqqqqqkBAq6qqqqqqQECrqqqqqgqKQFVVVVVV1WRAq6qqqqqqQECrqqqqqqpAQKuqqqqqCopAVVVVVVXVZECrqqqqqqpAQKuqqqqqqkBAq6qqqqoKikBVVVVVVdVkQKuqqqqqqkBAq6qqqqqqQECrqqqqqgqKQFVVVVVV1WRAq6qqqqqqQECrqqqqqqpAQKuqqqqqCopAVVVVVVXVZECrqqqqqqpAQKuqqqqqqkBAq6qqqqoKikBVVVVVVdVkQKuqqqqqqkBAq6qqqqqqQECrqqqqqgqKQFVVVVVV1WRAq6qqqqqqQECrqqqqqqpAQKuqqqqqCopAVVVVVVXVZECrqqqqqqpAQKuqqqqqqkBAq6qqqqoKikBVVVVVVdVkQKuqqqqqqkBAq6qqqqqqQECrqqqqqgqKQFVVVVVV1WRAq6qqqqqqQECrqqqqqqpAQKuqqqqqCopAVVVVVVXVZECrqqqqqqpAQKuqqqqqqkBAq6qqqqoKikBVVVVVVdVkQKuqqqqqqkBAq6qqqqqqQECrqqqqqgqKQFVVVVVV1WRAq6qqqqqqQECrqqqqqqpAQKuqqqqqCopAVVVVVVXVZECrqqqqqqpAQKuqqqqqqkBAq6qqqqoKikBVVVVVVdVkQKuqqqqqqkBAq6qqqqqqQECrqqqqqgqKQFVVVVVV1WRAq6qqqqqqQECrqqqqqqpAQKuqqqqqCopAVVVVVVXVZECrqqqqqqpAQKuqqqqqqkBA"
const TRACE_LOCKED_STICK := [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _axle(kind: String) -> DrivenAxle:
	var a := DrivenAxle.new()
	a.kind = kind
	a.radius_m = 0.3
	a.load_n = [4000.0, 4000.0]
	a.grip = [1.0, 0.2] # effective loads 4000 N vs 800 N: different dfz on each side
	return a


func _torque(i: int) -> float:
	if i >= 40 and i < 160:
		return 3000.0
	if i >= 160 and i < 320:
		return -3000.0
	if i >= 320 and i < 480:
		return 0.0
	return 300.0


func _trace_rows(b64: String, stick: Array) -> Array:
	var f := Marshalls.base64_to_raw(b64).to_float64_array()
	var rows := []
	for j in 120:
		rows.append([f[j * 4], f[j * 4 + 1], f[j * 4 + 2], f[j * 4 + 3], stick[j * 2], stick[j * 2 + 1]])
	return rows


func _trace_check(a: DrivenAxle, trace: Array, label: String) -> void:
	var bad := 0
	var first := ""
	for i in 600:
		a.advance(DT, V, _torque(i))
		if i % 5 == 4:
			var row: Array = trace[int(i / 5.0)]
			var got := [a.force_each[0], a.force_each[1], a.omega[0], a.omega[1], 1 if a.stuck[0] else 0, 1 if a.stuck[1] else 0]
			for k in 6:
				if got[k] != row[k]:
					bad += 1
					if first == "":
						first = "step %d field %d: got %.17f want %.17f" % [i, k, got[k], row[k]]
	check(bad == 0, "flag off: %s axle trace bit-identical to the pre-change capture (%s)" % [label, first if bad > 0 else "600 steps, 120 samples, exact equality"])


func _init() -> void:
	await process_frame
	var a := _axle("open")
	var w := Wheel.new()

	# ---- flag OFF: the legacy arithmetic, exactly ----
	ProjectSettings.set_setting(FLAG, false)
	var legacy_exact := true
	for s in SLIPS:
		for L in LOADS:
			if a._tyre_force(s, L) != signf(s) * Wheel.mu(s) * L:
				legacy_exact = false
	check(legacy_exact, "flag off: _tyre_force(s, L) == signf(s)*Wheel.mu(s)*L exactly over the slip x load grid (incl. L=0)")
	_trace_check(_axle("open"), _trace_rows(TRACE_OPEN_B64, TRACE_OPEN_STICK), "open")
	_trace_check(_axle("locked"), _trace_rows(TRACE_LOCKED_B64, TRACE_LOCKED_STICK), "locked")

	# ---- flag ON: matched slip/load equality with the braked-wheel path ----
	ProjectSettings.set_setting(FLAG, true)
	var exact := true
	var mf_ok := true
	for s in SLIPS:
		for L in LOADS:
			if L <= 0.0:
				continue
			w.load_n = L
			var f: float = a._tyre_force(s, L)
			if f != signf(s) * w.tyre_mu(s) * L:
				exact = false
			if absf(f - signf(s) * w._pacejka_Fx(absf(s), L)) > 1e-9:
				mf_ok = false
	check(exact, "flag on: _tyre_force(s, L) == signf(s)*tyre_mu(s)*L exactly, tyre_mu evaluated at Fz = L")
	check(mf_ok, "flag on: _tyre_force equals the MF 6.2 force signf(s)*_pacejka_Fx(|s|, L) within 1e-9 N")

	# through advance(): every slipping step, both differentials, per-side Fz = grip*load
	for kind in ["open", "locked"]:
		var ax := _axle(kind)
		var wl := Wheel.new()
		var wr := Wheel.new()
		var matched := true
		var spinning_seen := false
		for i in 240:
			var t := 3000.0 if i < 120 else -3000.0
			var omega_pre := [ax.omega[0], ax.omega[1]]
			ax.advance(DT, V, t)
			for k in 2:
				if not ax.stuck[k]:
					spinning_seen = true
					var s: float = DrivenAxle.slip(omega_pre[k], V, ax.radius_m)
					var L: float = ax.grip[k] * ax.load_n[k]
					var wk := wl if k == 0 else wr
					wk.load_n = L
					if ax.force_each[k] != signf(s) * wk.tyre_mu(s) * L:
						matched = false
		check(spinning_seen, "flag on: %s axle leaves the stuck state under over-limit torque" % kind)
		check(matched, "flag on: %s axle slipping force_each == signf(s)*tyre_mu(s)*(grip*load) at every slipping step" % kind)

	# ---- MF load sensitivity reaches the drive tyre (no new coefficients; Dx = (PDX1 + PDX2*dfz)*Fz) ----
	var mu_lo: float = a._tyre_force(0.12, 500.0) / 500.0
	var mu_hi: float = a._tyre_force(0.12, 1500.0) / 1500.0
	print("measured: drive-tyre mu(0.12) = %.6f at 500 N, %.6f at 1500 N" % [mu_lo, mu_hi])
	check(mu_lo > mu_hi, "flag on: peak-region mu falls with load (500 N vs 1500 N), the MF load sensitivity is live")
	check(a._tyre_force(0.12, 2000.0) < 2.0 * a._tyre_force(0.12, 1000.0), "flag on: force is not proportional to load")
	check(a._tyre_force(1.0, 1000.0) != Wheel.mu(1.0) * 1000.0, "flag on: the drive tyre no longer uses the legacy curve at locked slip")

	# ---- guards and live toggling ----
	check(a._tyre_force(0.3, 0.0) == 0.0, "flag on: zero effective load gives zero force, no divide by zero")
	check(a._tyre_force(-0.3, 1000.0) == -a._tyre_force(0.3, 1000.0), "flag on: the routed force is odd in slip (drive vs engine braking)")
	ProjectSettings.set_setting(FLAG, false)
	var off: float = a._tyre_force(0.3, 1000.0)
	check(off == signf(0.3) * Wheel.mu(0.3) * 1000.0, "flag toggled off mid-life returns to the legacy curve without a rebuild")
	ProjectSettings.set_setting(FLAG, true)
	check(a._tyre_force(0.3, 1000.0) != off, "flag toggled on mid-life routes through MF without a rebuild")

	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)
