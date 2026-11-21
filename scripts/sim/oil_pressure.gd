extends RefCounted

# shortcut: steady, incompressible oil with linear leakage; add measured transient and
# bearing models when pump, gallery and oil data are available.
static func solve(rpm: float, displacement_m3_rev: float, efficiency: float, viscosity_pa_s: float, reference_viscosity_pa_s: float, gallery_conductance_m3_s_pa: float, relief_pressure_pa: float, relief_conductance_m3_s_pa: float) -> Dictionary:
	if not is_finite(rpm) or not is_finite(displacement_m3_rev) or not is_finite(efficiency) or not is_finite(viscosity_pa_s) or not is_finite(reference_viscosity_pa_s) or not is_finite(gallery_conductance_m3_s_pa) or not is_finite(relief_pressure_pa) or not is_finite(relief_conductance_m3_s_pa):
		return {}
	if rpm < 0.0 or displacement_m3_rev <= 0.0 or efficiency < 0.0 or efficiency > 1.0 or viscosity_pa_s <= 0.0 or reference_viscosity_pa_s <= 0.0 or gallery_conductance_m3_s_pa <= 0.0 or relief_pressure_pa < 0.0 or relief_conductance_m3_s_pa < 0.0:
		return {}
	var delivery := rpm / 60.0 * displacement_m3_rev * efficiency
	var gallery_conductance := gallery_conductance_m3_s_pa * reference_viscosity_pa_s / viscosity_pa_s
	var pressure := delivery / gallery_conductance
	if pressure > relief_pressure_pa:
		pressure = (delivery + relief_conductance_m3_s_pa * relief_pressure_pa) / (gallery_conductance + relief_conductance_m3_s_pa)
	var relief_flow := relief_conductance_m3_s_pa * maxf(pressure - relief_pressure_pa, 0.0)
	return {"pressure_pa": pressure, "pump_flow_m3_s": delivery, "gallery_flow_m3_s": gallery_conductance * pressure, "relief_flow_m3_s": relief_flow}
