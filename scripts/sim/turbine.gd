class_name Turbine
extends RefCounted

# The turbocharger turbine as an energy balance on the exhaust. At a held boost the turbine must deliver the compressor's power:
#   P_comp = m_exh x eta_t x cp_e x T3 x (1 - PR_t^(-(gamma_e - 1) / gamma_e))
# so the pressure ratio across the turbine, and with it the back-pressure the engine pumps against, follows from the compressor's power per
# kilogram of exhaust, not from a constant (Heywood, Internal Combustion Engine Fundamentals, ch. 12, turbocharger matching; the relation is
# the isentropic expansion work of an ideal gas, to be re-checked against the book before it is relied on for a figure).
#   PR_t = (1 - x)^(-gamma_e / (gamma_e - 1)),  x = P_comp / (m_exh x eta_t x cp_e x T3)
# What this is and is not:
#  - Full exhaust flow through the turbine (no wastegate bypass) and a mechanical efficiency of 1, so it is the pressure ratio of a turbine
#    that has to make all the compressor's power from all the gas. Bypass would lower it; bearing losses would raise it.
#  - Pressure ratio depends on power per kilogram, not on flow, so it does not change with engine speed at a held boost. The turbine's flow
#    capacity (wheel size, A/R) would make it rise with flow; no preset has those, so none is modelled and neither is turbo lag.
#  - eta_t is the preset's turbine_efficiency (a default of 0.7 where a preset gives none).

const X_MAX := 0.5 # numerical guard: a turbine asked for more than half the gas's isentropic enthalpy drop cannot hold the boost; the ratio is not allowed past this


# Pressure ratio across the turbine, >= 1. p_comp_w: compressor power, W; m_exh: exhaust mass flow, kg/s; t3_k: gas temperature at the turbine inlet.
static func pressure_ratio(p_comp_w: float, m_exh_kg_s: float, t3_k: float, eta_t: float) -> float:
	if p_comp_w <= 0.0 or m_exh_kg_s <= 0.0 or eta_t <= 0.0:
		return 1.0
	var cp := GasProperties.cp_burnt(t3_k)
	var gamma := cp / (cp - GasProperties.R)
	var x := clampf(p_comp_w / (m_exh_kg_s * eta_t * cp * t3_k), 0.0, X_MAX)
	return pow(1.0 - x, -gamma / (gamma - 1.0))
