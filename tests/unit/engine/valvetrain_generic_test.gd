extends SceneTree

# Generic valvetrain B gate (t_da8602e8).
# - the drawn lobe is the validated convex envelope (no schematic fallback)
# - bucket AND finger followers act through tangent contact: no gap, no interpenetration,
#   contact inside the DRAWN follower face
# - anatomy complete and seated/loaded: valve, guide, seat ring, spring + spring seat,
#   retainer, collet; the retainer touches the follower face underside when closed
# - valve count is parametric from EngineSpec.valves_per_cylinder
# - the drawing rides the envelope: program - drawn <= undercut, drawn <= program

const GENERIC := ["honda_cbr1000rrr_sp", "honda_cbr250rr_2020", "kawasaki_ninja_300", "amg_m276_v6", "yamaha_yzf_r1m"]
const TOL := 0.0003 # scene units, 0.03 mm

var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", message)

func _init() -> void:
	for id in GENERIC:
		await _run(id, 0)
	await _run("honda_cbr250rr_2020", 2)
	await _run("honda_cbr250rr_2020", 3)
	print("RESULT: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)

func _run(id: String, vpc: int) -> void:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[id]:
		spec.set(key, Presets.PRESETS[id][key])
	if vpc > 0:
		spec.valves_per_cylinder = vpc
	var model := EngineModel.new()
	root.add_child(model)
	model.build(spec, id)
	await process_frame
	var label := id + (" vpc=%d" % vpc if vpc > 0 else "")
	var valves0 := 0
	for v in model._valves:
		if v.cyl == 0:
			valves0 += 1
	check(valves0 == spec.valves_per_cylinder, label + ": valve count from spec (%d drawn, %d spec)" % [valves0, spec.valves_per_cylinder])
	var n_in := int(ceilf(spec.valves_per_cylinder / 2.0))
	var drawn_in := 0
	for v in model._valves:
		if v.cyl == 0 and v.intake:
			drawn_in += 1
	check(drawn_in == n_in, label + ": intake/exhaust split ceil/floor (%d intake drawn, %d expected)" % [drawn_in, n_in])
	for v in model._valves:
		if v.cyl != 0:
			continue
		var vn: Node3D = v.node
		check(vn.find_child("ValveSpringRetainer", true, false) != null, label + ": retainer on stem")
		check(vn.find_child("ValveCollet", true, false) != null, label + ": collet on stem")
		var ring_count := 0
		for rb in model._banks[0].get_children():
			if String(rb.name).begins_with("ValveSeatRing0%s" % ["Intake" if v.intake else "Exhaust"]):
				ring_count += 1
		check(ring_count > 0, label + ": seat ring per port")
		check(v.spring != null and v.spring.get_parent() == model._banks[0], label + ": spring in bank frame")
	for angle in range(0, 721, 10):
		model.update_crank(angle)
		for v in model._valves:
			if v.cyl != 0:
				continue
			var cam: Node3D = model._cams[int(v.cyl) * 2 + int(not v.intake)].node
			var lobe: CSGPolygon3D = null
			var lobe_plane_pt := Vector3.ZERO
			var best_sel := INF
			for c in cam.get_children():
				if c is CSGPolygon3D and c.get_meta("contact_validated") == true:
					var px: Vector3 = cam.global_position + cam.global_transform.basis.x * c.position.x
					var dsel: float = absf((px - v.node.global_position).dot(cam.global_transform.basis.x))
					if dsel < best_sel:
						best_sel = dsel
						lobe = c
						lobe_plane_pt = px
			check(lobe != null, label + ": every lobe drawn from validated envelope @%d" % angle)
			if lobe == null:
				continue
			var pts: PackedVector2Array = lobe.polygon
			var finger: Dictionary = v.follower
			var is_finger := not finger.is_empty()
			var m: Vector3 # from cam centre toward the follower face
			var fpt: Vector3 # a point on the contact plane, at the follower centre
			var half_x := 0.0
			var half_z := 0.0
			var u: Vector3 # in-plane lateral
			var shaft: Vector3 = cam.global_transform.basis.x
			if is_finger:
				var pad := finger.node.find_child("TipPad", true, false) as MeshInstance3D
				check(pad != null, label + ": TipPad exists")
				if pad == null:
					continue
				var psize: Vector3 = (pad.mesh as BoxMesh).size
				half_x = psize.x * 0.5
				half_z = psize.z * 0.5
				m = -finger.node.global_transform.basis.y
				u = finger.node.global_transform.basis.z
				fpt = finger.node.global_transform * Vector3(0.0, 0.0, pad.position.z)
			else:
				var bucket: MeshInstance3D = v.node.get_node("ValveTappet")
				var cm := bucket.mesh as CylinderMesh
				half_x = cm.top_radius
				half_z = cm.top_radius
				m = -v.node.global_transform.basis.y
				u = v.node.global_transform.basis.z
				fpt = v.node.global_transform * Vector3(0.0, bucket.position.y + cm.height * 0.5, 0.0)
			var origin: Vector3 = cam.global_position
			var reach := -INF
			var hit := Vector3.ZERO
			for p in pts:
				var w: Vector3 = lobe.global_transform * Vector3(p.x, p.y, 0.0)
				if absf((w - fpt).dot(shaft)) > 0.065:
					continue # only this follower's own lobe plane (sourced lobe widths reach 0.12)
				var d := m.dot(w - origin)
				if d > reach:
					reach = d
					hit = w
			var pen := reach - m.dot(fpt - origin)
			check(absf(pen) <= TOL, label + ": tangent contact (pen mm=%.4f @%d)" % [pen * 100.0, angle])
			var lat := hit - fpt
			var lx := absf(lat.dot(shaft) - (lobe_plane_pt - fpt).dot(shaft)) # the scanned face lies in one lobe plane; measure footprint in it
			var lz := lat.dot(u)
			if is_finger:
				check(absf(lz) <= half_z + TOL and lx <= half_x + TOL, label + ": contact inside pad face (@%d z=%.2f x=%.2f mm)" % [angle, lz * 100.0, lx * 100.0])
			else:
				check(sqrt(lx * lx + lz * lz) <= half_x + TOL, label + ": contact inside bucket crown (@%d r=%.2f mm > %.2f)" % [angle, sqrt(lx * lx + lz * lz) * 100.0, half_x * 100.0])
			var phi := fposmod(angle + model._pin_phase[v.cyl], 720.0)
			var program := Cylinder.valve_lift(spec, v.intake, phi) * Units.M_TO_SCENE
			var drawn: float = (v.rest - v.node.position).dot(v.axis)
			var side := float(finger.side) if is_finger else 0.0
			var profile: Dictionary = model._cam_profiles[Vector2(int(v.intake), side)]
			var undercut: float = profile.undercut if profile.has("undercut") else 0.0
			if is_finger and model._hw().get("pivot_cam", 0.0) > 0.0: # measured at the cam; the rocker multiplies it on its way to the valve
				undercut *= maxf(float(model._hw().pivot_valve) / float(model._hw().pivot_cam), 1.0)
			check(drawn <= program + TOL, label + ": drawn lift never past program (@%d drawn=%.4f prog=%.4f)" % [angle, drawn, program])
			check(drawn >= program - undercut - TOL, label + ": drawn lift rides the envelope (@%d drawn=%.4f prog=%.4f undercut=%.4f)" % [angle, drawn, program, undercut])
	model.update_crank(0)
	for v in model._valves:
		if v.cyl != 0:
			continue
		var ret := v.node.find_child("ValveSpringRetainer", true, false) as MeshInstance3D
		if ret == null:
			continue
		var ret_top: float = ret.position.y + (ret.mesh as CylinderMesh).height * 0.5
		var under := 0.0
		if v.follower.is_empty():
			var bucket3: MeshInstance3D = v.node.get_node("ValveTappet")
			under = bucket3.position.y - (bucket3.mesh as CylinderMesh).height * 0.5
		else:
			under = v.stem_length # at closed lift the pad underside plane passes through the stem tip
		# a bucket sits on the retainer; a finger presses the bare stem tip, which stands proud of it
		var proud := 0.0 if v.follower.is_empty() else EngineModel.STEM_PROUD
		check(absf(under - proud - ret_top) <= 0.0004, label + ": retainer at its height under the follower (@crank0 gap=%.4f)" % ((under - proud - ret_top) * 100.0))
	model.free()
