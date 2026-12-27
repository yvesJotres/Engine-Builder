extends SceneTree

# DrivenAxle (open and locked differential, grip-limited wheels). Invariants and hand values, not tuned numbers.
#   Loads 4,000 N per wheel, wheel radius 0.3 m, tyre peak mu 1.05 (Wheel.TYRE_MU_PEAK):
#   per-wheel limit 1.05 x 4000 x grip = 4200 N at grip 1, 840 N at grip 0.2.
#   open axle limit  = 2 x min(4200, 840) = 1680 N;  locked = 4200 + 840 = 5040 N.
# Run: godot --headless --path . -s res://tests/unit/sim/driven_axle_test.gd

var _fails := 0
const M := 1500.0
const R := 0.3


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _axle(kind: String, grip_l: float, grip_r: float) -> DrivenAxle:
	var a := DrivenAxle.new()
	a.kind = kind
	a.radius_m = R
	a.load_n = [4000.0, 4000.0]
	a.grip = [grip_l, grip_r]
	return a


# Drives the axle with a constant wheel torque for `seconds`, the vehicle (mass M, no other load) following the tyre force.
func _run(a: DrivenAxle, torque: float, seconds: float) -> Dictionary:
	var dt := 1.0 / 2400.0
	var v := 0.0
	var w_in := 0.0
	var loss := 0.0
	for i in int(seconds / dt):
		var f := a.advance(dt, v, torque)
		w_in += torque * a.carrier_omega() * dt
		for k in 2:
			loss += absf(a.force_each[k]) * maxf(a.omega[k] * R - v, 0.0) * dt if not a.stuck[k] else 0.0
		v += f / M * dt
	var ke_w := 0.0
	for k in 2:
		ke_w += 0.5 * a.inertia_kgm2 * a.omega[k] * a.omega[k]
	return {"v": v, "w_in": w_in, "loss": loss, "ke_v": 0.5 * M * v * v, "ke_w": ke_w}


func _init() -> void:
	await process_frame
	# hand values for the limits
	check(absf(DrivenAxle.capacity_force("open", 4000.0, 4000.0, 1.0, 0.2) - 1680.0) < 1.0, "open limit with split grip, hand value 1680 N")
	check(absf(DrivenAxle.capacity_force("locked", 4000.0, 4000.0, 1.0, 0.2) - 5040.0) < 1.0, "locked limit with split grip, hand value 5040 N")
	check(absf(DrivenAxle.capacity_force("open", 4000.0, 4000.0, 1.0, 1.0) - DrivenAxle.capacity_force("locked", 4000.0, 4000.0, 1.0, 1.0)) < 1e-6, "equal grip: open and locked have the same limit")

	# equal grip, torque inside the limit: every type gives T / r and the wheels roll with the road
	var t_small := 900.0 # per-wheel demand 450 / 0.3 = 1500 N, inside 4200
	var f_open := _axle("open", 1.0, 1.0)
	var f_lock := _axle("locked", 1.0, 1.0)
	var a := f_open.advance(1.0 / 2400.0, 0.0, t_small)
	var b := f_lock.advance(1.0 / 2400.0, 0.0, t_small)
	check(absf(a - t_small / R) < 1e-6 and absf(b - t_small / R) < 1e-6, "equal grip, small torque: force is T/r for both (%.1f, %.1f)" % [a, b])
	check(f_open.all_stuck() and f_lock.all_stuck(), "wheels stay stuck inside the limit")

	# split grip, 1,400 N.m: open's weak side spins, locked holds (4667 N is inside its 5040 N limit)
	var op := _axle("open", 1.0, 0.2)
	var lk := _axle("locked", 1.0, 0.2)
	var r_open := _run(op, 1400.0, 0.5)
	var r_lock := _run(lk, 1400.0, 0.5)
	check(op.stuck[0] and not op.stuck[1], "open: the high-grip side holds and the low-grip side spins")
	check(op.omega[1] * R > r_open.v * 1.2, "open: the low-grip wheel runs faster than the road (%.2f vs %.2f m/s)" % [op.omega[1] * R, r_open.v])
	check(absf(op.force_each[0] - 1400.0 * 0.5 / R) < 1.0, "open: equal torque to both sides, the holding side carries T/2r = %.1f N, got %.1f" % [1400.0 * 0.5 / R, op.force_each[0]])
	check(op.force_each[1] < 840.0 + 1.0, "open: the spinning side can carry no more than its limit, got %.1f N" % op.force_each[1])
	check(lk.all_stuck() and absf(lk.omega[0] - lk.omega[1]) < 1e-9 and absf(lk.omega[0] * R - r_lock.v) < 0.005, "locked: both wheels turn together at road speed")
	check(r_lock.v > r_open.v * 1.1, "locked accelerates harder than open on split grip (%.2f vs %.2f m/s)" % [r_lock.v, r_open.v])

	# energy: the torque's work equals the vehicle and wheel kinetic energy plus the slip loss, within 2 percent
	for run in [[r_open, "open"], [r_lock, "locked"]]:
		var rr: Dictionary = run[0]
		var out: float = rr.ke_v + rr.ke_w + rr.loss
		check(absf(rr.w_in - out) < 0.02 * rr.w_in, "%s: work in %.0f J, out %.0f J" % [run[1], rr.w_in, out])

	# a launch above the limit makes the wheels spin on uniform grip, and the force falls to the tyre curve, not to the demand
	var big := _axle("open", 1.0, 1.0)
	var r_big := _run(big, 3000.0, 0.3) # per-wheel demand 5000 N > 4200 N
	check(not big.all_stuck() and big.omega[0] * R > r_big.v, "over the limit the wheels spin")
	check(absf(big.omega[0] - big.omega[1]) < 1e-9, "equal grip and open: both wheels spin alike")
	_momentum_kept()
	print("driven_axle_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(1 if _fails > 0 else 0)


# A single cylinder's torque arrives in pulses: each one flicks the light wheel ahead of the road. What it gains there must
# reach the vehicle when it grips again, so the momentum of vehicle plus wheels equals the impulse put in.
func _momentum_kept() -> void:
	for hz: int in [1200, 2400, 7200]:
		var a := _axle("locked", 1.0, 1.0)
		a.load_n = [700.0, 700.0] # a motorcycle's rear, 1470 N at most
		a.inertia_kgm2 = 0.4
		var dt := 1.0 / hz
		var v := 2.0
		a.resync(v)
		var start: float = 215.0 * v + 2.0 * a.inertia_kgm2 * a.omega[0] / R
		var put_in := 0.0
		for i in hz * 3:
			# 75 pulses a second, mean 270 N.m (900 N, well under the grip), peaks of 5 times that
			var torque := 1350.0 if fmod(i * dt * 75.0, 1.0) < 0.2 else 0.0
			v += a.advance(dt, v, torque) * dt / 215.0
			put_in += torque / R * dt
		var kept: float = 215.0 * v + 2.0 * a.inertia_kgm2 * a.omega[0] / R - start
		check(absf(kept - put_in) < 0.05 * put_in, "pulsed drive at %d Hz keeps its momentum (%.0f of %.0f N.s)" % [hz, kept, put_in])
