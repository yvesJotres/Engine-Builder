extends SceneTree

# The drawn valve gear has to be buildable on every preset: nothing passes through its neighbour over a full cycle.
# Run: godot --headless --path . -s res://tests/unit/engine/valvetrain_clearance_test.gd (exit code 1 on failure)

const Parts = preload("res://scripts/model/engine/valvetrain_parts.gd")

var _fails := {}


func check(ok: bool, msg: String) -> void:
	if not ok and not _fails.has(msg):
		_fails[msg] = true
		print("FAIL ", msg)


func _init() -> void:
	await process_frame
	var plate := PackedVector2Array([Vector2(0, 0), Vector2(0.1, 0), Vector2(0.1, 0.1), Vector2(0, 0.1)])
	check(absf(_volume(Parts.forging(plate, 0.1)) - 0.001) < 1e-6, "a plate's faces all point outward")
	plate.reverse()
	check(absf(_volume(Parts.forging(plate, 0.1)) - 0.001) < 1e-6, "a plate's faces all point outward, whatever the winding")
	check(absf(_volume(Parts.beam(Vector3.ZERO, Vector3(0, 0.2, 0), Vector2(0.05, 0.04), Vector2(0.05, 0.04))) - 0.0004) < 1e-6, "a beam's faces all point outward")
	var coil := TAU * TAU * 0.09 * 0.01 * 0.01 * 0.5 * 7.0 * 0.1 / 0.28 # wire area times its length, squeezed along the axis to the unit coil
	check(absf(_volume(Parts.coil(0.09, 0.01, 7, 0.28)) / coil - 1.0) < 0.15, "a coil's faces all point outward")
	var disc := PI * 0.15 * 0.15 * 0.012
	check(_volume(Parts.valve(0.3, 0.027, 0.7)) > disc, "a valve's faces all point outward")
	for id in Presets.PRESETS:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		if spec.stroke_type == "two_stroke":
			continue
		var m := EngineModel.new()
		root.add_child(m)
		m.build(spec, id)
		_check(m, id)
		m.free()
	print("RESULT: ", "PASS" if _fails.is_empty() else "FAIL")
	quit(0 if _fails.is_empty() else 1)


func _check(m: EngineModel, id: String) -> void:
	var gear: Array = m._valves.filter(func(v): return v.cyl == 0)
	var rod_len := {}
	for deg in range(0, 720, 10):
		m.update_crank(deg)
		for v in gear:
			var port := "%s %s" % [id, "intake" if v.intake else "exhaust"]
			var bank: Node3D = v.node.get_parent()
			var tag := String(v.node.name).trim_prefix("Valve")
			var lift: float = (v.rest - v.node.position).dot(v.axis)
			var guide: MeshInstance3D = bank.get_node("ValveGuide" + tag)
			var guide_top: float = (guide.position - v.rest).dot(v.axis) + (guide.mesh as CylinderMesh).height * 0.5
			var under: float = float(v.retainer_offset) - (EngineModel.RETAINER_BOSS if not v.springs.is_empty() else 0.0) - lift
			check(guide_top < under, "%s: the retainer clears the guide" % port)
			for sp in v.springs:
				var length: float = sp.node.scale.x * 0.1
				check(length > 2.0 * float(sp.node.mesh.get_meta("wire")) * int(sp.node.mesh.get_meta("turns")), "%s: the spring is not coil bound" % port)
			if not v.follower.is_empty():
				var cam: Node3D = m._cams[int(not v.intake)].node
				var pivot: Vector3 = v.follower.node.position - cam.position
				var gap := INF
				for c in cam.get_children():
					if c is CSGPolygon3D and not c.get_meta("desmo_closing", false):
						for p in c.polygon:
							var at: Vector3 = cam.basis * (c.basis * Vector3(p.x, p.y, 0.0))
							gap = minf(gap, Vector2(at.y - pivot.y, at.z - pivot.z).length())
				check(gap > float(v.follower.eye_r), "%s: the lobe clears the follower's eye (%.1f mm)" % [port, (gap - float(v.follower.eye_r)) * 100.0])
			if v.has("ohv") and v.ohv.has("frame"):
				var o: Dictionary = v.ohv
				var low := INF
				for p in (o.rocker.get_node("Arm") as MeshInstance3D).mesh.get_faces():
					if p.z < -float(o.b) + 0.03:
						low = minf(low, (o.rocker.transform * p - v.node.position).dot(v.axis))
				check(absf(low - float(v.stem_length)) < 0.004, "%s: the rocker rests on the stem tip" % port)
				var length: float = o.pushrod.basis.y.length()
				if not rod_len.has(tag):
					rod_len[tag] = length
				check(absf(length - float(rod_len[tag])) < 0.006, "%s: the pushrod keeps its length" % port)
	for i in m._valves.size():
		for j in range(i + 1, m._valves.size()):
			var a: Dictionary = m._valves[i]
			var b: Dictionary = m._valves[j]
			if a.has("ohv") and a.ohv.has("frame"):
				var ta: Vector3 = a.node.get_parent().transform * a.ohv.lifter.position
				var tb: Vector3 = b.node.get_parent().transform * b.ohv.lifter.position
				check(ta.distance_to(tb) > a.ohv.lifter.mesh.top_radius + b.ohv.lifter.mesh.top_radius, "%s: lifters clear each other" % id)
			elif a.follower.is_empty() and not a.has("ohv") and a.cyl == b.cyl and a.intake == b.intake:
				var ra: float = a.node.get_node("ValveTappet").mesh.top_radius
				check(a.rest.distance_to(b.rest) > 2.0 * ra, "%s: buckets clear each other (%.2f mm overlap)" % [id, (2.0 * ra - a.rest.distance_to(b.rest)) * 100.0])
	if m._side_pushrods():
		for c in m._cams:
			check(c.node.has_node("OhvCamGear"), "%s: every cam carries a gear" % id)
		check(m._crank_node.has_node("TimingCrankPulley0") and m._cams.size() == 2 * m._spec.cylinders, "%s: the crank drives one cam per valve" % id)
		var housing := (m.get_node("CamGearcase") as MeshInstance3D).get_aabb()
		for c in m._cams:
			for part in ["OhvCamGear", "TimingCamPulley"]:
				if c.node.has_node(part):
					var gear_node := c.node.get_node(part) as CSGPolygon3D
					var tip := 0.0
					for p in gear_node.polygon:
						tip = maxf(tip, p.length())
					var at: Vector3 = c.node.get_parent().transform * c.node.position
					check(at.y + tip < housing.end.y and at.z - tip > housing.position.z and at.z + tip < housing.end.z, "%s: the gearcase encloses %s" % [id, part])
		var turning := {}
		for c in m._cams:
			turning[roundi((c.node.get_parent().transform * c.node.position).z / EngineModel.OHV_CAM_SPACING + 0.5)] = c.dir
		for step in turning:
			if turning.has(step + 1):
				check(turning[step] == -turning[step + 1], "%s: meshing cam gears turn opposite ways" % id)
	else:
		check(m.find_children("OhvCamGear*", "", true, false).is_empty(), "%s: no cam case on an overhead-cam engine" % id)


# Godot's front faces wind clockwise, so an outward mesh gives a positive sum here.
func _volume(mesh: Mesh) -> float:
	var faces := mesh.get_faces()
	var total := 0.0
	for i in range(0, faces.size(), 3):
		total -= faces[i].dot(faces[i + 1].cross(faces[i + 2])) / 6.0
	return total
