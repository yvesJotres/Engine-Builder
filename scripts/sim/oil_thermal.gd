extends RefCounted

# Lumped oil heat balance: C dT/dt = P - G (T - T_ambient).
# P is the friction power. The shear work of bearings, rings and valve gear is dissipated in the oil film and the metal it wets, and the oil carries it
# to the sump and cooler (Heywood 1988, ch. 12: friction work ends up as heat in the oil and coolant). C is the heat capacity of the oil and the metal
# that follows it (J/K), G the conductance from the oil to the air (W/K). Both belong to the engine being modelled and are supplied by the spec.
# P is constant over a step, so the step is exact: T relaxes to T_ambient + P/G with time constant C/G.

# One step. Temperatures in degrees C, power in W, capacity in J/K, conductance in W/K, time in s.
static func step(oil_c: float, power_w: float, capacity_j_k: float, conductance_w_k: float, ambient_c: float, dt: float) -> float:
	assert(capacity_j_k > 0.0 and conductance_w_k >= 0.0 and dt >= 0.0)
	if conductance_w_k <= 0.0:
		return oil_c + power_w * dt / capacity_j_k
	var settled := ambient_c + power_w / conductance_w_k
	return settled + (oil_c - settled) * exp(-conductance_w_k * dt / capacity_j_k)
