class_name DrivenAxle
extends RefCounted

# A driven axle: two wheels with their own speeds, a differential between them, and the tyres' grip. Until this existed the driveline
# pushed the whole vehicle with the clutch torque and no tyre in the way, so a wheel could never spin and a differential could not matter.
#
# The tyre force follows physics/pacejka_enabled: flag ON routes through Wheel's MF 6.2 path (tyre_mu /
# _pacejka_Fx) at the side's effective load, flag OFF keeps the legacy two-parameter curve bit-identical
# (see _tyre_force and tests/unit/sim/driven_axle_pacejka_test.gd). A wheel is either STUCK, rolling with
# the road, in which case it carries whatever force the torque asks of it up to its grip limit mu_peak x grip x load, or SLIPPING, in which
# case its speed follows I dw/dt = torque - F r with F = mu(slip) x grip x load. It re-sticks when its slip is small again and the
# torque is within its limit.
#
# Differentials (torque between the two sides, T = axle torque at the wheels):
#   open    equal torque to both sides, T/2 each, whatever the speeds. The axle can pull no harder than twice its weaker side.
#   locked  both wheels turn together; the torque follows each side's grip. The axle can pull with the sum of both sides.
# No limited-slip: it needs the maker's preload and bias, which no preset has (an unsourced preload would be a made-up number).
#
# Inputs the owner must supply: wheel radius, wheel inertia, the load on each wheel (from the car's weight share and its longitudinal load
# transfer, EngineSpec.rear_load_share and cg_height_m) and the surface grip on each side (1 = the tyre curve as it is; 0.3 = ice-like).

const KAPPA_STICK := 0.02 # slip below which a slipping wheel may stick again

var kind := "open" # open | locked
var radius_m := 0.3
var inertia_kgm2 := 0.8 # per wheel
var omega := [0.0, 0.0] # left, right, rad/s
var grip := [1.0, 1.0] # surface grip scale per side
var load_n := [0.0, 0.0]
var stuck := [true, true]
var force_each := [0.0, 0.0] # tyre force on the vehicle from each side in the last step, N

# Tyre-model evaluator for the flag-on path: one Wheel carrying the ruling pacejka_coeffs (no new
# coefficients). Its load_n is set to the side's effective load immediately before each evaluation;
# advance() is synchronous, so no state races. Pure equation object, not a node.
var _tyre := Wheel.new()


# Highest tyre force the axle can put into the road without a wheel slipping, N.
static func capacity_force(diff_kind: String, load_l: float, load_r: float, grip_l: float, grip_r: float) -> float:
	var cap_l: float = Wheel.TYRE_MU_PEAK * grip_l * load_l
	var cap_r: float = Wheel.TYRE_MU_PEAK * grip_r * load_r
	if diff_kind == "locked":
		return cap_l + cap_r
	return 2.0 * minf(cap_l, cap_r) # open: equal torque, so the weaker side sets both


func capacity() -> float:
	return capacity_force(kind, load_n[0], load_n[1], grip[0], grip[1])


# Wheel speed, rad/s, of the carrier: the mean of the two wheels (the open-differential relation; a locked one turns both alike).
func carrier_omega() -> float:
	return 0.5 * (omega[0] + omega[1])


func all_stuck() -> bool:
	return stuck[0] and stuck[1]


# Puts both wheels back in step with the road.
func resync(speed: float) -> void:
	omega = [speed / maxf(radius_m, 1e-6), speed / maxf(radius_m, 1e-6)]
	stuck = [true, true]


# The tyre's longitudinal slip for driving, (w r - v) / max(w r, v): 0 rolling, 1 a spinning wheel on a stationary road. Signed: negative
# when the wheel is slower than the road (engine braking), at most 1 in size.
static func slip(wheel_omega: float, speed: float, radius: float) -> float:
	var surface := wheel_omega * radius
	var ref := maxf(maxf(surface, speed), 0.5)
	return clampf((surface - speed) / ref, -1.0, 1.0)


