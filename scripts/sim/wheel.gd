class_name Wheel
extends RefCounted

# One braked wheel: its own angular speed, the slip it is running at, and the grip that follows from it. The simulator
# used to brake the whole bike with one force (EngineSim.BRAKE_FORCE); a wheel that can turn slower than the road is what
# makes a lock-up, and therefore ABS, possible to model at all.
#
# The grip curve is a single peak in slip: it rises to TYRE_MU_PEAK at TYRE_SLIP_PEAK and falls from there, so at 100 %
# slip (a locked wheel) the tyre keeps far less grip than it had at 12 % - which is exactly why a locked front wheel
# takes longer to stop than one the ABS is cycling.

const TYRE_SLIP_PEAK := 0.12 # slip ratio at peak grip; 10-15 % is the textbook figure for a longitudinal tyre
const TYRE_MU_PEAK := 1.05 # peak friction coefficient, dry tarmac on a sports tyre
const TYRE_MU_LOCKED := 0.75 # sliding friction: a locked tyre keeps about 70 % of its peak grip, not a quarter
const MIN_SPEED := 0.5 # m/s, below this a wheel cannot slip meaningfully, so slip is reported as 0
const PACEJKA_FZ0_N := 1000.0 # N, nominal vertical load the MF coefficients are referenced to (dfz = (Fz-Fz0)/Fz0).
# Assumption, not a measured figure: a ~200 kg sportbike carries about half its weight on the front wheel statically.
# The plan does not name Fz0; the acceptance points are ratios at dfz = 0, so they do not depend on this choice.

# Pacejka MF 6.2 pure-longitudinal coefficient set, from docs/NATURAL_FEEL_PLAN.md Task 1.1
# (example 120/70ZR17 front), adjusted per Yves's ruling 2026-11-20 (task t_0707bf3e):
#   PDX1 1.0 -> 1.05   the plan's own documented peak-mu target (1.0 capped the curve at mu=1.0).
#   PKX1 21.0 -> 25.0212  derived, not tuned: the MF peak sits at u=1.78723 for Cx=1.6, Ex=0.4, so
#                      kappa_peak=0.12 needs Bx=u/0.12=14.8936 and PKX1=Bx*Cx*PDX1=25.0212.
#                      (The 18.5 floated in the first report was an inverted-ratio arithmetic slip;
#                      measured, it puts the peak at kappa=0.162 and misses the locked point +5.10%.)
#   PVX2 1.0e5 -> 0.0  defect fix: Svx=Fz*PVX2*dfz blew up to +/-7.5e7 N off nominal load. 0 removes
#                      the vertical shift entirely (PVX1=0 too); the ruling also allowed 1e-5.
# Equations, derivation and measured acceptance: docs/engine_physics/17_pacejka_tyre_model.md.
# RBX*/RCX*/REX*/RHX* are rolling-resistance *moment* coefficients (My); the simplified pure-Fx form does not use them.
var pacejka_coeffs: Dictionary = {
	"PCX1": 1.6, "PDX1": 1.05, "PDX2": -0.05, "PDX3": 0.0,
	"PEX1": 0.4, "PEX2": 0.0, "PEX3": 0.0, "PEX4": 0.0,
	"PKX1": 25.0212, "PKX2": 10.0, "PKX3": -0.4,
	"PHX1": 0.0, "PHX2": 0.0,
	"PVX1": 0.0, "PVX2": 0.0,
	"RBX1": 1.0, "RBX2": 0.0, "RBX3": 0.0,
	"RCX1": 1.0, "REX1": 0.0, "REX2": 0.0,
	"RHX1": 0.0
}

var radius_m := 0.3 # tyre radius, m
var inertia_kgm2 := 0.8 # wheel plus tyre: about 10 kg at a 0.4 m radius of gyration
var omega := 0.0 # wheel angular speed, rad/s
var brake_torque := 0.0 # N·m the caliper is applying this instant
var load_n := 0.0 # vertical load on this wheel, N
var grip := 1.0 # share of the tyre curve available (cornering, surface)
var locked_time := 0.0 # s spent at more than twice the peak slip, for the HUD and the tests


# Slip ratio: (wheel speed - road speed) / road speed. Zero when rolling, -1.0 when the wheel is locked.
static func slip_ratio(omega_rad_s: float, speed_m_s: float, radius: float) -> float:
	if speed_m_s < MIN_SPEED:
		return 0.0 # at a crawl a wheel is not locking, it is stopping
	return clampf((omega_rad_s * radius - speed_m_s) / speed_m_s, -1.0, 1.0)


