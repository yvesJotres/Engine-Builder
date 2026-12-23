class_name IntakeRunnerGas
extends RefCounted

# One intake runner as a one-dimensional unsteady air column (Euler equations, finite volumes, MUSCL-Hancock with a Rusanov flux). The
# bellmouth end is a reservoir at the manifold state (pm, tm); see _bellmouth_flux for that boundary. The valve end is a wall that the
# cylinder draws gas through; the valve flow is evaluated every pipe step from the pressure of the cell next to the valve, so the coupling
# is not frozen over a cylinder step. Wall friction is Blasius, f = 0.3164 Re^-0.25 (Darcy, smooth pipe, Re 4e3 to 1e5). Gas the cylinder
# pushes back (overlap, late closing) enters the valve cell with the cylinder's own temperature. With individual throttles the bellmouth
# reservoir is the throttle body's volume, updated after every pipe step by the caller (feed). The native kernel mirrors this class.

const GAMMA := 1.4
const R := 287.0
const CFL := 0.8
const CELL_M := 0.01 # m, a runner is a few tens of cells
const MU_AIR := 1.8e-5 # Pa s, air near 300 K
const MIN_RE := 2000.0 # below this the Blasius law is not valid; the friction factor holds at its value there

var length_m := 0.1
var area_m2 := 6.6e-4
var _n := 1
var _dx := CELL_M
var _diam := 0.03
var _rho := PackedFloat64Array()
var _ru := PackedFloat64Array()
var _re := PackedFloat64Array()
var _flux_m := PackedFloat64Array()
var _flux_u := PackedFloat64Array()
var _flux_e := PackedFloat64Array()
# each cell's density, speed and pressure, and the values at its bellmouth-side and valve-side faces half a step ahead
var _w_rho := PackedFloat64Array()
var _w_u := PackedFloat64Array()
var _w_p := PackedFloat64Array()
var _lo_rho := PackedFloat64Array()
var _lo_u := PackedFloat64Array()
var _lo_p := PackedFloat64Array()
var _hi_rho := PackedFloat64Array()
var _hi_u := PackedFloat64Array()
var _hi_p := PackedFloat64Array()
var _ready := false
var inflow_kg_s := 0.0 # mass flow through the bellmouth, positive toward the valve, at the end of the last advance
var bellmouth_kg := 0.0 # mass that has entered through the bellmouth since reset, kg
var drawn_kg := 0.0 # mass the valve has taken since reset, kg
var taken_in_kg := 0.0 # gas that went into the cylinder during the last advance (backflow not subtracted), kg
var taken_in_kg_k := 0.0 # the same, each part weighted by the temperature it left the pipe with, kg K
var _rise := 0.0 # Pa the cylinder pressure has risen during the current advance


func _init(length: float, area: float, cell_m: float = CELL_M) -> void:
	length_m = maxf(length, 1.0e-3)
	area_m2 = maxf(area, 1.0e-6)
	_n = maxi(2, roundi(length_m / cell_m))
	_dx = length_m / float(_n)
	_diam = sqrt(4.0 * area_m2 / PI)
	_rho.resize(_n)
	_ru.resize(_n)
	_re.resize(_n)
	_flux_m.resize(_n + 1)
	_flux_u.resize(_n + 1)
	_flux_e.resize(_n + 1)
	_w_rho.resize(_n)
	_w_u.resize(_n)
	_w_p.resize(_n)
	_lo_rho.resize(_n)
	_lo_u.resize(_n)
	_lo_p.resize(_n)
	_hi_rho.resize(_n)
	_hi_u.resize(_n)
	_hi_p.resize(_n)


func reset(p: float, t: float) -> void:
	var rho0 := p / (R * t)
	for i in _n:
		_rho[i] = rho0
		_ru[i] = 0.0
		_re[i] = p / (GAMMA - 1.0)
	inflow_kg_s = 0.0
	bellmouth_kg = 0.0
	drawn_kg = 0.0
	_ready = true


func is_ready() -> bool:
	return _ready


func cell_count() -> int:
	return _n


# Static pressure in the cell next to the valve, Pa.
func valve_pressure() -> float:
	return _pressure(_n - 1)


