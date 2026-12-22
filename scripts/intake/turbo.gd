class_name Turbo
extends RefCounted

# Turbo and compressor model: the compressor map, shaft speed, the exhaust-driven turbine, the wastegate and the electric
# motor. It works on the intake state held by EngineAir (its compressor_* fields and surge/choke counts), so callers see the
# same fields as before.

const FLOW_AVG_TIME := 0.03 # s: the turbo sees the air flow averaged over a few cylinder events, not each pulse
const START_OMEGA := 100.0 # rad/s: the speed a turbine starts from at rest, about 1000 rpm
const CP_AIR := 1005.0 # J/(kg·K)
const R_AIR := 287.0 # J/(kg·K)
const BASE_SPEED_RPM := 50000.0 # electric motor: constant torque up to here, then constant power
const GEOMETRY_ITERATIONS := 8 # fixed-point passes for the impeller-exit density; fixed so script and native agree


# Compressor from geometry (docs/engine_physics/15_turbo_compressor_research.md, section 6). For shaft speed omega (rad/s) and the
# engine's air flow m_total (kg/s) shared over spec.compressor_count identical turbos, at inlet total state T01, p01:
#   U2 = omega D2 / 2;  exit whirl c_theta2 = sigma (U2 - c_m2 tan(beta2));  Euler work w = U2 c_theta2 (no inlet whirl);
#   PR = (1 + eta w / (cp T01))^(gamma/(gamma-1));  c_m2 = m / (rho2 pi D2 b2), rho2 static at the impeller exit.
# Flow above the inducer's sonic limit is clipped to it and flagged. Returns {pr, work (J/kg), flow (kg/s passed, all turbos), choked}.
static func compressor_geometry(omega: float, m_total: float, spec: EngineSpec, T01: float, p01: float) -> Dictionary:
	var g := EngineAir.GAMMA
	var m := maxf(m_total, 0.0) / float(spec.compressor_count)
	var d2 := spec.compressor_exducer_mm * 0.001
	var u2 := omega * d2 * 0.5
	var a2 := PI * d2 * spec.compressor_exit_blade_height_mm * 0.001
	var tan_b := tan(deg_to_rad(spec.compressor_backsweep_deg))
	var m_max := spec.compressor_inducer_area_mm2 * 1e-6 * p01 * sqrt(g / (R_AIR * T01)) * pow(2.0 / (g + 1.0), (g + 1.0) / (2.0 * (g - 1.0)))
	var choked := m > m_max
	if choked:
		m = m_max
	var cm := 0.0
	var ct := 0.0
	var w := 0.0
	var pr := 1.0
	for i in GEOMETRY_ITERATIONS + 1:
		ct = maxf(spec.compressor_slip_factor * (u2 - cm * tan_b), 0.0)
		w = u2 * ct
		pr = pow(1.0 + spec.compressor_efficiency * w / (CP_AIR * T01), g / (g - 1.0))
		if i == GEOMETRY_ITERATIONS:
			break
		var t02 := T01 + w / CP_AIR
		var t2 := maxf(t02 - (cm * cm + ct * ct) / (2.0 * CP_AIR), 1.0) # the floor only keeps the arithmetic finite
		var rho2 := p01 * pr * pow(t2 / t02, g / (g - 1.0)) / (R_AIR * t2)
		cm = m / (rho2 * a2)
	return {"pr": pr, "work": w, "flow": m * float(spec.compressor_count), "choked": choked}


# Advances the geometry compressor: shaft energy 1/2 I omega^2 changes by (turbine power - compressor power) dt.
static func update_geometry(air: EngineAir, dt: float, spec: EngineSpec, m_dot_engine: float) -> void:
	air.compressor_flow_avg += (m_dot_engine - air.compressor_flow_avg) * (1.0 - exp(-dt / FLOW_AVG_TIME))
	var m_flow: float = air.compressor_flow_avg
	var omega: float = air.compressor_speed_rpm * TAU / 60.0
	var c := compressor_geometry(omega, m_flow, spec, EngineAir.T0, EngineAir.P0)
	var p_comp: float = c["flow"] * c["work"]
	var p_turbine := _exhaust_turbine_power(air, spec, m_flow, c["pr"], spec.compressor_efficiency)
	if spec.compressor_inertia_kgm2 > 0.0:
		var omega2: float = maxf(omega * omega + 2.0 * (p_turbine - p_comp) * dt / spec.compressor_inertia_kgm2, 0.0)
		air.compressor_speed_rpm = sqrt(omega2) * 60.0 / TAU
	# the throttle sits after the compressor: it changes the flow the compressor sees, not the pressure ratio at a given flow and speed
	air.compressor_pr = c["pr"]
	air.compressor_eff = spec.compressor_efficiency
	if c["choked"]:
		air.choke_count += 1


