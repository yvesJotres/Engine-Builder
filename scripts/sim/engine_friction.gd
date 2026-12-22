class_name EngineFriction
extends RefCounted

# Friction of a warm four-stroke from its own dimensions: Patton, Nitschke and Heywood (SAE 890836) as revised by Sandoval
# and Heywood (SAE 2003-01-0725; D. Sandoval, MIT thesis, 2002). Equation numbers are the thesis's, read through the public
# code that cites them (github.com/pangtuwi/ESA.NET, FrictionModel.cs), not from the thesis itself.
# The model was fitted to car engines, to about 6,000 rpm: a small engine at 14,000 rpm is outside its data.
# Its pumping terms are left out, because the cylinders already do that work. Two-strokes keep their own rule in EngineSim.
const JOURNAL_REF_BORE := 57.3 # mm, the bore EngineSpec's journal sizes belong to; other engines' journals scale with bore, ESTIMATE
const CAM_JOURNAL_D := 24.0 # mm: Kawasaki Z1000SX, Suzuki GSX-R1000 and CFMOTO 450MT service manuals all give 23.94 to 23.98
const CAM_JOURNAL_L := 18.0 # mm, ESTIMATE
const BOUNDARY_MIN_RPM := 500.0 # the 1 + 500/N rise of rubbing contact is held below this speed, ESTIMATE: no engine idles there
const ALTERNATOR_EFFICIENCY := 0.53 # measured at idle speed on a car alternator (intechopen.com/chapters/38166); no motorcycle figure found


# Friction mean effective pressure, Pa. Lengths in mm and the result in kPa inside, as the equations take them.
static func fmep_pa(spec: EngineSpec, rpm: float, manifold_pa: float) -> float:
	var n := maxf(rpm, 0.0)
	var b := spec.bore_mm
	var s := spec.stroke_mm
	var nc := float(maxi(spec.cylinders, 1))
	var lift := (spec.intake_lift_mm + spec.exhaust_lift_mm) * 0.5
	var scale := b / JOURNAL_REF_BORE * 1000.0
	var main_d := EngineSpec.MAIN_JOURNAL_RADIUS * 2.0 * scale
	var main_l := EngineSpec.MAIN_JOURNAL_WIDTH * scale
	var rod_d := EngineSpec.CRANK_PIN_RADIUS * 2.0 * scale
	var rod_l := EngineSpec.CRANK_PIN_WIDTH * scale
	var film := 3.03e-4 * n / (b * b * s * nc) # shear of an oil film, per D^3 L of bearing
	var boundary := 1.0 + 500.0 / maxf(n, BOUNDARY_MIN_RPM)
	var piston_speed := 2.0 * s * 0.001 * n / 60.0
	# 7.b: crank seals, main bearings, oil churned in them
	var crank := 1.22e5 * main_d / (b * b * s * nc) + film * pow(main_d, 3.0) * main_l * (nc + 1.0) + 1.35e-10 * main_d * main_d * n * n * (nc + 1.0) / nc
	# 8.b: piston skirts, rings, rod bearings
	var pistons := 294.0 * piston_speed / b + 4.06e4 * boundary / (b * b) + film * pow(rod_d, 3.0) * rod_l * nc
	# 9.b: rings pressed out by the gas
	var rc := spec.compression_ratio
	var gas := 6.89 * manifold_pa / Cylinder.P0 * (0.088 * rc + 0.182 * pow(rc, maxf(1.33 - 4.76e-2 * piston_speed, 0.0)))
	# 10.b, direct-acting flat followers (Table 4.2), one cam at two valves a cylinder and two above. Its cam bearing term has car
	# bearings folded into the constant, so the bearing is written out here like the crank's.
	var cams := 2.0 if spec.valves_per_cylinder > 2 else 1.0
	var follower := 133.0 if cams > 1.0 else 200.0
	var valves := float(spec.valves_per_cylinder)
	var valvetrain := film * pow(CAM_JOURNAL_D, 3.0) * CAM_JOURNAL_L * cams * (nc + 1.0) + 4.12 + follower * boundary * valves / s + 0.5 * pow(lift, 1.5) * sqrt(n) * valves / (b * s) + 10.7 * boundary * lift * valves / s
	# 11: oil pump, water pump and an alternator that is not charging. A parabola through car speeds, held at its top beyond them.
	var na := minf(n, 14581.0)
	var auxiliary := 6.23 + 5.22e-3 * na - 1.79e-7 * na * na
	return (crank + pistons + gas + valvetrain + auxiliary) * 1000.0


# Crank torque, N·m, that makes the bike's own electricity: fuel pump, ECU, coils, lamps. Below idle speed the alternator's
# voltage falls with speed and the battery takes over, so its power falls with speed squared.
static func alternator_torque_nm(spec: EngineSpec, rpm: float) -> float:
	var idle := maxf(spec.idle_target_rpm, 1.0)
	var power := spec.electrical_load_w / ALTERNATOR_EFFICIENCY * pow(clampf(rpm / idle, 0.0, 1.0), 2.0)
	return power / (maxf(rpm, 1.0) * TAU / 60.0)
