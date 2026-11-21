extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ",message)

func _init() -> void:
	await process_frame
	for id in ["honda_cbr1000rrr_sp","honda_cbr250rr_2020","kawasaki_zx25r"]:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key,Presets.PRESETS[id][key])
		var model := EngineModel.new()
		root.add_child(model)
		model.build(spec,id)
		var hinges: Array[Vector3] = []
		for v in model._valves:
			if not v.follower.is_empty():
				hinges.append(v.follower.node.position)
		check(hinges.size() == (16 if id == "honda_cbr1000rrr_sp" else 0),id+": follower count")
		for angle in range(0,721,5):
			model.update_crank(angle)
			var k := 0
			for v in model._valves:
				# the drawing rides the convex envelope, so the expectation is the envelope's own tangent lift
				var lift := EngineModel._ride_at(model._cam_profiles[v.profile].ride_lift,fposmod(angle+model._pin_phase[v.cyl],720.0))
				check(absf(model.valve_lift(model._valves.find(v))-lift)<0.00001,id+": valve rides the envelope")
				var bottom: Vector3 = v.spring.transform * Vector3(-0.05,0,0)
				var top: Vector3 = v.spring.transform * Vector3(0.05,0,0)
				check(bottom.distance_to(v.rest+v.axis*(v.spring_base-v.seat))<0.00001,id+": spring seat gap")
				check(top.distance_to(v.node.position+v.axis*v.retainer_offset)<0.00001,id+": retainer gap")
				check(v.spring.scale.x>0,id+": spring inversion")
				if not v.follower.is_empty():
					var f: Dictionary = v.follower
					check(f.node.position.distance_to(hinges[k])<0.00001,id+": moving pivot")
					var stem_tip: Vector3 = v.node.position+v.axis*v.stem_length
					var local: Vector3 = f.node.transform.affine_inverse()*stem_tip
					# The tip slides across a rigid pad; it must stay within the pad footprint through the cycle.
					check(absf(local.y+0.02)<0.00001,id+": rocker pad contact gap")
					check(absf(local.z+f.side*f.length)<0.061,id+": valve misses rocker pad")
					k+=1
			for cam in model._cams:
				var expected := model._rotation_direction*fposmod(angle+model._pin_phase[cam.cyl],720.0)*0.5
				check(absf(wrapf(rad_to_deg(cam.node.rotation.x)-expected,-180,180))<0.0001,id+": cam speed")
		print(id,": full 720-degree motion checked")
		model.free()
	print("RESULT: ", "PASS" if failures==0 else "FAIL")
	quit(0 if failures==0 else 1)