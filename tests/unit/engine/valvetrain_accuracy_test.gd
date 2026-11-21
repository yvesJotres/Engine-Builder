extends SceneTree

# Valvetrain accuracy B gate (kanban t_14391e12).
# Sourced per-engine architecture and hardware from
# research_notes/valvetrain_geometry_brief.md (t_45c3de4e):
# - honda_cbr1000rrr_sp: shaft-pivoted finger follower on physics's opt-in two-lever law
#   (a=0.20/b=0.34 ESTIMATE, measured arms pending t_2745327e), cam base 0.16 and lobe
#   width 0.12 ESTIMATE, DUAL springs (OEM 14751/2 + 14761/2-MKR), 9 deg / 10.5 deg per side.
# - honda_cbr250rr* (MC51): bucket crown ~20 mm absolute (not bore-relative), single spring.
# - ducati_panigale_v4: desmodromic - finger opener AND fork closer per valve, the
#   complementary closing lobe on the SAME camshaft as its opening lobe (A2), a
#   bearing pin in the fork gripping the UNDERSIDE of a stem collar (A4/C2), hairpin
#   assist spring, NO coil closing spring,
#   12 deg + 13.5 deg per side (25.5 deg included, sourced [14]).
# Preset lift/timing VALUES are held for Yves's ruling; this test pins only geometry/architecture.

const TOL := 0.0003 # scene units, 0.03 mm
const PAD := 0.02 # CamProfile.PAD_THICKNESS, the nominal shim (sourced range 1.2-2.9 mm)
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", message)

func _spec_for(id: String) -> EngineSpec:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[id]:
		spec.set(key, Presets.PRESETS[id][key])
	return spec

func _model(id: String) -> EngineModel:
	var model := EngineModel.new()
	root.add_child(model)
	model.build(_spec_for(id), id)
	await process_frame
	return model

func _axis_deg(v: Dictionary) -> float:
	return rad_to_deg(acos(clampf(v.axis.dot(Vector3.UP), -1.0, 1.0)))

func _lobe(cam: Node3D, closing: bool) -> CSGPolygon3D:
	for c in cam.get_children():
		if c is CSGPolygon3D and c.get_meta("desmo_closing", false) == closing:
			return c
	return null

