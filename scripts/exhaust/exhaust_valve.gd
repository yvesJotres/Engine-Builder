class_name ExhaustValve
extends RefCounted

# SC82 Fireblade end-can butterfly (t_09aa4923 gap G2). ESTIMATE schedule - the factory map is not
# published; every number below is derived from a documented operating point or a physical relation,
# never from the measured dyno curve.
#
# Existence and qualitative behaviour (sources, not curve):
#  - Honda patent JP7644841B2: a stopper holds the exhaust control valve FULLY CLOSED against its
#    spring at low rpm / low load; an ECU-driven actuator releases it at high rpm / high load.
#  - Honda 2019-10-16 SC82 press release: the Ti end-can carries an exhaust valve "optimised for
#    both low-rpm torque and high-rpm power" (brief E10/E12).
# Schedule anchors:
#  - 7250 rpm = the SC82 JDM proximity-noise test point (TSR/JMCA certification listings: 102 dB
#    at 7250 rpm, 20YM and 22YM). The test runs no-load, and the patent's stopper holds the valve
#    closed there, so the no-load branch stays closed through 7250 rpm.
#  - ~4830 rpm under load: an SC82 owner observed the stock valve open in 4th gear at 88 km/h
#    (yamamotosinya.livedoor.blog 2021-05-12); 88 km/h on a 200/55-17 tyre through 1.630 primary,
#    1.478 fourth and 2.500 final = 4830 rpm. High-load branch therefore opens at 4500 rpm +-500.
#  - Closed effective area: continuity at the opening threshold. The closed (damped) path must
#    pass the engine's 7250 rpm WOT mass flow; its mean pressure drop is assumed 20 kPa, the
#    stock-can restriction class (+-10 kPa -> area +-25%). VE 0.90 and 313 K intake are the
#    rated-point breathing assumptions, 1000 K the mean exhaust gas temperature at the valve.
#
# Scope: MEAN backpressure path only - a series restriction added to Backpressure.mean_gauge_pa,
# charged as pumping work (dp * Vd / 4pi). The wave / residual-trapping torque mechanism the
# patent describes needs the 1D solver, which is unvalidated (docs/physics-validation.md) and off
# on the dyno gate; that limitation is recorded in reports/fireblade_calibration/README.md.

const P0 := 101325.0
const R_AIR := 287.0
const OPEN_RPM := 7250.0 # JDM proximity-noise test point; no-load branch opens above it
const OPEN_RPM_LOAD := 4500.0 # high-load branch, from the 4th-gear 88 km/h observation (4830 rpm) +-500
const BLEND_RPM := 150.0 # smooth +-150 rpm transition, no torque step
const NOLOAD_THROTTLE := 0.05 # below 5% throttle: idle, decel and the no-load noise test -> stopper closed (patent)
const LOAD_GATE_WIDTH := 0.10 # 5..15% throttle blend out of the no-load branch
const HIGH_LOAD_FROM := 0.40 # high-load branch blends in over 40..60% throttle
const HIGH_LOAD_WIDTH := 0.20
const CLOSED_DP_PA := 20000.0 # ESTIMATE: assumed mean drop across the closed path at threshold flow, +-10 kPa
const CD := 0.7 # sharp-edged orifice discharge coefficient (standard)
const VE_THRESHOLD := 0.90 # rated-point volumetric efficiency assumption
const T_IN_K := 313.0 # 40 C intake air
const T_EX_K := 1000.0 # mean exhaust gas temperature at the valve, K
const COLLECTOR_SCALE := 1.25 # ExhaustLayout: collector radius = primary radius * (0.2/0.16)
const COLLECTOR_MIN := 0.10 # scene units, ExhaustLayout clamp
const COLLECTOR_MAX := 0.32
const SCENE_TO_M := 0.1


# Fraction open, 0..1. Two documented branches (no-load 7250 rpm, high-load 4500 rpm), each a
# smooth rpm blend; below 5% throttle the patent's stopper holds it closed at every rpm.
static func open_fraction(rpm: float, throttle: float) -> float:
	var load_gate := clampf((throttle - NOLOAD_THROTTLE) / LOAD_GATE_WIDTH, 0.0, 1.0)
	if load_gate <= 0.0:
		return 0.0
	var hi := clampf((rpm - (OPEN_RPM - BLEND_RPM)) / (2.0 * BLEND_RPM), 0.0, 1.0)
	var high_load := clampf((throttle - HIGH_LOAD_FROM) / HIGH_LOAD_WIDTH, 0.0, 1.0)
	var lo := clampf((rpm - (OPEN_RPM_LOAD - BLEND_RPM)) / (2.0 * BLEND_RPM), 0.0, 1.0)
	return load_gate * maxf(hi, high_load * lo)


# Mean mass flow at the opening threshold (7250 rpm, WOT): VE * rho_in * Vd * rpm / 120.
static func threshold_mdot(spec: EngineSpec) -> float:
	var vd := spec.displacement_cc * 1.0e-6
	var rho_in := P0 / (R_AIR * T_IN_K)
	return VE_THRESHOLD * rho_in * vd * OPEN_RPM / 120.0


# Can inlet area = collector cross-section, the same scaling ExhaustLayout uses. The butterfly
# sits at the end-can inlet (press), so fully open it adds no restriction over the can itself.
static func can_inlet_area_m2(spec: EngineSpec) -> float:
	var r_primary := 0.16
	if spec.header_primary_mm > 0.0:
		r_primary = spec.header_primary_mm * 0.005
	var r_col := clampf(r_primary * COLLECTOR_SCALE, COLLECTOR_MIN, COLLECTOR_MAX) * SCENE_TO_M
	return PI * r_col * r_col


# Closed-path effective area from continuity at the threshold: the added drop
# mdot^2/(2*rho*Cd^2) * (1/Ac^2 - 1/Ao^2) equals CLOSED_DP_PA at threshold flow and T_EX_K.
static func closed_area_m2(spec: EngineSpec) -> float:
	var a_open := can_inlet_area_m2(spec)
	var mdot := threshold_mdot(spec)
	var rho_ex := P0 / (R_AIR * T_EX_K)
	var inv_ac2 := CLOSED_DP_PA * 2.0 * rho_ex * CD * CD / (mdot * mdot) + 1.0 / (a_open * a_open)
	return 1.0 / sqrt(inv_ac2)


# Added mean gauge pressure, Pa, in series with the layout loss. Zero when the flag is off, when
# fully open, or with no flow. Areas blend linearly with open fraction; the open-state loss is
# subtracted so a fully open butterfly adds nothing (the can loss is already in the layout).
static func delta_p_pa(spec: EngineSpec, rpm: float, throttle: float, mean_mdot: float, gas_temp_k: float) -> float:
	if not spec.exhaust_valve or mean_mdot <= 0.0:
		return 0.0
	var open := open_fraction(rpm, throttle)
	if open >= 1.0:
		return 0.0
	var a_open := can_inlet_area_m2(spec)
	var a_eff := lerpf(closed_area_m2(spec), a_open, open)
	var rho := P0 / (R_AIR * maxf(gas_temp_k, 200.0))
	var k := mean_mdot * mean_mdot / (2.0 * rho * CD * CD)
	return k * (1.0 / (a_eff * a_eff) - 1.0 / (a_open * a_open))