# One step. axle_torque is the torque at the wheels from the driveline, N·m (positive drives). Returns the total tyre force on the
# vehicle, N (positive pushes it forward).
func advance(dt: float, speed: float, axle_torque: float) -> float:
	var force := 0.0
	var r := maxf(radius_m, 1e-6)
	if kind == "locked":
		var cap: float = Wheel.TYRE_MU_PEAK * (grip[0] * load_n[0] + grip[1] * load_n[1])
		var demand: float = axle_torque / r
		var s: float = slip(omega[0], speed, r)
		var sync := 0.0 if stuck[0] else _sync_force(dt, speed, omega[0], 2.0 * inertia_kgm2)
		if (stuck[0] or absf(s) < KAPPA_STICK) and absf(demand + sync) <= cap:
			demand += sync
			stuck = [true, true]
			omega = [speed / r, speed / r]
			force_each = [demand * grip[0] * load_n[0] / maxf(grip[0] * load_n[0] + grip[1] * load_n[1], 1e-9), demand * grip[1] * load_n[1] / maxf(grip[0] * load_n[0] + grip[1] * load_n[1], 1e-9)]
			return demand
		stuck = [false, false]
		force_each = [_tyre_force(s, grip[0] * load_n[0]), _tyre_force(s, grip[1] * load_n[1])]
		var f: float = force_each[0] + force_each[1]
		var w: float = maxf(omega[0] + (axle_torque - f * r) / (2.0 * inertia_kgm2) * dt / _stiffness(dt, speed, omega[0], grip[0] * load_n[0] + grip[1] * load_n[1], 2.0 * inertia_kgm2), 0.0)
		omega = [w, w]
		return f
	for i in 2:
		var t: float = axle_torque * 0.5
		var cap: float = Wheel.TYRE_MU_PEAK * grip[i] * load_n[i]
		var demand: float = t / r
		var s: float = slip(omega[i], speed, r)
		var sync := 0.0 if stuck[i] else _sync_force(dt, speed, omega[i], inertia_kgm2)
		if (stuck[i] or absf(s) < KAPPA_STICK) and absf(demand + sync) <= cap:
			demand += sync
			stuck[i] = true
			omega[i] = speed / r
			force_each[i] = demand
			force += demand
		else:
			stuck[i] = false
			var f: float = _tyre_force(s, grip[i] * load_n[i])
			omega[i] = maxf(omega[i] + (t - f * r) / inertia_kgm2 * dt / _stiffness(dt, speed, omega[i], grip[i] * load_n[i], inertia_kgm2), 0.0)
			force_each[i] = f
			force += f
	return force


# A wheel that grips again is still turning a little off the road speed. That momentum goes into the vehicle (or comes
# out of it) through the tyre; dropping it lost a single cylinder's firing pulses. N, held for this one step.
func _sync_force(dt: float, speed: float, wheel_omega: float, inertia: float) -> float:
	if not Wheel.pacejka_enabled():
		return 0.0 # the legacy curve stays bit-identical to its captured trace
	var r := maxf(radius_m, 1e-6)
	return inertia * (wheel_omega - speed / r) / (r * maxf(dt, 1e-6))


# At a crawl the tyre is far stiffer than a physics step can follow (its slip is taken against almost no speed), and the
# wheel then jumped between spinning and locked every step. This is how many times over the step is, 1 when it is
# stable: dividing the change by it keeps the same balance point and takes the wheel there without overshooting.
func _stiffness(dt: float, speed: float, wheel_omega: float, effective_load: float, inertia: float) -> float:
	if not Wheel.pacejka_enabled():
		return 1.0 # the legacy curve stays bit-identical to its captured trace
	var ref := maxf(maxf(wheel_omega * radius_m, speed), 0.5)
	var slope: float = float(_tyre.pacejka_coeffs.PKX1) * effective_load # N per unit slip, the curve's steepest
	return maxf(dt * slope * radius_m * radius_m / (ref * maxf(inertia, 1e-6)), 1.0)


# Longitudinal tyre force from one side, N, signed in slip. Flag OFF: the legacy arithmetic verbatim,
# bit-identical (driven_axle_pacejka_test replays the pre-change trace). Flag ON: the same
# Wheel.tyre_mu / _pacejka_Fx path the braked wheels use, with this side's effective load (grip x load)
# as Fz, so the MF load sensitivity applies to the drive tyre too. Pure Fx; combined slip out of scope.
func _tyre_force(s: float, effective_load: float) -> float:
	if not Wheel.pacejka_enabled():
		return signf(s) * Wheel.mu(s) * effective_load
	_tyre.load_n = effective_load
	return signf(s) * _tyre.tyre_mu(s) * effective_load
