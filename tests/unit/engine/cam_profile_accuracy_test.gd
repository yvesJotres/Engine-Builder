extends SceneTree
## Metric-split + curvature diagnostics regression (kanban t_a7926a97).
##
## "Envelope constructible" (valid==true) is NOT the same claim as "the engine breathes
## the programmed lift". A flat face realizes only the convex envelope of the motion
## program, so the DRAWN lobe delivers env_peak_lift while the SIM (Cylinder.valve_lift)
## breathes peak_lift. These assertions pin the machine-readable split so the two claims
## can never be silently conflated, plus the realized-envelope curvature that Hertz
## contact actually needs (rho_nose > 0), distinct from the program's negative min_rho.

const Profile = preload("res://scripts/model/engine/cam_profile.gd")
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _spec(id: String) -> EngineSpec:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[id]:
		spec.set(key, Presets.PRESETS[id][key])
	return spec


func _init() -> void:
	await process_frame
	var mm := Units.MM_TO_SCENE

	# --- RR-R illustrative finger: large, real metric split (undercut on flank+nose). ---
	var rrr := _spec("honda_cbr1000rrr_sp")
	var f := Profile.from_spec(rrr, true, EngineModel.CAM_BASE, -1.0, -1.0)
	for key in ["env_peak_lift", "prog_peak_lift", "lift_area_loss_frac", "rho_nose", "min_rho_env", "max_loss_crank_deg"]:
		check(f.has(key), "RR-R finger: diagnostic key present: " + key)
	# Program asks for ~8.207 mm pad displacement; envelope delivers ~7.480 mm.
	check(absf(float(f.get("prog_peak_lift", -1.0)) - 8.207 * mm) < 0.05 * mm, "RR-R finger: prog_peak_lift ~8.207 mm")
	check(absf(float(f.get("env_peak_lift", -1.0)) - 7.480 * mm) < 0.05 * mm, "RR-R finger: env_peak_lift ~7.480 mm")
	check(float(f.get("env_peak_lift", 1.0)) < float(f.get("prog_peak_lift", 0.0)), "RR-R finger: envelope delivers less than program (metric split)")
	check(absf(float(f.get("lift_area_loss_frac", -1.0)) - 0.132) < 0.01, "RR-R finger: ~13.2% pad-lift-area lost")
	check(absf(float(f.undercut) - 1.905 * mm) < 0.02 * mm, "RR-R finger: max undercut ~1.905 mm")
	# Realized nose radius is positive (Hertz-contactable) even though program min_rho < 0.
	check(float(f.get("rho_nose", -1.0)) > 0.0, "RR-R finger: realized nose radius positive")
	check(float(f.min_rho) < 0.0, "RR-R finger: program min_rho negative (undercut driver)")
	check(is_finite(float(f.get("min_rho_env", NAN))), "RR-R finger: min_rho_env finite")

	# --- CBR250RR bucket: loss confined to seat ramps, nose essentially preserved. ---
	var cbr := _spec("honda_cbr250rr_2020")
	var b := Profile.from_spec(cbr, true, EngineModel.CAM_BASE, -1.0, 0.0)
	check(absf(float(b.get("env_peak_lift", -1.0)) - float(b.peak_lift)) < 0.2 * mm, "CBR250RR bucket: nose lift preserved within 0.2 mm")
	check(float(b.get("lift_area_loss_frac", 1.0)) < 0.02, "CBR250RR bucket: <2% pad-lift-area lost")
	check(float(b.undercut) < 0.5 * mm, "CBR250RR bucket: undercut ramp-localized <0.5 mm")
	check(float(b.get("rho_nose", -1.0)) >= 0.0, "CBR250RR bucket: realized nose radius non-negative")

	print("cam_profile_accuracy_test: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
