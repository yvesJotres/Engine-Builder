extends SceneTree

# R1M oil parts: they exist, the pump turns with the crank, and nothing moving runs into the gallery, jets, pump or chain.
# Run: godot --headless --path . -s res://tests/unit/engine/oil_r1m_test.gd

var _fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + what)


func _init() -> void:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["yamaha_yzf_r1m"]:
		spec.set(key, Presets.PRESETS["yamaha_yzf_r1m"][key])
	var model := EngineModel.new()
	root.add_child(model)
	model.build(spec, "yamaha_yzf_r1m")
	for name: String in ["OilMainGallery", "OilPump", "OilReliefValve", "WaterPumpDriveShaft", "OilDriveSprocket0", "OilDriveSprocket1"]:
		check(model.has_node(name), "missing " + name)
	for i in 4:
		check(model.has_node("OilJetTip%d" % i), "missing jet %d" % i)
		check(model.has_node("OilMainFeed%d" % i), "missing main feed %d" % i) # the crank model has four journals
	var relief: MeshInstance3D = model.get_node("OilReliefValve")
	var pump: MeshInstance3D = model.get_node("OilPump")
	check((relief.transform * relief.get_aabb()).intersects(pump.transform * pump.get_aabb()), "relief valve floats below the pump")
	var sprocket: Node3D = model.get_node("OilDriveSprocket0")
	model.update_crank(0.0)
	var before := sprocket.rotation.x
	model.update_crank(90.0)
	check(absf(absf(sprocket.rotation.x - before) - deg_to_rad(90.0 / spec.primary_ratio)) < 0.001, "pump sprocket speed")
	var parts: Array[MeshInstance3D] = []
	var movers: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var path := str(model.get_path_to(mesh))
		if path.begins_with("Oil") or path.begins_with("WaterPumpDrive"):
			parts.append(mesh)
	var moving: Array = [model._crank_node, model._balancer]
	for turning: Node3D in model.find_children("*Gear*", "Node3D", true, false) + model.find_children("*Clutch*", "Node3D", true, false) + model.find_children("*Chain*", "Node3D", true, false):
		var p := str(model.get_path_to(turning))
		if not p.begins_with("Oil"):
			moving.append(turning)
	moving.append_array(model._pistons)
	moving.append_array(model._rods)
	moving.append_array(model._cams.map(func(c: Dictionary) -> Node3D: return c.node)) # the cam feeds end in the caps, not the shafts
	for node: Node3D in moving:
		if node == null:
			continue
		var found: Array = node.find_children("*", "MeshInstance3D", true, false)
		if node is MeshInstance3D:
			found.append(node)
		movers.append_array(found)
	var xf := func(n: Node3D) -> Transform3D: # in the model's frame; global transforms are not live during _init
		var t := n.transform
		var p := n.get_parent() as Node3D
		while p != model:
			t = p.transform * t
			p = p.get_parent() as Node3D
		return t
	var fixed := []
	for part in parts:
		fixed.append([part.name, part.mesh.get_faces(), xf.call(part)])
	var hits := {}
	for step in 24:
		model.update_crank(step * 30.0)
		for mover in movers:
			if mover.mesh == null:
				continue
			var box: AABB = (xf.call(mover) as Transform3D) * mover.get_aabb()
			for part: Array in fixed:
				var pf: PackedVector3Array = part[1]
				var at: Transform3D = part[2]
				if not box.intersects(at * _bounds(pf)):
					continue
				if _inside(pf, at, mover.mesh.get_faces(), xf.call(mover)):
					if str(part[0]).begins_with("OilMainFeed") and str(mover.name).begins_with("MainJournal"):
						continue # the drilling ends in the bearing it feeds
					if str(mover.name) == "ClutchCoverWall" and str(part[0]) in ["OilMainGallery", "OilMainFeed0"]:
						continue # the case end wall that carries bearing 1: these are drillings in it
					hits["%s meets %s" % [part[0], model.get_path_to(mover)]] = true
	for hit: String in hits:
		check(false, hit)
	print("PASS oil_r1m_test" if _fails == 0 else "FAIL oil_r1m_test %d" % _fails)
	quit(1 if _fails > 0 else 0)


static func _bounds(faces: PackedVector3Array) -> AABB:
	var box := AABB(faces[0], Vector3.ZERO)
	for p in faces:
		box = box.expand(p)
	return box


# any triangle edge of one mesh crossing a triangle of the other
static func _inside(a: PackedVector3Array, ta: Transform3D, b: PackedVector3Array, tb: Transform3D) -> bool:
	var bb := PackedVector3Array()
	for p in b:
		bb.append(tb * p)
	var box := _bounds(ta * a)
	for i in range(0, bb.size(), 3):
		if not box.intersects(AABB(bb[i], Vector3.ZERO).expand(bb[i + 1]).expand(bb[i + 2]).grow(0.0001)):
			continue
		for k in range(0, a.size(), 3):
			var t := [ta * a[k], ta * a[k + 1], ta * a[k + 2]]
			for e in 3:
				if Geometry3D.segment_intersects_triangle(t[e], t[(e + 1) % 3], bb[i], bb[i + 1], bb[i + 2]) != null:
					return true
				if Geometry3D.segment_intersects_triangle(bb[i + e], bb[i + (e + 1) % 3], t[0], t[1], t[2]) != null:
					return true
	return false
