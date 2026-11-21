class_name IntakeRunnerGas
extends RefCounted

# One intake runner as a one-dimensional unsteady air column (Euler equations, finite volumes, Rusanov flux, the same scheme as
# ExhaustGas but with its own cell size and gas constants). The bellmouth end is a reservoir at the manifold state (pm, tm): air
# enters at that stagnation state, air leaving the runner meets that static pressure, and both are matched to the pipe by the
# Riemann invariant that travels out of the pipe (Blair, "Design and Simulation of Four-Stroke Engines", ch. 2 boundary treatment;
# the invariant u -/+ 2c/(gamma-1) is constant along its characteristic). The valve end is a wall that the cylinder draws gas
# through; the valve flow is evaluated every pipe step from the pressure of the cell next to the valve, so the coupling is not
# frozen over a cylinder step. Wall friction is Blasius, f = 0.3164 Re^-0.25 (Darcy, smooth pipe, Re 4e3 to 1e5).
# Prototype status: GDScript only, off unless Cylinder.intake_wave is set. Not yet in the native kernel.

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
var _ready := false
var inflow_kg_s := 0.0 # mass flow through the bellmouth, positive toward the valve, at the end of the last advance
var bellmouth_kg := 0.0 # mass that has entered through the bellmouth since reset, kg
var drawn_kg := 0.0 # mass the valve has taken since reset, kg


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


# Advances the pipe by dt seconds. The valve takes (valve.call(p_port, t_port)) kg/s from the last cell, positive out of the pipe
# into the cylinder. Returns the mass the valve took in this time, kg (negative when the cylinder pushed gas back).
func advance(dt: float, p_res: float, t_res: float, valve: Callable) -> float:
	if not _ready:
		reset(p_res, t_res)
	var taken := 0.0
	var left := dt
	var guard := 0
	while left > 1.0e-12 and guard < 4000:
		guard += 1
		var h := minf(_cfl_dt(), left)
		taken += _step(h, p_res, t_res, valve)
		left -= h
	return taken


func _cfl_dt() -> float:
	var fastest := 1.0
	for i in _n:
		var rho := maxf(_rho[i], 1.0e-6)
		var u := _ru[i] / rho
		var p := _pressure(i)
		fastest = maxf(fastest, absf(u) + sqrt(GAMMA * p / rho))
	return CFL * _dx / fastest


func _step(dt: float, p_res: float, t_res: float, valve: Callable) -> float:
	# interior faces: Rusanov (local Lax-Friedrichs)
	for f in range(1, _n):
		var l := f - 1
		var r := f
		var rho_l := maxf(_rho[l], 1.0e-6)
		var rho_r := maxf(_rho[r], 1.0e-6)
		var u_l := _ru[l] / rho_l
		var u_r := _ru[r] / rho_r
		var p_l := _pressure(l)
		var p_r := _pressure(r)
		var e_l := _re[l]
		var e_r := _re[r]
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
	var mdot: float = valve.call(p_port, t_port)
	var dm := mdot * dt
	dm = minf(dm, 0.5 * _rho[last] * cell_vol) # never empties the cell in one step
	var rho_c := maxf(_rho[last], 1.0e-6)
	var u_c := _ru[last] / rho_c
	var h_c := (_re[last] + p_port) / rho_c
	if dm >= 0.0:
		_rho[last] -= dm / cell_vol
		_ru[last] -= dm * u_c / cell_vol
		_re[last] -= dm * h_c / cell_vol
	else:
		# gas pushed back from the cylinder enters with its own enthalpy cp T; the cylinder state is not known here, so the
		# pipe's own temperature is used (backflow is a small share of the mass and the cylinder gas is hotter: an underestimate)
		_rho[last] -= dm / cell_vol
		_re[last] -= dm * (GAMMA * R / (GAMMA - 1.0)) * t_port / cell_vol
	drawn_kg += dm
	# wall friction on the momentum (the dissipated kinetic energy stays in the gas as heat, so the energy is left alone)
	for i in _n:
		var rho := maxf(_rho[i], 1.0e-6)
		var u := _ru[i] / rho
		var re_num := maxf(rho * absf(u) * _diam / MU_AIR, MIN_RE)
		var fd := 0.3164 * pow(re_num, -0.25)
		var damp := 1.0 + fd / (2.0 * _diam) * absf(u) * dt
		_ru[i] = rho * u / damp
	for i in _n:
		_rho[i] = maxf(_rho[i], 0.02)
	return dm


# Flux through the bellmouth face from the reservoir state and the first cell (Riemann-invariant boundary).
func _bellmouth_flux(p_res: float, t_res: float) -> void:
	var rho0 := maxf(_rho[0], 1.0e-6)
	var u0 := _ru[0] / rho0
	var p0 := _pressure(0)
	var c0 := sqrt(GAMMA * p0 / rho0)
	var c_res := sqrt(GAMMA * R * t_res)
	var kk := (GAMMA - 1.0) / 2.0
	var u_b := u0
	var p_b := p0
	var rho_b := rho0
	var ok := false
	if u0 >= 0.0:
		# inflow: stagnation reservoir plus the invariant u - c/kk from the pipe
		var j := u0 - c0 / kk
		var qa := kk * kk + kk
		var qb := -2.0 * kk * kk * j
		var qc := kk * kk * j * j - c_res * c_res
		var disc := qb * qb - 4.0 * qa * qc
		if disc >= 0.0:
			u_b = (-qb + sqrt(disc)) / (2.0 * qa)
			var c_b := kk * (u_b - j)
			if u_b >= 0.0 and c_b > 0.0 and c_b <= c_res:
				p_b = p_res * pow(c_b / c_res, 2.0 * GAMMA / (GAMMA - 1.0))
				rho_b = GAMMA * p_b / (c_b * c_b)
				ok = true
	if not ok and u0 < 0.0:
		# outflow: the reservoir fixes the static pressure, the pipe's entropy and invariant set the rest
		var c_b2 := c0 * pow(p_res / p0, (GAMMA - 1.0) / (2.0 * GAMMA))
		u_b = u0 + (c_b2 - c0) / kk
		p_b = p_res
		rho_b = GAMMA * p_b / (c_b2 * c_b2)
		ok = true
	if not ok:
		u_b = u0
		p_b = p0
		rho_b = rho0
	var e_b := p_b / (GAMMA - 1.0) + 0.5 * rho_b * u_b * u_b
	_flux_m[0] = rho_b * u_b
	_flux_u[0] = rho_b * u_b * u_b + p_b
	_flux_e[0] = u_b * (e_b + p_b)


func _pressure(i: int) -> float:
	var rho := maxf(_rho[i], 1.0e-6)
	var u := _ru[i] / rho
	return maxf((GAMMA - 1.0) * (_re[i] - 0.5 * rho * u * u), 200.0)
