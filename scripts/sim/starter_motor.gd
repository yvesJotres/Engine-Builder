extends RefCounted

# Speeds, inertia and torque are referred to the crank. The one-way
# clutch transmits a positive impulse only, even on a compression rebound.
# The contact delay and unloaded run-up are estimates from the first
# click and rising commutation band in the short stock recording.
const CONTACT_S := 0.025
const RUN_UP_S := 0.045
const COAST_S := 0.090

var omega := 0.0
var contact := false
var load_fraction := 0.0
var impact := 0.0 # peak hold for clutch impulses shorter than one game frame
var _held_s := 0.0
var _cut := false


func active() -> bool:
	return omega > 0.0 or _held_s > 0.0 or _cut or impact > 0.0


func reset() -> void:
	omega = 0.0
	load_fraction = 0.0
	impact = 0.0
	contact = false
	_held_s = 0.0
	_cut = false


# Returns starter torque only. The caller applies crank load separately.
func step(dt: float, button: bool, running: bool, crank: float, crank_j: float,
		net: float, stall_nm: float, free_rpm: float, idle_rpm: float) -> float:
	if dt <= 0.0 or stall_nm <= 0.0 or crank_j <= 0.0:
		return 0.0
	if not button or not running:
		_cut = false
	elif crank >= maxf(free_rpm, idle_rpm) * TAU / 60.0:
		_cut = true
	_held_s = _held_s + dt if button and not _cut else 0.0
	contact = _held_s >= CONTACT_S
	load_fraction = 0.0
	impact *= exp(-dt / 0.013)
	if impact < 0.0001:
		impact = 0.0
	if not contact and omega == 0.0:
		return 0.0

	# Linear DC torque-speed line. J = stall torque * mechanical time
	# constant / free speed. Integrate the unloaded rotor analytically.
	var free := maxf(free_rpm, 1.0) * TAU / 60.0
	var rotor_j := stall_nm * RUN_UP_S / free
	if contact:
		omega += (free - omega) * (1.0 - exp(-dt / RUN_UP_S))
	else:
		omega *= exp(-dt / COAST_S)
		if omega < 0.01:
			omega = 0.0
	var next_crank := crank + net * dt / crank_j
	if omega <= next_crank or omega == 0.0:
		return 0.0
	# Share angular momentum when the rollers lock. At a dead stop the
	# rotor can give up its remaining momentum but cannot reverse.
	var coupled := maxf(0.0, (crank_j * next_crank + rotor_j * omega) / (crank_j + rotor_j))
	var torque := (omega - coupled) * rotor_j / dt
	omega = coupled
	load_fraction = clampf(torque / stall_nm, 0.0, 1.0)
	impact = maxf(impact, load_fraction)
	return torque
