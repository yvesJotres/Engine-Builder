extends SceneTree
## Generic realizable cam-envelope regression (kanban t_dc440d35).
##
## A flat-faced follower can only realize the CONVEX ENVELOPE of the motion program
## (textbook cam undercut). The shipped CAM_CARD programs (cosine flank + quintic seat
## ramp, 0.050" check, 1.14 seat ratio) are non-convex: the requested flank radius
## rho = Rb + s + s'' goes negative, so part of the requested lift is physically
## undeliverable. The cam polygon is the maximal convex realization; `gap` measures how
## faithfully the polygon reconstructs that convex envelope (~0), while `undercut`
## reports the lift the program asks for beyond the envelope (the incompatibility).
##
## Breathing (Cylinder.valve_lift) is UNCHANGED by this geometry fix, so the dyno gate
## is unaffected. These assertions pin: validity, reconstruction fidelity, contact within
## the derived follower face, a pressure-angle limit, positive realized flank curvature
## (convex polygon), preserved peak lift / seat event, and the undercut diagnostic.

const Profile = preload("res://scripts/model/engine/cam_profile.gd")
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _preset_spec(id: String) -> EngineSpec:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[id]:
		spec.set(key, Presets.PRESETS[id][key])
	return spec


func _is_convex(poly: PackedVector2Array) -> bool:
	# A simple closed polygon is convex iff every consecutive edge turn has the same sign.
	var n := poly.size()
	if n < 3:
		return false
	var sign := 0.0
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var c := poly[(i + 2) % n]
		var cross := (b - a).cross(c - b)
		if absf(cross) < 1e-12:
			continue
		var s := signf(cross)
		if sign == 0.0:
			sign = s
		elif s != sign:
			return false
	return true


func _assert_lobe(id: String, intake: bool, side: float) -> void:
	var spec := _preset_spec(id)
	var p := Profile.from_spec(spec, intake, EngineModel.CAM_BASE, -1.0, side)
	var label := "%s %s side=%.0f" % [id, "IN" if intake else "EX", side]
	# Validity + reconstruction fidelity of the convex envelope.
	check(bool(p.get("valid", false)), label + ": convex envelope must validate")
	check(float(p.get("gap", INF)) <= Profile.CONTACT_TOL, label + ": reconstruction gap <= CONTACT_TOL")
	# The shipped cam-card programs ARE undercut; the diagnostic must report it (not hide it).
	check(float(p.get("undercut", -1.0)) > 0.0, label + ": undercut diagnostic present and positive")
	check(is_finite(float(p.get("min_rho", NAN))), label + ": min program flank radius reported")
	check(float(p.get("min_rho", 1.0)) < 0.0, label + ": cam-card program has negative flank radius (undercut)")
	# Contact travel must lie inside the derived follower face bounds.
	var fmin := float(p.get("face_min", INF))
	var fmax := float(p.get("face_max", -INF))
	check(float(p.min_contact) >= fmin - 1e-9, label + ": min_contact within derived face")
	check(float(p.max_contact) <= fmax + 1e-9, label + ": max_contact within derived face")
	check(fmax > fmin, label + ": derived face has positive width")
	# Pressure-angle limit (flat bucket face -> 0; finger -> max pad tilt).
	check(float(p.get("pressure_angle_deg", 999.0)) <= 30.0, label + ": pressure angle within limit")
	# Positive realized flank curvature == convex cam polygon.
	check(_is_convex(p.polygon), label + ": realized cam polygon is convex (rho_cam > 0)")
	# Peak lift and seat event preserved (breathing anchors).
	var lift_mm: float = spec.intake_lift_mm if intake else spec.exhaust_lift_mm
	check(absf(float(p.peak_lift) - lift_mm * Units.MM_TO_SCENE) < 1e-4, label + ": peak lift preserved")
	check(float(p.base_radius) == EngineModel.CAM_BASE, label + ": base circle preserved")


func _init() -> void:
	await process_frame
	# Bucket presets (translating flat tappet) across lift/duration ranges.
	for id in ["honda_cbr250rr_2020", "kawasaki_zx25r", "kawasaki_ninja_300", "yamaha_yzf_r1m", "honda_cbr250rr_sp_qs"]:
		for intake in [true, false]:
			_assert_lobe(id, intake, 0.0)
	# Finger follower preset, both pad sides and both rotation directions.
	for side in [-1.0, 1.0]:
		for intake in [true, false]:
			_assert_lobe("honda_cbr1000rrr_sp", intake, side)
	# A feasible (convex) half-sine program must still validate with ~zero undercut.
	var spec := _preset_spec("honda_cbr250rr_2020")
	spec.intake_lobe_profile = EngineSpec.CamLobeProfile.HALF_SINE
	spec.intake_lift_mm = 0.5
	var feasible := Profile.from_spec(spec, true, EngineModel.CAM_BASE, -1.0, 0.0)
	check(bool(feasible.get("valid", false)), "feasible half-sine validates")
	check(float(feasible.get("gap", INF)) <= Profile.CONTACT_TOL, "feasible half-sine reconstruction gap")
	check(float(feasible.get("undercut", 1.0)) < Profile.CONTACT_TOL, "feasible half-sine has negligible undercut")
	print("cam_profile_realizable_test: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
