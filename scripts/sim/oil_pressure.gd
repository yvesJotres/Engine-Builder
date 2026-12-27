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


# Dynamic viscosity of a 10W-40 against temperature: the Walther law (ASTM D341) through the two points on the Mobil 1
# Racing 4T 10W-40 data sheet (85.9 mm2/s at 40 C, 13.4 at 100 C; density 0.849 at 15 C). A stand-in oil, not Yamalube.
# shortcut: density held at its 15 C value, about 6 % high at 100 C; add the thermal expansion when pressure goes live.
static func viscosity_pa_s(oil_c: float) -> float:
	var log_log := func(cst: float) -> float: return log(log(cst + 0.7) / log(10.0)) / log(10.0)
	var at40: float = log_log.call(85.9)
	var slope: float = (at40 - log_log.call(13.4)) / (log(373.15) - log(313.15)) * log(10.0)
	var cst := pow(10.0, pow(10.0, at40 - slope * (log(oil_c + 273.15) - log(313.15)) / log(10.0))) - 0.7
	return cst * 1.0e-6 * 849.0