func valve_temperature() -> float:
	return _pressure(_n - 1) / (maxf(_rho[_n - 1], 1.0e-6) * R)


# Mass in the pipe, kg.
func air_mass() -> float:
	var total := 0.0
	for i in _n:
		total += _rho[i]
	return total * area_m2 * _dx


# Advances the pipe by dt seconds. The valve takes (valve.call(p_port, t_port, rise)) kg/s from the last cell, positive out of the
# pipe into the cylinder; rise is how far the cylinder pressure has moved since this call began, v_cyl its volume (INF: fixed pressure). Returns the mass the valve took in this time, kg (negative when the cylinder pushed gas back).
# t_back: temperature of the gas the cylinder pushes back, K (0: the pipe's own). feed(h, inflow_kg_s) -> the reservoir pressure after a step of h
# seconds in which the pipe took inflow_kg_s from it; without one the reservoir is fixed at p_res.
func advance(dt: float, p_res: float, t_res: float, valve: Callable, t_back := 0.0, feed := Callable(), v_cyl := INF) -> float:
	if not _ready:
		reset(p_res, t_res)
	taken_in_kg = 0.0
	taken_in_kg_k = 0.0
	_rise = 0.0
	var taken := 0.0
	var left := dt
	var guard := 0
	while left > 1.0e-12 and guard < 4000:
		guard += 1
		var h := minf(_cfl_dt(), left)
		taken += _step(h, p_res, t_res, valve, t_back, v_cyl)
		if feed.is_valid():
			p_res = feed.call(h, inflow_kg_s)
		left -= h
	return taken


# van Leer's limiter: the harmonic mean of the two one-sided differences, zero at an extremum.
static func _limited(a: float, b: float) -> float:
	return 2.0 * a * b / (a + b) if a * b > 0.0 else 0.0


func _cfl_dt() -> float:
	var fastest := 1.0
	for i in _n:
		var rho := maxf(_rho[i], 1.0e-6)
		var u := _ru[i] / rho
		var p := _pressure(i)
		fastest = maxf(fastest, absf(u) + sqrt(GAMMA * p / rho))
	return CFL * _dx / fastest


# The mass the valve passes in dt, solved for the pressures it leaves behind: taking dm drops the end cell and raises the cylinder by
# gamma R T dm / V each. Evaluated at the starting pressures instead, the small volumes on both sides overshoot and the flow reverses
# every substep, pumping the cylinder's heat away.
func _valve_mass(valve: Callable, p_port: float, t_port: float, t_back: float, v_cyl: float, dt: float) -> float:
	var hi: float = valve.call(p_port, t_port, _rise) * dt
	if hi == 0.0:
		return 0.0
	var t_gas := t_port if hi > 0.0 or t_back <= 0.0 else t_back
	var k_pipe := GAMMA * R * t_gas / (area_m2 * _dx)
	var k_cyl := GAMMA * R * t_gas / v_cyl
	var tolerance := 0.01 * absf(hi)
	var lo := 0.0
	var f_lo := hi
	var f_hi: float = valve.call(maxf(p_port - k_pipe * hi, 200.0), t_port, _rise + k_cyl * hi) * dt - hi
	var x := hi
	for i in 8: # regula falsi (Illinois) on a bracket: f(0) and f(hi) have opposite signs
		if absf(f_hi) <= tolerance:
			break
		x = hi - f_hi * (hi - lo) / (f_hi - f_lo)
		var f: float = valve.call(maxf(p_port - k_pipe * x, 200.0), t_port, _rise + k_cyl * x) * dt - x
		if (f > 0.0) == (f_hi > 0.0):
			f_lo *= 0.5
		else:
			lo = hi
			f_lo = f_hi
		hi = x
		f_hi = f
	return x


