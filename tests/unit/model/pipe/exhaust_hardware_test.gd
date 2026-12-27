extends SceneTree

# The exhaust hardware a real system bolts on with: a flange at every port with its two studs and nuts, a crush gasket
# behind each flange, springs at the slip joints, a lambda boss on the collector, a hanger on the canister and a shield
# over the catalyst. Geometry only - the gas model is covered in tests/unit/exhaust/.
# Run: godot --headless --path . -s tests/unit/model/pipe/exhaust_hardware_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func spec_of(id: String) -> EngineSpec:
	var spec := EngineSpec.new()
	var preset: Dictionary = Presets.PRESETS[id]
	for key in preset.keys():
		spec.set(key, preset[key])
	return spec


func build(spec: EngineSpec) -> Array:
	var layout := ExhaustLayout.build(spec, [], Vector3(0.0, 2.0, 0.0), Ground.Y, Vector3(0.0, 3.0, -5.95))
	var exhaust := Exhaust.new()
	root.add_child(exhaust)
	exhaust.build(layout, null)
	return [exhaust, layout]


func primaries(layout: ExhaustLayout) -> Array:
	var found := []
	for pipe in layout.pipes:
		if pipe.kind == "primary":
			found.append(pipe)
	return found


func pipe_of(layout: ExhaustLayout, kind: String) -> ExhaustLayout.Pipe:
	for pipe in layout.pipes:
		if pipe.kind == kind:
			return pipe
	return null


