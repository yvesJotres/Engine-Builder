extends RefCounted

# Radiator and oil-cooler heat rejection from the core's size and the air through it (effectiveness-NTU). Sources and estimates: docs/thermal_references.md.
# Louvred-fin air side: Chang & Wang (1997), Int. J. Heat Mass Transfer 40(3). Crossflow, both streams unmixed.

# Fin geometry of a motorcycle core, mm and degrees. ESTIMATE, except the tube pitch (drawn from photos, cooling_r1m.gd).
const TUBE_PITCH := 6.9
const TUBE_THICK := 1.5
const FIN_PITCH := 1.5
const FIN_THICK := 0.1
const LOUVRE_PITCH := 1.0
const LOUVRE_ANGLE := 28.0
const FIN_K := 160.0 # W/(m K), brazing-sheet aluminium

# Piston rings and skirt make about half the rubbing friction (Heywood 1988, ch. 13); that heat crosses the liner to the coolant, not the oil.
const PISTON_FRICTION_SHARE := 0.5

const AIR_RHO := 1.18 # kg/m3 near 27 C
const AIR_MU := 1.85e-5 # Pa s
const AIR_CP := 1006.0
const AIR_PR := 0.71

const FACE_SHARE := 0.3 # ESTIMATE: speed through the core over speed of the air meeting the bike
const FAN_FACE_MS := 2.5 # ESTIMATE: speed through the core from the electric fan alone
const STILL_FACE_MS := 0.3 # ESTIMATE: natural draught
const CELL_FAN_MS := 10.0 # ESTIMATE: the dyno cell's fan at the bike


static func face_speed(air_ms: float, fan_on: bool) -> float:
	return maxf(air_ms * FACE_SHARE, FAN_FACE_MS if fan_on else STILL_FACE_MS)


# Air-side conductance h*A*eta (W/K) of a core [width, height, depth] in mm at a face speed in m/s.
static func air_ua(core_mm: Array, face_ms: float) -> float:
	var w := float(core_mm[0]) * 0.001
	var h_core := float(core_mm[1]) * 0.001
	var d := float(core_mm[2]) * 0.001
	var fin_h := (TUBE_PITCH - TUBE_THICK) * 0.001
	var tubes := h_core / (TUBE_PITCH * 0.001)
	var area := tubes * (w / (FIN_PITCH * 0.001)) * 2.0 * fin_h * d + tubes * 2.0 * d * w
	var open := (fin_h / (TUBE_PITCH * 0.001)) * (1.0 - FIN_THICK / FIN_PITCH)
	var mass_flux := AIR_RHO * face_ms / open
	var re := mass_flux * LOUVRE_PITCH * 0.001 / AIR_MU
	var fin_h_mm := TUBE_PITCH - TUBE_THICK
	var j := pow(re, -0.49) * pow(LOUVRE_ANGLE / 90.0, 0.27) * pow(FIN_PITCH / LOUVRE_PITCH, -0.14) \
		* pow(fin_h_mm / LOUVRE_PITCH, -0.29) * pow(float(core_mm[2]) / LOUVRE_PITCH, -0.23) \
		* pow(0.8 * fin_h_mm / LOUVRE_PITCH, 0.68) * pow(TUBE_PITCH / LOUVRE_PITCH, -0.28) * pow(FIN_THICK / LOUVRE_PITCH, -0.05)
	var h := j * mass_flux * AIR_CP / pow(AIR_PR, 2.0 / 3.0)
	var ml := sqrt(2.0 * h / (FIN_K * FIN_THICK * 0.001)) * fin_h * 0.5
	return h * area * tanh(ml) / ml


# Conductance from the fluid's inlet temperature to the ambient air, W/K. fluid_w_k is the fluid's mass flow times cp;
# fluid_ua_w_k its own film conductance (0 = no resistance, as for fast water).
static func core_conductance(core_mm: Array, face_ms: float, fluid_w_k: float, fluid_ua_w_k := 0.0) -> float:
	if core_mm.size() < 3 or face_ms <= 0.0 or fluid_w_k <= 0.0:
		return 0.0
	var air_w_k := AIR_RHO * face_ms * float(core_mm[0]) * float(core_mm[1]) * 1.0e-6 * AIR_CP
	var ua := air_ua(core_mm, face_ms)
	if fluid_ua_w_k > 0.0:
		ua = 1.0 / (1.0 / ua + 1.0 / fluid_ua_w_k)
	var low := minf(air_w_k, fluid_w_k)
	var ratio := low / maxf(air_w_k, fluid_w_k)
	var ntu := ua / low
	var effectiveness := 1.0 - exp(pow(ntu, 0.22) * (exp(-ratio * pow(ntu, 0.78)) - 1.0) / ratio)
	return effectiveness * low


# Heat passing between two bodies joined by g W/K over dt, J, from the hotter first one. Exact, so stable at any step.
static func exchange_j(hot_c: float, hot_j_k: float, cold_c: float, cold_j_k: float, g_w_k: float, dt: float) -> float:
	var inverse := 1.0 / hot_j_k + 1.0 / cold_j_k
	return (hot_c - cold_c) * (1.0 - exp(-g_w_k * dt * inverse)) / inverse
