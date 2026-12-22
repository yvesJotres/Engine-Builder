extends SceneTree

# The swingarm is a casting, not two sticks: a tapered arm per side, a rib along the top, an axle block and adjuster at the
# end, a chain slider over the left arm, a pivot tube through the frame and a cross-brace behind the shock.
# Run: godot --headless --path . -s tests/unit/drivetrain/swingarm_test.gd

var _fails := 0
var _checks := 0


func check(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	var spec := EngineSpec.new()
	var preset: Dictionary = Presets.PRESETS["honda_cbr1000rrr_sp"]
	for key in preset.keys():
		spec.set(key, preset[key])
	var dt := Drivetrain.new()
	root.add_child(dt)
	dt.build(Ground.Y, Vector3(0.0, 0.9, -0.5), Vector3(0.0, 4.0, -1.0), 1.1, true, AABB(), spec, "honda_cbr1000rrr_sp")
	await process_frame
	var chassis := dt.get_node_or_null("Chassis") as Node3D
	check(chassis != null, "the chassis is built")
	if chassis == null:
		_finish()
		return

	var rear: Vector3 = dt.rear_axle
	var rear_half: float = dt._rear_half
	var arms := []
	var pivot_z_by_tag := {}
	for pair in [["Swingarm-1", -1.0], ["Swingarm1", 1.0]]:
		var arm := chassis.get_node_or_null(str(pair[0])) as MeshInstance3D
		check(arm != null, "%s exists (the geometry test addresses it by this path)" % pair[0])
		if arm == null:
			continue
		arms.append(arm)
		var verts := _vertices(arm)
		# 3 stations, 2 spans of 4 faces, plus 2 end caps: a closed swept section
		check(verts.size() >= 60, "%s: a swept, closed arm, %d vertices drawn" % [pair[0], verts.size()])

		# the arm has to reach the axle and sit outboard of the tyre
		var nearest_axle := INF
		var innermost := INF
		# the chain-side blade moves out with a chain wider than 520
		var end_x := rear_half + 0.18
		if signf(pair[1]) == signf(dt._chain_x):
			end_x += dt._dims.outer_face - Drivetrain.CHAIN_OUTER_FACE
		for v in verts:
			nearest_axle = minf(nearest_axle, Vector3(v.x, v.y, v.z).distance_to(Vector3(signf(pair[1]) * end_x, rear.y, rear.z)))
			# the pivot end is narrower than the tyre on purpose; it is the axle end that has to keep clear of it
			if absf(v.z - rear.z) < 0.5:
				innermost = minf(innermost, absf(v.x))
		check(nearest_axle < 0.25, "%s: the arm ends %.2f units from the axle end" % [pair[0], nearest_axle])
		check(innermost >= rear_half - 0.02, "%s: the arm's inner face at the axle is %.2f, inside the %.2f tyre" % [
			pair[0], innermost, rear_half])

		# taper: it is a casting, so the pivot section is deeper than the axle section
		var zs := []
		for v in verts:
			zs.append(v.z)
		var z_front: float = zs.max()
		var z_back: float = zs.min()
		pivot_z_by_tag[pair[0]] = z_front
		var deep := _height_at(verts, z_front - 0.06)
		var shallow := _height_at(verts, z_back + 0.06)
		check(deep > shallow * 1.25, "%s: section tapers %.2f → %.2f deep (pivot → axle)" % [pair[0], deep, shallow])

		# and it splays: it starts inside the frame and is outboard of the tyre by the elbow
		var inner_at_pivot := INF
		var inner_at_elbow := INF
		for v in verts:
			if absf(v.z - z_front) < 0.12:
				inner_at_pivot = minf(inner_at_pivot, absf(v.x))
			if absf(v.z - lerpf(rear.z, z_front, 0.34)) < 0.25:
				inner_at_elbow = minf(inner_at_elbow, absf(v.x))
		check(inner_at_elbow > inner_at_pivot + 0.05,
			"%s: the arm splays outward, %.2f at the pivot → %.2f by the elbow" % [pair[0], inner_at_pivot, inner_at_elbow])

		check(chassis.get_node_or_null("SwingarmBoss%s" % str(int(pair[1]))) != null,
			"%s: the arm hangs from a pivot boss" % pair[0])
		check(chassis.get_node_or_null("AxleHousing%s" % str(int(pair[1]))) != null,
			"%s: the arm closes round an axle housing" % pair[0])
		check(chassis.get_node_or_null("AxlePlate%s" % str(int(pair[1]))) != null, "%s: an axle block" % pair[0])
		check(chassis.get_node_or_null("AxleAdjuster%s" % str(int(pair[1]))) != null, "%s: a chain adjuster" % pair[0])

	check(arms.size() == 2, "both arms are drawn (%d)" % arms.size())
	if arms.size() == 2:
		# A pair's blades share the pivot/knee line, then the chain-side blade splays further out than the other one so
		# it clears the chain and sprocket (BikeSwingarm.axle_centre; chassis.gd's drive_clear). They are NOT plain
		# mirror images: that invariant predates the chain-side offset and has been stale since it landed. The real
		# rule, derived from the same build inputs the arm itself used (chassis.gd's drive_clear formula):
		#   - inboard of the knee (BikeSwingarm.KNEE_AT): the two blades are exact mirrors.
		#   - from the knee to the elbow (BikeSwingarm.ELBOW_AT): the offset ramps linearly from 0 to the axle offset.
		#   - from the elbow to the axle: the offset holds at the full axle-centre difference.
		# z maps linearly to that banana fraction t (pivot.z at t=0, rear.z at t=1), so t is just an inverse_lerp.
		var drive_half_width: float = 0.12 if dt._belt_drive else Drivetrain.CHAIN_OUTER_FACE
		var drive_clear: float = signf(dt._chain_x) * (absf(dt._chain_x) + drive_half_width + 0.035 + BikeSwingarm.AXLE_W * 0.5)
		var axle_offset := absf(BikeSwingarm.axle_centre(rear_half, drive_clear, 1.0, false)) \
			- absf(BikeSwingarm.axle_centre(rear_half, drive_clear, -1.0, false))
		check(axle_offset > 0.05, "the chain-side blade sits %.3f further out at the axle than the other blade (on purpose; chassis.gd drive_clear)" % axle_offset)

		var pivot_z: float = pivot_z_by_tag["Swingarm-1"]
		var knee_at := BikeSwingarm.KNEE_AT
		var elbow_at := BikeSwingarm.ELBOW_AT

		var left := _vertices(arms[0]) # Swingarm-1, world -X
		var right := _vertices(arms[1]) # Swingarm1, world +X
		var unmatched := 0
		var worst := 0.0
		for v in left:
			var t: float = clampf(inverse_lerp(pivot_z, rear.z, v.z), 0.0, 1.0)
			var expected_dx: float = 0.0
			if t > knee_at:
				expected_dx = axle_offset * clampf((t - knee_at) / (elbow_at - knee_at), 0.0, 1.0)
			var mirror := Vector3(-v.x + expected_dx, v.y, v.z)
			var found := false
			var best := INF
			for w in right:
				best = minf(best, mirror.distance_to(w))
				# 3 cm: the sweep's per-ring "side" vector is tangent.cross(up), and a cross product is not
				# equivariant under an x-reflection, so even a geometrically symmetric pair picks up a few cm of
				# corner wobble from that alone. A genuinely malformed arm misses by much more than this.
				if mirror.distance_to(w) < 0.03:
					found = true
					break
			if not found:
				unmatched += 1
				worst = maxf(worst, best)
		check(unmatched == 0,
			"the arms mirror each other inboard of the knee, and diverge by the %.3f drive-side offset beyond it (%d left vertices unaccounted for)" % [axle_offset, unmatched])

	check(chassis.get_node_or_null("ChainSlider") != null, "a chain slider sits over the left arm")
	var slider := chassis.get_node_or_null("ChainSlider") as MeshInstance3D
	if slider != null:
		check(slider.global_position.x < 0.0, "the slider is on the left arm, where the chain runs")

	var pivot := chassis.get_node_or_null("SwingarmPivot") as MeshInstance3D
	check(pivot != null, "the pivot tube runs through the frame")
	var plate_a := chassis.get_node_or_null("PivotPlate-1") as MeshInstance3D
	var plate_b := chassis.get_node_or_null("PivotPlate1") as MeshInstance3D
	check(plate_a != null and plate_b != null, "the frame has a pivot plate on each side (it narrows at the pivot)")
	check(chassis.get_node_or_null("SwingarmYoke") != null, "a swingarm yoke tube crosses the front of the arms")
	if pivot != null and plate_a != null and plate_b != null:
		var tube := pivot.mesh as CylinderMesh
		var gap := _plate_span(pivot.position.y, [plate_a, plate_b])
		check(tube.height >= gap, "the pivot tube spans the plates (%.2f long, outermost low plate vertices %.2f apart)" % [tube.height, gap])

	var brace := chassis.get_node_or_null("SwingarmBrace") as MeshInstance3D
	check(brace != null, "a cross-brace ties the arms together")
	if brace != null:
		check(brace.global_position.z < pivot.global_position.z - 0.5, "the brace sits behind the pivot")

	print("arms: 2 swept + tapered, pivot bosses, axle housings, blocks, adjusters, slider, pivot tube, torsion box")
	_finish()


func _finish() -> void:
	print("RESULT: " + ("PASS" if _fails == 0 else "%d of %d failed" % [_fails, _checks]))
	quit(0 if _fails == 0 else 1)


func _vertices(mesh_instance: MeshInstance3D) -> Array:
	var arrays := mesh_instance.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var out := []
	for v in verts:
		out.append(v)
	return out


# Outermost-to-outermost x span of the plates' vertices at or below the pivot.
func _plate_span(pivot_y: float, plates: Array) -> float:
	var lo := INF
	var hi := -INF
	for plate in plates:
		for v in _vertices(plate):
			if v.y <= pivot_y + 0.5:
				lo = minf(lo, v.x)
				hi = maxf(hi, v.x)
	return hi - lo if lo != INF else 0.0


# The section's depth (across y) among the vertices in a slice of the arm at `at_z`, which is how the taper is measured.
func _height_at(verts: Array, at_z: float) -> float:
	var lo := INF
	var hi := -INF
	for v in verts:
		if absf(v.z - at_z) <= 0.10:
			lo = minf(lo, v.y)
			hi = maxf(hi, v.y)
	if lo == INF:
		return 0.0
	return hi - lo