func _init() -> void:
	await process_frame
	var spec := spec_of("honda_cbr1000rrr_sp")
	var built := build(spec)
	var exhaust := built[0] as Exhaust
	var layout := built[1] as ExhaustLayout
	var prim := primaries(layout)
	check(prim.size() == 4, "the inline-four has four primaries (%d found)" % prim.size())

	# ---- one flange per port, sitting ON the port, no gap ----
	var flanges := 0
	for pipe in prim:
		var tag: String = pipe.name.trim_prefix("primary ")
		var flange := exhaust.get_node_or_null("Flange_%s" % tag) as Node3D
		check(flange != null, "a flange on %s" % pipe.name)
		if flange == null:
			continue
		flanges += 1
		var port: Vector3 = pipe.pts[0]
		check(flange.global_position.distance_to(port) < 0.12,
			"%s: the flange is seated on the port (%.3f away)" % [pipe.name, flange.global_position.distance_to(port)])
		check(flange.get_node_or_null("Gasket") != null, "%s: the flange has a gasket behind it" % pipe.name)
		# the plate is a washer with the pipe's own bore through it: a solid disc caps the header and it reads as a rod
		var plate := flange.get_node_or_null("Plate") as MeshInstance3D
		check(plate != null and plate.mesh is ArrayMesh, "%s: the plate is a swept ring, not a capped cylinder" % pipe.name)
		if plate != null and plate.mesh is ArrayMesh:
			# an outer skin, an inner skin and two rims: 192 vertices for a 24-segment ring, against ~50 for a solid disc
			var arrays: Array = (plate.mesh as ArrayMesh).surface_get_arrays(0)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			check(verts.size() >= 4 * Exhaust.SEGMENTS,
				"%s: the plate is a ring with its own bore (%d vertices), not a disc" % [pipe.name, verts.size()])
		check(flange.get_node_or_null("Stud0") != null and flange.get_node_or_null("Stud1") != null,
			"%s: the flange has two studs" % pipe.name)
		check(flange.get_node_or_null("Stud0/Nut") != null and flange.get_node_or_null("Stud1/Nut") != null,
			"%s: both studs carry a nut" % pipe.name)
	check(flanges == prim.size(), "every primary got its flange (%d of %d)" % [flanges, prim.size()])

	# Every branch of a merge has to meet the next tube all around its rim.
	for pipe in layout.pipes:
		if pipe.feeders.size() < 2:
			continue
		for f in pipe.feeders.size():
			var index: int = pipe.feeders[f]
			var inlet: ExhaustLayout.Pipe = layout.pipes[index]
			# a secondary slips into a socket of its own: the pipe ends inside it, and a spring is hooked across the joint
			if Exhaust._merges(layout, pipe):
				if inlet.kind == "secondary":
					var socket := exhaust.get_node_or_null("SlipSocket%d" % f) as MeshInstance3D
					check(socket != null and socket.get_aabb().grow(0.05).has_point(exhaust.drawn[inlet][0][-1]),
						"%s ends inside its socket" % inlet.name)
					check(exhaust.has_node("CollectorSpring%dHook0" % f) and exhaust.has_node("CollectorSpring%dHook1" % f),
						"%s: its spring is hooked at both ends" % inlet.name)
				continue
			var joint := exhaust.get_node_or_null("Joint_" + inlet.name.replace(" ", "")) as MeshInstance3D
			check(joint != null, "%s: open seam at %s" % [inlet.name, pipe.name])
			if joint == null:
				continue
			var vertices: PackedVector3Array = joint.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for k in Exhaust.SEGMENTS:
				check(is_equal_approx(vertices[k].distance_to(pipe.pts[0]), inlet.radii[-1]),
					"%s: joint starts at inlet radius" % inlet.name)
				check(is_equal_approx(vertices[-1 - k].distance_to(pipe.pts[0]), pipe.radii[0]),
					"%s: joint reaches outlet radius" % inlet.name)

	var twin := build(spec_of("yamaha_rd350"))[0] as Exhaust
	check(twin.has_node("Flange_1") and twin.has_node("Flange_2"), "a flange on each expansion chamber")
	twin.queue_free()

	# ---- a spring either side of every slip joint ----
	var joints := 0
	for kind in ["collector", "muffler"]:
		var pipe := pipe_of(layout, kind)
		if pipe == null or pipe.pts.size() < 2:
			continue
		for i in 2:
			joints += 1
			check(exhaust.get_node_or_null("%sSpring%d" % [kind.capitalize(), i]) != null,
				"a spring on the %s joint (%d)" % [kind, i])
	check(joints > 0, "the layout produced joints to spring")

	# ---- the O2 sensor: a boss on the collector with a sensor screwed into it ----
	var boss := exhaust.get_node_or_null("LambdaBoss") as Node3D
	check(boss != null, "the collector carries a lambda boss")
	if boss != null:
		check(boss.get_node_or_null("Sensor") != null, "a sensor is screwed into the boss")
		var collector := pipe_of(layout, "collector")
		if collector != null and collector.pts.size() >= 2:
			var on_pipe: Vector3 = collector.pts[1]
			check(boss.global_position.distance_to(on_pipe) < 0.30,
				"the boss sits on the collector (%.3f from its second point)" % boss.global_position.distance_to(on_pipe))

	# ---- the canister hangs off the bike ----
	var hanger := exhaust.get_node_or_null("MufflerHanger") as Node3D
	check(hanger != null, "the canister is hung off the bike, not floating")
	if hanger != null:
		check(hanger.get_node_or_null("Bobbin") != null, "the hanger has a rubber bobbin")
		var canister := pipe_of(layout, "muffler")
		if canister != null and canister.pts.size() >= 2:
			# The lug stands on the front strap (Ninja 300, H2R and CBR1000RR-R all pick the can up near its front).
			# exhaust_mounts_test.gd checks the rest of the way to the frame.
			var on_axis := Geometry3D.get_closest_point_to_segment(hanger.position, canister.pts[0], canister.pts[-1])
			var station := canister.pts[0].distance_to(on_axis) / canister.pts[0].distance_to(canister.pts[-1])
			check(station > 0.15 and station < 0.45, "the hanger picks the canister up near its front (station %.2f)" % station)
			check(absf(hanger.position.x - on_axis.x) < 0.02 and hanger.position.y > on_axis.y, "the hanger stands on top of the canister")

	# ---- the catalyst is shrouded ----
	var shield := exhaust.get_node_or_null("CatalystShield") as MeshInstance3D
	check(shield != null, "the catalyst is shrouded, as a real one is")
	if shield != null:
		var cat := pipe_of(layout, "catalyst")
		if cat != null:
			check(shield.get_aabb().size.length() > cat.radii[0] * 2.0,
				"the shield stands off the catalyst shell")

	print("flanges %d, springs %d, boss %s, hanger %s, shield %s" % [
		flanges, joints, boss != null, hanger != null, shield != null])
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)
