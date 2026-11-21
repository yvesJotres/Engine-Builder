extends SceneTree

var fails := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", message)

func endpoint(joint: Node3D, top: bool) -> Vector3:
	var mesh := joint.get_child(0) as MeshInstance3D
	var box := mesh.mesh.get_aabb()
	return mesh.to_global(Vector3(0, box.end.y if top else box.position.y, 0))

func radius(joint: Node3D, top: bool) -> float:
	var mesh := joint.get_child(0) as MeshInstance3D
	var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var y := mesh.mesh.get_aabb().end.y if top else mesh.mesh.get_aabb().position.y
	var r := 0.0
	for vertex in vertices:
		if absf(vertex.y - y) < 0.00001:
			r = maxf(r, Vector2(vertex.x, vertex.z).length())
	return r

func open_bore(joint: Node3D) -> bool:
	var mi := joint.get_child(0) as MeshInstance3D
	var bounds := mi.mesh.get_aabb()
	var a := Vector3(0,bounds.position.y - 0.01,0)
	var b := Vector3(0,bounds.end.y + 0.01,0)
	var faces := mi.mesh.get_faces()
	for j in range(0,faces.size(),3):
		if Geometry3D.segment_intersects_triangle(a,b,faces[j],faces[j+1],faces[j+2]) != null:
			return false
	return true

func _init() -> void:
	await process_frame
	var count := 0
	for id in Presets.PRESETS:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		if spec.vehicle_type == "car" or spec.stroke_type == "two_stroke":
			continue
		var model := EngineModel.new()
		root.add_child(model)
		model.build(spec, id)
		for i in model._throttle_bodies.size():
			var body: Node3D = model._throttle_bodies[i]
			var bank := body.get_parent()
			var bend := bank.get_node("IntakeBendJoint%d" % i) as Node3D
			var manifold := bank.get_node("IntakeManifold%d" % i) as Node3D
			var stack := bank.get_node("IntakeStack%d" % i) as Node3D
			var half: float = body.get_meta("length") * 0.5
			var outer: float = body.get_meta("bore") * 0.5 + 0.04
			check(endpoint(bend, true).distance_to(body.to_global(Vector3(0,-half,0))) < 0.00001, id + ": inlet axial gap")
			check(absf(radius(bend, true) - outer) < 0.00001, id + ": inlet annular gap")
			check(endpoint(manifold, false).distance_to(body.to_global(Vector3(0,half,0))) < 0.00001, id + ": outlet axial gap")
			check(absf(radius(manifold, false) - outer) < 0.00001, id + ": outlet annular gap")
			check(endpoint(manifold,true).distance_to(endpoint(stack,false)) < 0.00001, id + ": stack axial gap")
			check(absf(radius(manifold,true)-radius(stack,false)) < 0.00001, id + ": stack radial gap")
			check(open_bore(manifold) and open_bore(stack), id + ": airflow bore is capped")
			count += 1
		model.free()
	print("intake joints: ", count, " paths; ", "PASS" if fails == 0 else "FAIL")
	quit(0 if fails == 0 else 1)