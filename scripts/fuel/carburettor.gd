class_name Carburettor
extends RefCounted

# Carburettor fuel metering. The native twin is gdextension/src/carburettor_model.cpp (tests/unit/engine/carburettor_native_test.gd
# keeps them equal). The mixture is no longer read off a lambda map: it is what the jets deliver for the air that flows.
#
# Main circuit (Heywood, Internal Combustion Engine Fundamentals, ch. 7, "carburetor fuel metering"): the venturi depression is
# dp = m_air^2 / (2 rho_a (Cd A)^2) and the jet passes m_f = A_jet sqrt(2 rho_f (dp - rho_f g h)), h being how far the float-bowl
# level sits below the jet exit. Both flows go as sqrt(dp), so the air/fuel ratio holds across load, with three departures that are
# real carburettor behaviour and come out of the equations: the fuel head h starves the main jet at low venturi depression, the
# mixture follows sqrt(rho_air) (a thinner or hotter charge runs richer, because the jet sees the same depression for less air), and
# the jets do not follow the throttle on their own, the needle does.
#   Jet area: the jet is sized the way a tuner sizes it, for the wide-open lambda at the standard air density:
#   A_jet = Cd A_v sqrt(rho_std / rho_f) / (afr * lambda_wot)   (Heywood's uncompensated-carburettor A/F relation, solved for A_jet).
#   Needle: its taper is the jetting target against slide position; here that is the spec's lambda map at redline (needle[]).
# Idle (pilot) circuit: fuel from the vacuum downstream of the slide, through a jet sized for the idle bypass air at the idle lambda.
#   The idle speed control's extra air goes through the same circuit, so the pilot is sized on the bypass area of the moment. The bypass
#   air is choked at idle (the manifold sits under 0.528 of atmosphere), so the jet is sized for the choked flow at the vacuum where
#   the choke begins, (1 - 0.528) P0; a deeper vacuum then feeds more fuel than air, as an idle circuit does.
# Fuel film (Aquino, SAE 810494): a fraction X of the fuel lands on the walls and evaporates with time constant tau, so a quick throttle
#   opening runs lean until the film builds; the accelerator pump (stroke volume per carburettor, spec.carb_pump_ml) refills it.
# Not modelled: choke/starter circuit, slide vs constant-vacuum dynamics (the area follows the sim's throttle law), air bleeds, fuel
#   evaporation in the venturi.

const G := 9.80665
const FILM_FRACTION := 0.3 # X, share of the metered fuel that wets the walls; Aquino's range for a manifold is about 0.2 to 0.5
const FILM_TAU := 0.25 # s, wall-film evaporation time; Aquino's range is about 0.2 to 1 s
const PUMP_TAU := 0.3 # s, the pump chamber's discharge through its jet (the time the sim's earlier enrichment used)
const MAX_LAMBDA := 10.0 # a finite value for "no fuel at all"

var needle: PackedFloat64Array = PackedFloat64Array([1.0, 1.0]) # jetting lambda at slide positions 0..1, evenly spaced
var venturi_area_m2 := 0.0 # all barrels, fully open, already scaled by the spec's intake area scale
var afr := 14.7
var fuel_density := 745.0
var float_level_m := 0.0
var pump_m3 := 0.0 # pump stroke volume at full throttle travel, all barrels

var film_kg := 0.0
var pump_kg := 0.0
var throttle_prev := 0.0
var main_kg_s := 0.0 # what the main circuit metered in the last step
var pilot_kg_s := 0.0
var pump_kg_s := 0.0
var to_cylinder_kg_s := 0.0 # what reached the charge, after the film
var lambda_now := 1.0


func configure(area_m2: float, afr_stoich: float, rho_fuel: float, float_level: float, pump_volume_m3: float, needle_lambda: PackedFloat64Array) -> void:
	venturi_area_m2 = area_m2
	afr = afr_stoich
	fuel_density = rho_fuel
	float_level_m = float_level
	pump_m3 = pump_volume_m3
	needle = needle_lambda