# Exhaust turbine power, capped by the wastegate. Still an estimate (fixed 900 K, stoichiometric exhaust flow, the pipes' pressure at
# the inlet): see docs/engine_physics/14_what_is_still_unverified.md.
static func _exhaust_turbine_power(air: EngineAir, spec: EngineSpec, m_flow: float, target_pr: float, comp_eff: float) -> float:
	var gamma := EngineAir.GAMMA
	var P_turbine := 0.0
	var exh_mass_flow: float = m_flow * (1.0 + 1.0 / 14.7) # approx with fuel at stoich
	var exh_T: float = 900.0 # K, estimated exhaust temp
	var exh_P: float = air.exhaust_pa # the pressure the pipes hold upstream of the turbine, from the sim's exhaust model
	var turbine_pr: float = exh_P / EngineAir.P0
	if turbine_pr > 1.0:
		P_turbine = exh_mass_flow * CP_AIR * exh_T * (1.0 - pow(turbine_pr, -(gamma - 1.0) / gamma)) * spec.turbine_efficiency
	# Wastegate
	if spec.wastegate_type != "none" and target_pr > spec.wastegate_pressure_ratio:
		# the surplus exhaust bypasses the turbine: it keeps only the power that holds the wastegate pressure, so the shaft keeps its speed
		var wg_power: float = m_flow * CP_AIR * EngineAir.T0 * (pow(spec.wastegate_pressure_ratio, (gamma - 1.0) / gamma) - 1.0) / comp_eff
		P_turbine = minf(P_turbine, wg_power)
	return P_turbine


# Advances the compressor map model in air by dt seconds, given the engine's air draw m_dot_engine (kg/s).
static func update_map(air: EngineAir, dt: float, spec: EngineSpec, m_dot_engine: float, throttle: float, engine_running: bool) -> void:
	if air.compressor_map == null:
		return

	# Inlet conditions (pre-compressor)
	var T_in: float = EngineAir.T0
	var P_in: float = EngineAir.P0

	# Corrected flow from engine demand
	air.compressor_flow_avg += (m_dot_engine - air.compressor_flow_avg) * (1.0 - exp(-dt / FLOW_AVG_TIME))
	var m_flow: float = air.compressor_flow_avg
	var corr_flow = air.compressor_map.correct_flow(m_flow, T_in, P_in)

	# Current corrected speed
	var corr_speed = air.compressor_map.correct_speed(air.compressor_speed_rpm, T_in)

	# Map lookup
	var map_res = air.compressor_map.lookup(corr_speed, corr_flow)
	var target_pr: float = map_res.pr
	# the map starts at its lowest speed line; a wheel slower than that makes proportionally less pressure, none at rest
	target_pr = 1.0 + (target_pr - 1.0) * clampf(corr_speed / air.compressor_map.speed_lines[0][0], 0.0, 1.0)
	var comp_eff: float = map_res.eff

	# Compressor power required [W]
	var gamma := EngineAir.GAMMA
	var Cp := CP_AIR
	var T_out_ideal := T_in * pow(target_pr, (gamma - 1.0) / gamma)
	var T_out_actual := T_in + (T_out_ideal - T_in) / comp_eff
	var P_comp := m_flow * Cp * (T_out_actual - T_in)

	# Turbine / motor power available
	var P_turbine: float = 0.0
	if spec.electric_compressor:
		# Electric motor limited by battery & power rating
		var batt_frac: float = air.compressor_charge
		P_turbine = spec.compressor_power_w * batt_frac
		var charging: float = maxf(spec.compressor_charge_w, 0.0) if engine_running else 0.0
		var battery_wh: float = maxf(spec.compressor_battery_wh, 0.1)
		air.compressor_charge = clampf(air.compressor_charge + (charging - P_turbine) * dt / (battery_wh * 3600.0), 0.0, 1.0)
	else:
		P_turbine = _exhaust_turbine_power(air, spec, m_flow, target_pr, comp_eff)

	# Shaft acceleration
	var P_net: float = P_turbine - P_comp
	# Motor torque model: constant torque up to base speed, then constant power
	if spec.compressor_inertia_kgm2 > 0.0:
		if air.compressor_speed_rpm > 0.0:
			# Power = torque * omega, so torque = P / omega
			var omega: float = air.compressor_speed_rpm * TAU / 60.0
			var torque: float = P_net / maxf(omega, 1.0)
			var accel: float = torque / spec.compressor_inertia_kgm2
			air.compressor_speed_rpm += accel * dt * 60.0 / TAU
		elif P_net > 0.0:
			# At zero speed: use stall torque = rated_power / base_omega
			var base_omega: float = BASE_SPEED_RPM * TAU / 60.0
			var stall_torque: float = spec.compressor_power_w / base_omega
			if not spec.electric_compressor:
				# a turbo has no motor: its own spare exhaust power starts it from rest
				stall_torque = P_net / START_OMEGA
			var accel: float = stall_torque / spec.compressor_inertia_kgm2
			air.compressor_speed_rpm += accel * dt * 60.0 / TAU
	air.compressor_speed_rpm = maxf(0.0, air.compressor_speed_rpm)

	# Apply throttle modulation to PR (throttle downstream of compressor)
	air.compressor_pr = 1.0 + (target_pr - 1.0) * throttle
	air.compressor_eff = comp_eff

	# Surge/choke detection
	if air.compressor_map.is_surge(corr_flow, target_pr):
		air.surge_count += 1
		air.compressor_pr *= 0.95 # pressure collapse
	if air.compressor_map.is_choke(corr_flow, target_pr):
		air.choke_count += 1
		# Flow limited, PR naturally limited by choke