func _step(dt: float, p_res: float, t_res: float, valve: Callable, t_back: float, v_cyl: float) -> float:
	# Second order in space and time, MUSCL-Hancock (van Leer 1984; Toro, "Riemann Solvers and Numerical Methods for Fluid Dynamics",
	# ch. 14): a van Leer limited slope of density, speed and pressure through each cell, both faces taken half a step ahead, then a
	# Rusanov flux between the two sides of each interior face. A first-order flux damps the pressure wave that fills the cylinder.
	for i in _n:
		var rho := maxf(_rho[i], 1.0e-6)
		_w_rho[i] = rho
		_w_u[i] = _ru[i] / rho
		_w_p[i] = _pressure(i)
	var half := 0.5 * dt / _dx
	for i in _n:
		var rho := _w_rho[i]
		var u := _w_u[i]
		var p := _w_p[i]
		var d_rho := 0.0 # the two end cells stay flat
		var d_u := 0.0
		var d_p := 0.0
		if i > 0 and i < _n - 1:
			d_rho = _limited(rho - _w_rho[i - 1], _w_rho[i + 1] - rho)
			d_u = _limited(u - _w_u[i - 1], _w_u[i + 1] - u)
			d_p = _limited(p - _w_p[i - 1], _w_p[i + 1] - p)
		var rho_h := rho - half * (u * d_rho + rho * d_u)
		var u_h := u - half * (u * d_u + d_p / rho)
		var p_h := p - half * (u * d_p + GAMMA * p * d_u)
		_lo_rho[i] = maxf(rho_h - 0.5 * d_rho, 0.02)
		_lo_u[i] = u_h - 0.5 * d_u
		_lo_p[i] = maxf(p_h - 0.5 * d_p, 200.0)
		_hi_rho[i] = maxf(rho_h + 0.5 * d_rho, 0.02)
		_hi_u[i] = u_h + 0.5 * d_u
		_hi_p[i] = maxf(p_h + 0.5 * d_p, 200.0)
	for f in range(1, _n):
		var l := f - 1
		var rho_l := _hi_rho[l]
		var rho_r := _lo_rho[f]
		var u_l := _hi_u[l]
		var u_r := _lo_u[f]
		var p_l := _hi_p[l]
		var p_r := _lo_p[f]
		var e_l := p_l / (GAMMA - 1.0) + 0.5 * rho_l * u_l * u_l
		var e_r := p_r / (GAMMA - 1.0) + 0.5 * rho_r * u_r * u_r
		var s := maxf(absf(u_l) + sqrt(GAMMA * p_l / rho_l), absf(u_r) + sqrt(GAMMA * p_r / rho_r))
		_flux_m[f] = 0.5 * (rho_l * u_l + rho_r * u_r) - 0.5 * s * (rho_r - rho_l)
		_flux_u[f] = 0.5 * (rho_l * u_l * u_l + p_l + rho_r * u_r * u_r + p_r) - 0.5 * s * (rho_r * u_r - rho_l * u_l)
		_flux_e[f] = 0.5 * (u_l * (e_l + p_l) + u_r * (e_r + p_r)) - 0.5 * s * (e_r - e_l)
	_bellmouth_flux(p_res, t_res)
	# the valve end is a wall: only the pressure carries momentum
	_flux_m[_n] = 0.0
	_flux_u[_n] = _pressure(_n - 1)
	_flux_e[_n] = 0.0
	var k := dt / _dx
	for i in _n:
		_rho[i] += k * (_flux_m[i] - _flux_m[i + 1])
		_ru[i] += k * (_flux_u[i] - _flux_u[i + 1])
		_re[i] += k * (_flux_e[i] - _flux_e[i + 1])
	inflow_kg_s = _flux_m[0] * area_m2
	bellmouth_kg += inflow_kg_s * dt
	# the valve takes gas from the last cell, evaluated at the pressure the cell has now
	var last := _n - 1
	var cell_vol := area_m2 * _dx
	var p_port := _pressure(last)
	var t_port := p_port / (maxf(_rho[last], 1.0e-6) * R)
	# a valve draws from the stagnation state: the gas arriving at speed is brought to rest against it (section 6.1)
	var ram := 1.0 + (GAMMA - 1.0) * 0.5 * pow(maxf(_ru[last] / maxf(_rho[last], 1.0e-6), 0.0), 2.0) / (GAMMA * R * t_port)
	var dm := _valve_mass(valve, p_port * pow(ram, GAMMA / (GAMMA - 1.0)), t_port * ram, t_back, v_cyl, dt)
	dm = clampf(dm, -0.5 * _rho[last] * cell_vol, 0.5 * _rho[last] * cell_vol) # never empties or doubles the cell in one step
	var rho_c := maxf(_rho[last], 1.0e-6)
	var u_c := _ru[last] / rho_c
	var h_c := (_re[last] + p_port) / rho_c
	if dm >= 0.0:
		_rho[last] -= dm / cell_vol
		_ru[last] -= dm * u_c / cell_vol
		_re[last] -= dm * h_c / cell_vol
	else:
		# gas pushed back from the cylinder enters with its own enthalpy cp T, so it takes the room hot gas takes
		_rho[last] -= dm / cell_vol
		_re[last] -= dm * (GAMMA * R / (GAMMA - 1.0)) * (t_back if t_back > 0.0 else t_port) / cell_vol
	drawn_kg += dm
	_rise += GAMMA * R * (t_port if dm >= 0.0 or t_back <= 0.0 else t_back) * dm / v_cyl
	if dm > 0.0:
		taken_in_kg += dm
		taken_in_kg_k += dm * t_port
	# wall friction on the momentum (the dissipated kinetic energy stays in the gas as heat, so the energy is left alone)
	for i in _n:
		var rho := maxf(_rho[i], 1.0e-6)
		var u := _ru[i] / rho
		var re_num := maxf(rho * absf(u) * _diam / MU_AIR, MIN_RE)
		var fd := 0.3164 / sqrt(sqrt(re_num)) # Blasius, Re^-1/4
		var damp := 1.0 + fd / (2.0 * _diam) * absf(u) * dt
		_ru[i] = rho * u / damp
	for i in _n:
		_rho[i] = maxf(_rho[i], 0.02)
	return dm