func reset() -> void:
	film_kg = 0.0
	pump_kg = 0.0
	throttle_prev = 0.0
	lambda_now = 1.0


func needle_lambda(slide: float) -> float:
	var n := needle.size()
	var x := clampf(slide, 0.0, 1.0) * float(n - 1)
	var i := mini(int(x), n - 2)
	return needle[i] + (needle[i + 1] - needle[i]) * (x - float(i))


# One step of dt seconds. plate_flow and bypass_flow are the air the intake passed through the throttle and the idle bypass (kg/s),
# bypass_area the idle bypass area (m2), manifold_pa the pressure behind the throttle, supply_pa the pressure in front of it.
# Returns lambda of the mixture reaching the cylinders.
func step(dt: float, throttle: float, plate_flow: float, bypass_flow: float, bypass_area: float, manifold_pa: float, supply_pa: float, air_temp_k: float) -> float:
	var s := clampf(throttle, 0.0, 1.0)
	var rho_a := maxf(supply_pa, 1.0) / (EngineAir.R_AIR * air_temp_k)
	var rho_std := EngineAir.P0 / (EngineAir.R_AIR * EngineAir.T0)
	var rho_ratio := sqrt(rho_std / fuel_density)
	var g := EngineAir.GAMMA
	var choke_pr := pow(2.0 / (g + 1.0), g / (g - 1.0))
	var choked_flow_per_area := EngineAir.CD * EngineAir.P0 / sqrt(EngineAir.R_AIR * EngineAir.T0) * sqrt(g * pow(2.0 / (g + 1.0), (g + 1.0) / (g - 1.0)))
	var head := fuel_density * G * float_level_m
	var f := 1.0 - cos(s * PI / 2.0) # open fraction of the throttle area, the sim's own throttle law
	var lam_slide := needle_lambda(s)
	var lam_wot := needle_lambda(1.0)

	# main circuit: depression from the air that passes the slide, then the jet equation through the needle's metering area
	var dp_v := 0.0
	if plate_flow > 0.0 and f > 0.0:
		var ca := EngineAir.CD * venturi_area_m2 * f
		dp_v = plate_flow * plate_flow / (2.0 * rho_a * ca * ca)
	var a_main := EngineAir.CD * venturi_area_m2 * rho_ratio / (afr * lam_wot) * f * (lam_wot / lam_slide)
	main_kg_s = a_main * sqrt(2.0 * fuel_density * maxf(dp_v - head, 0.0))

	# idle circuit: the vacuum behind the slide, a jet sized for the idle air at the idle lambda
	var a_pilot := bypass_area * choked_flow_per_area / (afr * needle[0] * sqrt(2.0 * fuel_density * EngineAir.P0 * (1.0 - choke_pr)))
	pilot_kg_s = a_pilot * sqrt(2.0 * fuel_density * maxf(supply_pa - manifold_pa - head, 0.0))

	# accelerator pump: a stroke proportional to how far the slide opened, discharged through its jet
	pump_kg += maxf(s - throttle_prev, 0.0) * pump_m3 * fuel_density
	throttle_prev = s
	var e_pump := exp(-dt / PUMP_TAU)
	pump_kg_s = pump_kg * (1.0 - e_pump) / dt
	pump_kg *= e_pump

	# wall film: mass in, mass out, nothing lost
	var fuel_in := main_kg_s + pilot_kg_s + pump_kg_s
	var e_film := exp(-dt / FILM_TAU)
	var film_new := film_kg * e_film + FILM_FRACTION * fuel_in * FILM_TAU * (1.0 - e_film)
	to_cylinder_kg_s = fuel_in - (film_new - film_kg) / dt
	film_kg = film_new

	var air := plate_flow + bypass_flow
	if to_cylinder_kg_s > 1.0e-12:
		lambda_now = minf(air / (afr * to_cylinder_kg_s), MAX_LAMBDA)
	else:
		lambda_now = 1.0 if air < 1.0e-9 else MAX_LAMBDA
	return lambda_now