func _init() -> void:
	await process_frame
	# ---- RR-R: finger on the sourced two-lever law, dual springs, sourced estimate sizes.
	var rrr := await _model("honda_cbr1000rrr_sp")
	var rrr_in: Array = rrr._valves.filter(func(v): return v.cyl == 0 and v.intake)
	var rrr_ex: Array = rrr._valves.filter(func(v): return v.cyl == 0 and not v.intake)
	check(rrr._valves.filter(func(v): return not v.follower.is_empty()).size() == 16, "RR-R: finger follower on every valve")
	var v0: Dictionary = rrr_in[0]
	check(absf(float(v0.follower.length) - 0.34) < 0.0001, "RR-R: follower reports pivot->valve lever b = 0.34")
	var prof_in: Dictionary = rrr._cam_profiles[Vector2(1, -1.0)]
	var prof_ex: Dictionary = rrr._cam_profiles[Vector2(0, 1.0)]
	check(absf(float(prof_in.pivot_cam) - 0.20) < 0.0001, "RR-R: pivot->cam lever a = 0.20 (ESTIMATE, brief 2.2)")
	check(absf(float(prof_in.pivot_valve) - 0.34) < 0.0001, "RR-R: from_spec consumed the two-lever law")
	check(absf(float(prof_in.base_radius) - 0.16) < 0.0001, "RR-R: cam base circle 16 mm ESTIMATE (brief 2.2)")
	check(prof_in.undercut < 0.40 * Units.MM_TO_SCENE, "RR-R: sourced lever law collapses the illustrative 1.905 mm undercut (got %.3f mm)" % [prof_in.undercut * 100.0])
	check(bool(prof_in.valid) and bool(prof_ex.valid), "RR-R: lever-law envelope stays valid (gap/PA)")
	# Layout: [centreline | valve row | cam | pivot]. Offsets measured off the tilted valve axis.
	var cam_in: Node3D = rrr._cams[0].node
	var tan_inc: float = v0.axis.z / v0.axis.y
	var off_cam: float = cam_in.position.z - v0.rest.z - tan_inc * (cam_in.position.y - v0.rest.y)
	check(absf(absf(off_cam) - 0.14) < 0.005, "RR-R: cam axis offset from valve axis = b - a = 14 mm (got %.4f)" % [off_cam])
	var pivot: Vector3 = v0.follower.node.position
	var off_piv: float = pivot.z - v0.rest.z - tan_inc * (pivot.y - v0.rest.y)
	check(absf(absf(off_piv) - 0.34) < 0.005, "RR-R: pivot offset from valve axis = b = 34 mm (got %.4f)" % [off_piv])
	var incl0: float = atan2(v0.axis.z, v0.axis.y)
	var want_dy: float = 0.16 * cos(incl0) + 0.20 * absf(sin(incl0)) # base along the axis + the tilt/lateral cross term
	check(absf(absf(pivot.y - cam_in.position.y) - want_dy) < 0.006, "RR-R: pivot = base below the cam axis along the valve axis (+tilt cross term) (got %.4f want %.4f)" % [absf(pivot.y - cam_in.position.y), want_dy])
	for v in rrr._valves:
		check(v.springs.size() == 2, "RR-R: dual springs per valve (OEM outer + inner part numbers)")
		check(absf(_axis_deg(v) - (9.0 if v.intake else 10.5)) < 0.01, "RR-R: per-side valve inclination (got %.2f, intake=%s)" % [_axis_deg(v), v.intake])
	var lobe0 := _lobe(cam_in, false)
	check(lobe0 != null and absf(lobe0.depth - 0.12) < 0.0001, "RR-R: lobe face width 12 mm ESTIMATE (brief 2.2)")
	# tangent contact survives the lever swap: pad plane touches the drawn envelope, the
	# valve rides the baked ride, and the tip holds PAD_THICKNESS under the pad plane.
	for angle in range(0, 721, 30):
		rrr.update_crank(angle)
		for v in [rrr_in[0], rrr_ex[0]]:
			var cam: Node3D = rrr._cams[int(v.cyl) * 2 + int(not v.intake)].node
			var lobe := _lobe(cam, false)
			if lobe == null or lobe.get_meta("contact_validated") != true:
				check(false, "RR-R: validated opening lobe missing @%d" % angle)
				continue
			var shaft: Vector3 = cam.global_transform.basis.x
			var pad := v.follower.node.find_child("TipPad", true, false) as MeshInstance3D
			var m: Vector3 = -v.follower.node.global_transform.basis.y
			var fpt: Vector3 = v.follower.node.global_transform * Vector3(0.0, 0.0, pad.position.z)
			var reach := -INF
			for p in lobe.polygon:
				var w: Vector3 = lobe.global_transform * Vector3(p.x, p.y, 0.0)
				if absf((w - fpt).dot(shaft)) > 0.065:
					continue
				reach = maxf(reach, m.dot(w - cam.global_position))
			check(absf(reach - m.dot(fpt - cam.global_position)) <= TOL, "RR-R: tangent finger contact @%d pen=%.4f mm" % [angle, (reach - m.dot(fpt - cam.global_position)) * 100.0])
			var phi := fposmod(angle + rrr._pin_phase[v.cyl], 720.0)
			var profile: Dictionary = rrr._cam_profiles[v.profile]
			var drawn: float = (v.rest - v.node.position).dot(v.axis)
			check(absf(drawn - EngineModel._ride_at(profile.ride_lift, phi)) < 0.00001, "RR-R: valve rides the baked envelope @%d" % angle)
			var tip: Vector3 = v.node.global_transform * Vector3(0.0, float(v.stem_length), 0.0)
			var local: Vector3 = v.follower.node.global_transform.affine_inverse() * tip
			check(absf(local.y + PAD) < 0.0002, "RR-R: tip holds 2 mm under the pad plane @%d (got %.4f mm)" % [angle, local.y * 100.0])
	rrr.free()

	# ---- MC51 family: bucket with sourced absolute ~20 mm crown, single spring.
	for id in ["honda_cbr250rr_2020", "honda_cbr250rr", "honda_cbr250rr_sp_qs"]:
		var mc := await _model(id)
		for v in mc._valves:
			if v.cyl != 0:
				continue
			var bucket: MeshInstance3D = v.node.get_node("ValveTappet")
			var r := (bucket.mesh as CylinderMesh).top_radius
			check(r >= 0.099, "%s: bucket radius ~10 mm absolute (brief 5 got %.3f)" % [id, r])
			check(v.springs.size() == 1, "%s: single spring per valve (no inner part exists)" % id)
			check(absf(float(mc._cam_profiles[v.profile].base_radius) - EngineModel.CAM_BASE) < 0.0001, "%s: no sourced base circle exists; the class default is retained" % id)
		mc.free()

	# ---- V4: desmodromic opener + closer, hairpin, no coil spring, sourced angles.
	var v4 := await _model("ducati_panigale_v4")
	var v4_in: Array = v4._valves.filter(func(v): return v.cyl == 0 and v.intake)
	var v4_ex: Array = v4._valves.filter(func(v): return v.cyl == 0 and not v.intake)
	check(v4._valves.size() == 16, "V4: 16 valves")
	check(v4._valves.filter(func(v): return not v.follower.is_empty()).size() == 16, "V4: finger-type opening follower on every valve")
	check(v4._valves.filter(func(v): return not v.closer.is_empty()).size() == 16, "V4: fork-type closing follower on every valve")
	var c0: Dictionary = v4_in[0]
	check(c0.spring == null and c0.springs.is_empty(), "V4: no conventional coil closing spring (desmo [14])")
	var hairpins := 0
	for v in v4._valves:
		if v.closer.node != null and v.closer.node.find_child("DesmoAssistSpring", true, false) != null:
			hairpins += 1
	check(hairpins == 16, "V4: hairpin assist spring at every closing fork (brief 4.1 [14])")
	check(absf(_axis_deg(c0) - 12.0) < 0.01, "V4: intake 12 deg per side, sourced (got %.2f)" % _axis_deg(c0))
	check(absf(_axis_deg(v4_ex[0]) - 13.5) < 0.01, "V4: exhaust 13.5 deg per side, sourced (got %.2f)" % _axis_deg(v4_ex[0]))
	# two lobes per valve ON THE SAME camshaft (A2/Perni): opening + closing profiles side by side.
	for cam_dict in v4._cams:
		if cam_dict.cyl != 0:
			continue
		var polys: Array = cam_dict.node.get_children().filter(func(c): return c is CSGPolygon3D)
		check(polys.size() == 4, "V4: per-cylinder cam carries 2 opening + 2 closing lobes (got %d)" % polys.size())
		var opener := _lobe(cam_dict.node, false)
		check(opener != null and bool(opener.get_meta("contact_validated")), "V4: opening lobes stay envelope-validated")
		var closer_lobe := _lobe(cam_dict.node, true)
		check(closer_lobe != null and closer_lobe.polygon.size() >= 3, "V4: closing lobe drawn as its own locus")
	# anatomy still present on desmo valves: seat ring, retainer, collet - plus the
	# closing collar, a fitting DISTINCT from the spring retainer (A4/C2).
	var ret0: MeshInstance3D = c0.node.find_child("ValveSpringRetainer", true, false)
	var col0: MeshInstance3D = c0.node.find_child("DesmoCloserCollar", true, false)
	check(ret0 != null and c0.node.find_child("ValveCollet", true, false) != null, "V4: retainer + collet still seated on the stem")
	check(col0 != null and col0 != ret0, "V4: distinct DesmoCloserCollar on the stem, separate from the spring retainer (A4: fork bears on the underside of a fitting on the stem)")
	if col0 != null:
		var cm := col0.mesh as CylinderMesh
		var rm := ret0.mesh as CylinderMesh
		check(cm.top_radius < rm.top_radius, "V4: the closer collar is a smaller stem fitting, not the retainer disc (r %.3f < %.3f)" % [cm.top_radius, rm.top_radius])
		check(col0.position.y + cm.height * 0.5 < ret0.position.y - rm.height * 0.5, "V4: collar seated on the stem below the collet, clear of the retainer underside")
	for v in v4._valves:
		check(v.node.find_child("DesmoCloserCollar", true, false) != null, "V4: every desmo valve carries its closing collar")
	# closing kinematics: the pad rides the drawn closing locus, and the fork's bearing
	# pin grips the collar UNDERSIDE across the whole sweep - pin top face ON the
	# shoulder plane, pin body BELOW it, contact on the collar annulus (mesh bearing,
	# not point-to-edge tracking). Load path: pin below shoulder => the lever pulling
	# the pin up pulls the valve shut.
	for angle in range(0, 721, 30):
		v4.update_crank(angle)
		for v in [v4_in[0], v4_ex[0]]:
			var closer: Dictionary = v.closer
			var roller: Vector3 = closer.node.global_transform * closer.roller_local
			var cam_other: Node3D = closer.cam
			var to: Vector3 = roller - cam_other.global_position
			var shaft := cam_other.global_transform.basis.x
			var r: float = (to - shaft * to.dot(shaft)).length() # in the lobe plane, off the cam axis LINE
			check(r <= float(closer.roller_base) + TOL, "V4: roller never past the closing base circle @%d (%.4f > %.4f)" % [angle, r, closer.roller_base])
			var lift: float = (v.rest - v.node.position).dot(v.axis)
			check(r >= float(closer.roller_base) - lift * 1.2 - TOL, "V4: closing locus yields with the valve, not before it @%d (r %.4f base %.4f lift %.4f)" % [angle, r, closer.roller_base, lift])
			var pin_r := float(closer.pin_r)
			var pin_c: Vector3 = closer.node.to_global(closer.clip_local)
			var shoulder: Vector3 = v.node.to_global(Vector3(0.0, float(closer.under_y), 0.0))
			var n: Vector3 = v.node.global_transform.basis.y
			var depth: float = (shoulder - pin_c).dot(n) # pin centre measured DOWN the plane normal from the shoulder
			check(absf(depth - pin_r) <= TOL, "V4: pin top bears on the collar underside @%d (depth %.5f want %.5f, %.4f mm)" % [angle, depth, pin_r, (depth - pin_r) * 100.0])
			check(depth > pin_r * 0.5, "V4: the fork bears from BELOW the shoulder (correct side, pulls shut) @%d" % angle)
			var rel: Vector3 = pin_c - v.node.to_global(Vector3.ZERO)
			var lat: float = (rel - n * rel.dot(n)).length()
			check(lat - pin_r > 0.03 - TOL and lat < float(closer.collar_r) - TOL, "V4: contact stays inside the collar annulus, clear of the stem @%d (lat %.4f)" % [angle, lat])
			var ret: MeshInstance3D = v.node.find_child("ValveSpringRetainer", true, false)
			var rb: Vector3 = v.node.to_global(Vector3(0.0, ret.position.y - (ret.mesh as CylinderMesh).height * 0.5, 0.0))
			check((rb - pin_c).dot(n) > depth, "V4: the fork never interpenetrates the spring retainer @%d" % angle)
	# THE R2 BLIND SPOT, NOW PERMANENT: the closing-fork ARM BODY vs the collar OUTER RIM,
	# on ALL 16 valves across 0-720 deg. R2 asserted the pin-to-shoulder tangency but never
	# the arm cylinder around it, so the arm could (and did) pass through the collar band.
	# Tested as SOLIDS rather than as a mesh-vertex grid: the arm is a finite cylinder
	# (radius from its own mesh, axis = closer origin -> terminus) against the collar
	# inflated by that radius - the exact point-to-finite-cylinder SDF. Exact on the
	# cylindrical wall and conservative at the flat caps, so a positive number is real
	# clearance, not a lucky sample. The arm terminus is ESTIMATE layout (closer_arm_drop:
	# the body stops below the bearing pin, in the clevis plane); the pin, its tracking law
	# and the tangency asserted above are untouched by it.
	for vi in v4._valves.size():
		var vv: Dictionary = v4._valves[vi]
		var col_a: MeshInstance3D = vv.node.find_child("DesmoCloserCollar", true, false)
		var arm_a: MeshInstance3D = vv.closer.node.find_child("CloserForkArm", true, false)
		var clr_min := INF
		var clr_ang := -1
		if col_a != null and arm_a != null:
			var r_arm: float = (arm_a.mesh as CylinderMesh).top_radius
			var arm_term: Vector3 = arm_a.position * 2.0 # _add_arm centres the cylinder on its segment
			var r_col: float = (col_a.mesh as CylinderMesh).top_radius
			var h_col: float = (col_a.mesh as CylinderMesh).height
			for ai in range(0, 721, 30):
				v4.update_crank(ai)
				var inv_a: Transform3D = col_a.global_transform.affine_inverse()
				var gt_a: Transform3D = vv.closer.node.global_transform
				for st in 21:
					var lp: Vector3 = inv_a * (gt_a * (arm_term * (float(st) / 20.0)))
					var dx: float = Vector2(lp.x, lp.z).length() - r_col
					var dy: float = absf(lp.y) - h_col * 0.5
					var clr: float = Vector2(maxf(dx, 0.0), maxf(dy, 0.0)).length() \
							+ minf(maxf(dx, dy), 0.0) - r_arm
					if clr < clr_min:
						clr_min = clr
						clr_ang = ai
		check(clr_min > -TOL, "V4 cyl%d %s: closing-fork arm body clears the collar rim on the whole cycle (worst solid clearance %+.4f mm @%ddeg)" % [vv.cyl, "IN" if vv.intake else "EX", clr_min * 100.0, clr_ang])
	# Load-path direction: a cam can only push. The drawn closing locus therefore has to
	# carry its LARGEST radius (nose) where the valve sits shut and its THINNED section at
	# full lift [14][A5] - the outward push on the pad rotates the class-1 lever and RAISES
	# the fork, pulling the valve shut. A nose at peak lift would mean the cam pushes open.
	var peak := 0.0
	var v4_prof_in: Dictionary = v4._cam_profiles[(v4_in[0] as Dictionary).profile]
	for x_lift in v4_prof_in.ride_lift:
		peak = maxf(peak, float(x_lift))
	var r_hi := -INF
	var r_lo := INF
	var lift_hi := -1.0
	var lift_lo := -1.0
	for angle2 in range(0, 721, 10):
		v4.update_crank(angle2)
		var c2: Dictionary = (v4_in[0] as Dictionary).closer
		var pad2: Vector3 = c2.node.global_transform * c2.roller_local
		var to2: Vector3 = pad2 - c2.cam.global_position
		var sh2: Vector3 = c2.cam.global_transform.basis.x
		var rr2: float = (to2 - sh2 * to2.dot(sh2)).length()
		var lf2: float = ((v4_in[0] as Dictionary).rest - (v4_in[0] as Dictionary).node.position).dot((v4_in[0] as Dictionary).axis)
		if rr2 > r_hi:
			r_hi = rr2
			lift_hi = lf2
		if rr2 < r_lo:
			r_lo = rr2
			lift_lo = lf2
	check(lift_hi <= TOL, "V4: closing nose (max locus radius) holds the SHUT valve - positive closure @lift %.4f" % lift_hi)
	check(lift_lo >= 0.9 * peak, "V4: thinned section sits at full lift (A5) @lift %.4f peak %.4f" % [lift_lo, peak])
	check(r_hi - r_lo >= 0.5 * peak, "V4: locus carries a real thinned section (%.2f mm over %.2f mm lift)" % [(r_hi - r_lo) * 100.0, peak * 100.0])
	v4.free()
	print("valvetrain_accuracy_test: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
