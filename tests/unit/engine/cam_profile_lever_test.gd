extends SceneTree
## Sourced two-lever finger kinematics, opt-in (kanban t_a7926a97, brief t_45c3de4e §2.2).
##
## The illustrative finger puts the valve tip ON the cam axis (pivot->valve == pivot->cam),
## which is not Honda's shaft-pivoted finger. With a sourced pivot->valve lever b > pivot->cam
## lever a (brief ESTIMATE a=18-24 mm, b=30-38 mm, ratio ~1.6-1.8), the pad tilts less and the
## convex-envelope undercut collapses from ~1.905 mm to ~0.21 mm WITHOUT touching the valve
## lift program (breathing). This is a geometry reconciliation, not a lift-law detune.
##
## The API is additive and opt-in: the default from_spec/synthesize path must stay bit-identical
## (builder's ride/animation is coupled to finger_turn/FINGER_LENGTH). These assertions pin the
## lever law, the reconciled envelope, and that the default is inert.

const Profile = preload("res://scripts/model/engine/cam_profile.gd")
const A := 0.20 # pivot->cam, scene units (20 mm, brief §2.2 ESTIMATE range 18-24)
const B := 0.34 # pivot->valve, scene units (34 mm, brief §2.2 ESTIMATE range 30-38)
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


func _is_convex(poly: PackedVector2Array) -> bool:
	var n := poly.size()
	if n < 3:
		return false
	var sign := 0.0
	for i in n:
		var cross := (poly[(i + 1) % n] - poly[i]).cross(poly[(i + 2) % n] - poly[(i + 1) % n])
		if absf(cross) < 1e-12:
			continue
		var s := signf(cross)
		if sign == 0.0:
			sign = s
		elif s != sign:
			return false
	return true


func _init() -> void:
	await process_frame
	var mm := Units.MM_TO_SCENE
	var rrr := _spec("honda_cbr1000rrr_sp")

	# Lever law: zero lift -> zero pad tilt (dwell), both sides.
	check(absf(Profile.finger_turn_lever(0.0, -1.0, B)) < 1e-12, "lever: dwell turn zero (side -1)")
	check(absf(Profile.finger_turn_lever(0.0, 1.0, B)) < 1e-12, "lever: dwell turn zero (side +1)")

	for side in [-1.0, 1.0]:
		for intake in [true, false]:
			var p := Profile.from_spec(rrr, intake, EngineModel.CAM_BASE, -1.0, side, A, B)
			var label := "RR-R lever %s side=%.0f" % ["IN" if intake else "EX", side]
			check(bool(p.get("valid", false)), label + ": reconciled envelope validates")
			check(float(p.undercut) < 0.5 * mm, label + ": undercut collapsed <0.5 mm (was ~1.905)")
			check(float(p.pressure_angle_deg) <= Profile.PA_LIMIT, label + ": pressure angle within limit")
			check(float(p.min_contact) >= float(p.face_min) - 1e-9, label + ": min_contact in derived face")
			check(float(p.max_contact) <= float(p.face_max) + 1e-9, label + ": max_contact in derived face")
			check(_is_convex(p.polygon), label + ": realized polygon convex")
			# Nose essentially preserved: delivered pad peak ~= program pad peak.
			check(absf(float(p.env_peak_lift) - float(p.prog_peak_lift)) < 0.1 * mm, label + ": nose lift preserved <0.1 mm")

	# Opt-in is inert: the DEFAULT finger path still reports the illustrative ~1.905 mm undercut.
	var d := Profile.from_spec(rrr, true, EngineModel.CAM_BASE, -1.0, -1.0)
	check(absf(float(d.undercut) - 1.905 * mm) < 0.02 * mm, "default finger path unchanged (~1.905 mm undercut)")

	print("cam_profile_lever_test: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