# Friction coefficient at a given slip: rises to the peak, then decays to the sliding value over about a quarter of a
# slip unit. A locked tyre keeps roughly 70 % of its peak grip, which is why a lock-up costs distance but does not
# simply double it. This is the legacy curve; Pacejka routing lives in tyre_mu() below.
static func mu(longitudinal_slip: float) -> float:
	return _simple_mu(longitudinal_slip)


static func _simple_mu(longitudinal_slip: float) -> float:
	var s := absf(longitudinal_slip)
	var k := s / TYRE_SLIP_PEAK
	if k <= 1.0:
		return TYRE_MU_PEAK * (2.0 * k / (1.0 + k * k))
	return TYRE_MU_LOCKED + (TYRE_MU_PEAK - TYRE_MU_LOCKED) * exp(-(s - TYRE_SLIP_PEAK) / 0.25)


# Feature flag: physics/pacejka_enabled (ProjectSettings). Default ON since 2026-11-20: the ruling set hits both
# acceptance points and the flag-ON regression sweep matched the flag-OFF baseline failure-for-failure (12 pre-existing,
# none tyre-related). Green row: docs/physics-validation.md §5. To roll back without a code revert, set
# physics/pacejka_enabled=false in project.godot - the legacy curve is bit-identical (pacejka_test asserts it).
static func pacejka_enabled() -> bool:
	return bool(ProjectSettings.get_setting("physics/pacejka_enabled", true))


# MF 6.2 pure longitudinal force, N (Pacejka, Tire and Vehicle Dynamics, Eq. 4.E1-4.E9; no camber, no combined slip).
# Signed in kappa. Deviation from the plan sketch: Kx carries Fz (Eq. 4.E9) - without it Bx ~ 1/Fz and the peak sits
# at kappa ~ 114 instead of ~ 0.14. dfz = (Fz - Fz0)/Fz0 with Fz0 = PACEJKA_FZ0_N.
func _pacejka_Fx(kappa: float, Fz: float) -> float:
	if Fz <= 0.0:
		return 0.0
	var c := pacejka_coeffs
	var dfz := (Fz - PACEJKA_FZ0_N) / PACEJKA_FZ0_N
	var Dx: float = (c.PDX1 + c.PDX2 * dfz) * Fz
	var Cx: float = c.PCX1
	var Ex: float = c.PEX1 + c.PEX2 * dfz + c.PEX3 * dfz * dfz + c.PEX4 * signf(kappa)
	var Kx: float = Fz * (c.PKX1 + c.PKX2 * dfz + c.PKX3 * dfz * dfz) # slip stiffness Kx_kappa, Eq. 4.E9
	var Bx: float = Kx / (Cx * Dx + 1e-9)
	var Shx: float = c.PHX1 + c.PHX2 * dfz
	var Svx: float = Fz * (c.PVX1 + c.PVX2 * dfz)
	var u: float = Bx * (kappa + Shx)
	return Dx * sin(Cx * atan(u - Ex * (u - atan(u)))) + Svx


# Friction magnitude at a slip, routed: Pacejka when the flag is on and coefficients exist, legacy curve otherwise.
# Named tyre_mu rather than the plan's mu(kappa): GDScript cannot hold a static and an instance method of one name,
# and static mu(slip) is the legacy API that driven_axle.gd and the existing tests call.
func tyre_mu(kappa: float) -> float:
	if not pacejka_enabled() or pacejka_coeffs.is_empty():
		return _simple_mu(kappa)
	if load_n <= 0.0:
		return 0.0
	return _pacejka_Fx(absf(kappa), load_n) / load_n


# Grip force at the contact patch, N, opposing the direction of travel.
func grip_force() -> float:
	return tyre_mu(slip()) * load_n * grip


# Slip this wheel is running at, from the road speed of its last advance().
func slip() -> float:
	return slip_ratio(omega, _speed, radius_m)


# Puts the wheel back in step with the road, for a spawn or a rebuild.
func resync(speed: float) -> void:
	_speed = speed
	omega = speed / maxf(radius_m, 1e-6)
	locked_time = 0.0


# One physics step.
#   speed   road speed, m/s
#   torque  N·m the brake applies, positive
func advance(dt: float, speed: float, torque: float) -> void:
	_speed = speed
	brake_torque = torque
	# the ground reaction slows the wheel by grip * radius; the brake slows it by its torque
	var ground := tyre_mu(slip()) * load_n * grip * radius_m
	omega = maxf(omega + (ground - torque) / maxf(inertia_kgm2, 1e-6) * dt, 0.0)
	if speed > MIN_SPEED and absf(slip()) > TYRE_SLIP_PEAK * 2.0:
		locked_time += dt


var _speed := 0.0 # road speed the last advance() used, so slip() needs no arguments
