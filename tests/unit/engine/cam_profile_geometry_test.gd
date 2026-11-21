extends SceneTree

const Profile = preload("res://scripts/model/engine/cam_profile.gd")
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func pulse(angle: float, peak: float) -> float:
	var centred := wrapf(angle - PI, -PI, PI)
	return peak * pow(cos(PI * centred / 3.5), 4) if absf(centred) < 1.75 else 0.0


func _init() -> void:
	await process_frame
	for direction in [-1.0, 1.0]:
		for side in [0.0, -1.0, 1.0]:
			var peak := 0.04 if side == 0.0 else 0.005
			var lifts := PackedFloat64Array()
			for i in Profile.SAMPLES:
				lifts.append(pulse(TAU * i / Profile.SAMPLES, peak))
			var profile := Profile.synthesize(lifts, 0.20, direction, side)
			check(profile.gap < Profile.CONTACT_TOL, "feasible envelope loses sampled contact")
			var max_error := 0.0
			# Half-sample checks exercise interpolation, including the seat transitions.
			for i in Profile.SAMPLES * 2:
				var theta := TAU * i / (Profile.SAMPLES * 2)
				var lift := pulse(theta, peak)
				var turn := Profile.finger_turn(lift, side) if side != 0.0 else 0.0
				var face := Vector2.UP.rotated(turn)
				var normal := face.rotated(-direction * theta)
				var wanted := face.dot(Vector2(-side*0.24,-0.20)) if side != 0.0 else 0.20+lift
				var actual := -INF
				for point in profile.polygon:
					actual = maxf(actual, point.dot(normal))
				max_error = maxf(max_error, absf(actual-wanted))
			check(max_error < 0.00001, "off-grid contact error exceeds 0.001 mm")
			if side != 0.0:
				check(profile.min_contact >= minf(0,side*.24)-.06 and profile.max_contact <= maxf(0,side*.24)+.06, "contact outside finger pad")
			print("direction=", direction, " side=",side," max contact error mm=",max_error/Units.MM_TO_SCENE)
	var incompatible := Profile.from_spec(EngineSpec.new(), true, EngineModel.CAM_BASE, -1.0)
	check(incompatible.undercut > 0.002, "incompatible stock curve falsely accepted")
	print("stock default rejected: undercut mm=",incompatible.undercut/Units.MM_TO_SCENE," first crank deg=",incompatible.first_crank_deg)
	# Exercise the actual inclined meshes and moving follower transforms, not just the 2D solver.
	for id in ["honda_cbr250rr_2020","honda_cbr1000rrr_sp","kawasaki_zx25r"]:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key,Presets.PRESETS[id][key])
		spec.intake_lobe_profile = EngineSpec.CamLobeProfile.HALF_SINE
		spec.exhaust_lobe_profile = EngineSpec.CamLobeProfile.HALF_SINE
		spec.intake_lift_mm = 0.5
		spec.exhaust_lift_mm = 0.5
		var model := EngineModel.new()
		root.add_child(model)
		model.build(spec,id)
		var max_gap := 0.0
		for phi in range(0,720,5):
			model.update_crank(phi)
			for cam in model._cams:
				if cam.cyl != 0:
					continue
				var valve: Dictionary = model._valves.filter(func(v): return v.cyl == 0 and v.intake == cam.intake)[0]
				for lobe in cam.node.get_children():
					if not lobe is CSGPolygon3D:
						continue
					check(lobe.get_meta("contact_validated"),"feasible assembly fell back to schematic")
					var min_y := INF
					for point in lobe.polygon:
						var bank_point: Vector3 = cam.node.transform * lobe.transform * Vector3(point.x,point.y,-EngineModel.LOBE_WIDTH*.5)
						var frame: Transform3D = valve.node.transform if valve.follower.is_empty() else valve.follower.node.transform
						min_y = minf(min_y,(frame.affine_inverse()*bank_point).y)
					var face_y: float = valve.stem_length if valve.follower.is_empty() else 0.0
					max_gap = maxf(max_gap,absf(min_y-face_y))
		check(max_gap < 0.00002,id+": transformed cam/follower contact error")
		print(id," illustrative 0.5 mm lift assembly contact error mm=",max_gap/Units.MM_TO_SCENE)
		model.free()
	print("cam_profile_geometry_test: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