# Flux through the bellmouth face (Blair ch. 2; Toro 6.3). The pressures set the direction. Air coming in is isentropic from the reservoir,
# so it carries the reservoir's temperature, and it meets the pipe along the acoustic characteristic p - rho c u = const, which holds
# whatever the temperature of the gas already inside. Gas going out keeps the pipe's own entropy against the reservoir's static pressure.
func _bellmouth_flux(p_res: float, t_res: float) -> void:
	var rho0 := maxf(_rho[0], 1.0e-6)
	var u0 := _ru[0] / rho0
	var p0 := _pressure(0)
	var c0 := sqrt(GAMMA * p0 / rho0)
	var z := rho0 * c0
	var kk := (GAMMA - 1.0) / 2.0
	var u_b := 0.0
	var p_b := 0.0
	var rho_b := 0.0
	if p_res - p0 + z * u0 > 0.0:
		# inflow: solve p_res (1 - kk u^2/a^2)^3.5 = p0 + z (u - u0) for u, by Newton from rest, sonic at most
		var a2 := GAMMA * R * t_res
		var u_max := sqrt(a2 / (0.5 * (GAMMA + 1.0)))
		for _i in 4:
			var x := 1.0 - kk * u_b * u_b / a2
			var px := p_res * x * x * x * sqrt(x)
			u_b = clampf(u_b - (px - p0 - z * (u_b - u0)) / (-px * GAMMA * u_b / (a2 * x) - z), 0.0, u_max)
		var t_ratio := 1.0 - kk * u_b * u_b / a2
		p_b = p_res * t_ratio * t_ratio * t_ratio * sqrt(t_ratio)
		rho_b = p_b / (R * t_res * t_ratio)
	else:
		var c_b := c0 * pow(p_res / p0, (GAMMA - 1.0) / (2.0 * GAMMA))
		u_b = minf(u0 + (c_b - c0) / kk, 0.0)
		p_b = p_res
		rho_b = GAMMA * p_b / (c_b * c_b)
	var e_b := p_b / (GAMMA - 1.0) + 0.5 * rho_b * u_b * u_b
	_flux_m[0] = rho_b * u_b
	_flux_u[0] = rho_b * u_b * u_b + p_b
	_flux_e[0] = u_b * (e_b + p_b)


func _pressure(i: int) -> float:
	var rho := maxf(_rho[i], 1.0e-6)
	var u := _ru[i] / rho
	return maxf((GAMMA - 1.0) * (_re[i] - 0.5 * rho * u * u), 200.0)
