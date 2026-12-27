extends SceneTree

# Rear suspension per motorcycle preset: the frame pivot plates and swingarm, the shock / rocker / link set, and where those
# sit against the rear tyre and the engine. Positions are chassis-local for the eyes and holes (the meta data), and world
# for the mesh vertices, which is the same frame here because the chassis sits at the drivetrain origin.
# Run: godot --headless --path . -s tests/unit/drivetrain/rear_suspension_test.gd

const SAMPLE_STEP := 0.1
const SPECIAL_LAYOUT := {
	"kawasaki_zx25r": "horizontal_back_link",
	"kawasaki_zx25r_se": "horizontal_back_link",
	"harley_sportster_883": "twin_shock",
	"yamaha_rd350": "frame_rocker",
	"ducati_panigale_v4": "frame_rocker",
	"kawasaki_h2r": "frame_rocker",
	"kawasaki_ninja_300": "frame_rocker",
}
const PLATES := ["PivotPlate-1", "PivotPlate1"]
const ARMS := ["Swingarm-1", "Swingarm1"]
const MONOSHOCK_PARTS := ["ShockBody", "ShockRod", "ShockSpring", "Rocker-1", "Rocker1", "LinkRod-1", "LinkRod1", "ShockCrossmember"]
const TWIN_PARTS := ["ShockBody-1", "ShockBody1", "ShockRod-1", "ShockRod1", "ShockSpring-1", "ShockSpring1"]
const SAMPLED_NAMES := ["Swingarm-1", "Swingarm1", "SwingarmBrace", "SwingarmBridge", "SwingarmYoke", "SwingarmPivot", "PivotPlate-1", "PivotPlate1"]
const SAMPLED_PREFIXES := ["Shock", "Rocker", "LinkRod", "LinkLug", "SwingarmLink"]

var _fails := 0
var _checks := 0
var _seen := {}


func check(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	for id in Presets.PRESETS:
		var preset_id := str(id)
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		if spec.vehicle_type == "car":
			continue
		var engine := EngineModel.new()
		root.add_child(engine)
		engine.build(spec)
		var box := engine.chassis_envelope()
		var dt := Drivetrain.new()
		root.add_child(dt)
		var countershaft := GearboxModel.countershaft_position(engine.crank_position(), spec)
		dt.build(Ground.Y, countershaft, Vector3(0, engine.highest_y() + 0.4, 0),
			maxf(0.85, maxf(absf(box.position.x), absf(box.end.x)) + 0.25), spec.abs_hardware(), box, spec, preset_id)
		await process_frame
		_seen[preset_id] = true
		var before := _fails
		_check_bike(preset_id, dt, box)
		print("%-24s %-20s %s" % [preset_id, str(dt._running_gear.rear_suspension),
			"PASS" if _fails == before else "FAIL (%d)" % (_fails - before)])
		dt.free()
		engine.free()
	for id in SPECIAL_LAYOUT:
		check(_seen.has(id), "%s is one of the presets under test" % id)
	print("RESULT: " + ("PASS" if _fails == 0 else "%d of %d failed" % [_fails, _checks]))
	quit(0 if _fails == 0 else 1)


func _check_bike(id: String, dt: Drivetrain, box: AABB) -> void:
	var chassis := dt.get_node_or_null("Chassis") as Node3D
	check(chassis != null, "%s: no Chassis node" % id)
	if chassis == null:
		return

	# 1. layout and the expected parts
	var want: String = SPECIAL_LAYOUT.get(id, "link")
	var layout := str(dt._running_gear.rear_suspension)
	check(layout == want, "%s: rear suspension is %s, expected %s" % [id, layout, want])
	var twin := want == "twin_shock"
	var single: bool = dt._single_sided_arm
	for part in ["PivotPlate-1", "PivotPlate1", "SwingarmPivot", "SwingarmYoke"]:
		check(_part(chassis, part) != null, "%s: %s is missing" % [id, part])
	var arm_count := 0
	for arm_name in ARMS:
		if _part(chassis, arm_name) != null:
			arm_count += 1
	var arms_want := 1 if single else 2
	check(arm_count == arms_want, "%s: %d swingarm arms, expected %d" % [id, arm_count, arms_want])
	var has_brace := _part(chassis, "SwingarmBrace") != null
	check(has_brace == (not single), "%s: SwingarmBrace present=%s on a single_sided=%s bike" % [id, has_brace, single])
	var parts: Array = TWIN_PARTS if twin else MONOSHOCK_PARTS
	for part in parts:
		check(_part(chassis, part) != null, "%s: %s is missing" % [id, part])
	if twin:
		check(_part(chassis, "Rocker1") == null, "%s: twin shock has a Rocker1" % id)
	else:
		check(_part(chassis, "ShockSpring1") == null, "%s: monoshock has a ShockSpring1" % id)

	# 2. plates, pivot bolt and arm clearance at the pivot
	var pivot_node := _part(chassis, "SwingarmPivot")
	if pivot_node == null:
		return
	var pivot := pivot_node.global_position
	var plate_outer := 0.0
	var plate_inner := INF
	for plate_name in PLATES:
		var plate := _part(chassis, plate_name)
		if plate == null:
			continue
		var low_outer := 0.0
		for v in _vertices(plate):
			if v.y <= pivot.y + (0.25 if dt._running_gear.windowed_swingarm else 0.5): # an outboard leg flares out just above the bolt
				low_outer = maxf(low_outer, absf(v.x))
				plate_inner = minf(plate_inner, absf(v.x))
		if dt._running_gear.windowed_swingarm:
			plate_outer = maxf(plate_outer, low_outer)
			continue # its legs stand outside the chain: _check_chain_window
		check(low_outer <= absf(dt._chain_x) - 0.1,
			"%s: %s reaches |x| %.2f at the pivot, the chain runs at %.2f" % [id, plate_name, low_outer, absf(dt._chain_x)])
		plate_outer = maxf(plate_outer, low_outer)
	var bolt := pivot_node.mesh as CylinderMesh
	var bolt_len: float = bolt.height if bolt != null else 0.0
	check(bolt_len >= 2.0 * plate_outer,
		"%s: pivot bolt %.2f long, needs %.2f to span the plates" % [id, bolt_len, 2.0 * plate_outer])
	if plate_inner < INF:
		for arm_name in ARMS:
			var arm := _part(chassis, arm_name)
			if arm == null:
				continue
			var worst := 0.0
			for v in _vertices(arm):
				if absf(v.z - pivot.z) < 0.3:
					worst = maxf(worst, absf(v.x))
			check(worst < plate_inner + 0.01,
				"%s: %s at the pivot reaches |x| %.2f, inside the plates' inner face %.2f" % [id, arm_name, worst, plate_inner])

	if dt._running_gear.windowed_swingarm:
		_check_chain_window(id, dt, chassis, pivot)

	# 3 and 5. tyre clearance, and nothing linkage-side ahead of the engine
	var tyre_hits := 0
	var tyre_first := "none"
	var ahead_hits := 0
	var samples := 0
	for node in chassis.get_children():
		var mesh := node as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		var mesh_name := str(mesh.name)
		var is_linkage := _starts_with_any(mesh_name, SAMPLED_PREFIXES)
		if not is_linkage and not SAMPLED_NAMES.has(mesh_name):
			continue
		for tri in _triangles(mesh):
			for p in _sample(tri):
				samples += 1
				if _in_tyre(p, dt):
					if tyre_hits == 0:
						tyre_first = "%s at %s" % [mesh_name, str(p)]
					tyre_hits += 1
				if is_linkage and p.z > box.position.z:
					ahead_hits += 1
	check(tyre_hits == 0, "%s: %d of %d sample points sit inside the rear tyre (first: %s)" % [id, tyre_hits, samples, tyre_first])
	check(ahead_hits == 0, "%s: %d linkage sample points are ahead of the engine (z > %.2f)" % [id, ahead_hits, box.position.z])

	# 4. connections
	if twin:
		for spring_name in ["ShockSpring-1", "ShockSpring1"]:
			var spring := _part(chassis, spring_name)
			if spring == null:
				continue
			var eyes: Array = spring.get_meta("eyes", [])
			check(eyes.size() == 2, "%s: %s has no top and bottom eye" % [id, spring_name])
			if eyes.size() != 2:
				continue
			var top: Vector3 = eyes[0]
			var bottom: Vector3 = eyes[1]
			check(top.y > bottom.y, "%s: %s top eye is not above its bottom eye" % [id, spring_name])
			check(absf(top.x) > dt._rear_half and absf(bottom.x) > dt._rear_half,
				"%s: %s eyes at |x| %.2f / %.2f are not outboard of the tyre (%.2f)" % [id, spring_name, absf(top.x), absf(bottom.x), dt._rear_half])
	else:
		var spring := _part(chassis, "ShockSpring")
		var rocker := _part(chassis, "Rocker1")
		var cross := _part(chassis, "ShockCrossmember")
		if spring != null and rocker != null and cross != null:
			var eyes: Array = spring.get_meta("eyes", [])
			var holes: Array = rocker.get_meta("holes", [])
			check(eyes.size() == 2 and holes.size() >= 2, "%s: shock eyes or Rocker1 holes missing" % id)
			if eyes.size() == 2 and holes.size() >= 2:
				var shock_hole: Vector3 = holes[1]
				var on_hole := -1
				for i in 2:
					var eye: Vector3 = eyes[i]
					if Vector2(eye.y, eye.z).distance_to(Vector2(shock_hole.y, shock_hole.z)) < 0.02:
						on_hole = i
				check(on_hole >= 0, "%s: neither shock eye sits on Rocker1's shock hole" % id)
				if holes.size() == 3:
					# which bolt is on the frame and which on the arm is what tells the layouts apart
					var turn: Vector3 = holes[0]
					var rod_hole: Vector3 = holes[2]
					var bolt_z := _part(chassis, "LinkRodBolt").position.z
					var arm_lug := _part(chassis, "SwingarmLinkLug1")
					var on_arm := turn if want != "frame_rocker" else _part(chassis, "LinkRodBolt").position
					var lug_gap := INF
					for v in _vertices(arm_lug):
						lug_gap = minf(lug_gap, Vector2(v.y - on_arm.y, v.z - on_arm.z).length())
					check(lug_gap < 0.06, "%s: the swingarm lug ends %.2f from the bolt it carries" % [id, lug_gap])
					if want == "frame_rocker":
						check(turn.z > shock_hole.z and turn.z > rod_hole.z, "%s: the rocker's frame bolt is not its front one" % id)
						check(bolt_z < rod_hole.z, "%s: the rods do not run back to the swingarm" % id)
					else:
						check(bolt_z > turn.z and bolt_z > rod_hole.z, "%s: the rods do not run forward to the frame" % id)
					if want == "horizontal_back_link":
						check(shock_hole.y > turn.y and shock_hole.z < turn.z and rod_hole.z > turn.z,
							"%s: the back-link rocker is not rod - arm - shock from front to rear" % id)
				if on_hole >= 0:
					var other: Vector3 = eyes[1 - on_hole]
					# the mount lug runs from the cross member on the frame out to the eye
					var lug := _part(chassis, "ShockLug1")
					var reach := INF
					if lug != null:
						var half: Vector3 = lug.quaternion * Vector3.UP * (lug.mesh as CylinderMesh).height * 0.5
						for end in [lug.position + half, lug.position - half]:
							reach = minf(reach, Vector2(other.y, other.z).distance_to(Vector2(end.y, end.z)))
						var root_end: Vector3 = lug.position - half
						check(absf(root_end.z - cross.position.z) < 0.02 or absf((lug.position + half).z - cross.position.z) < 0.02,
							"%s: the shock lug does not reach ShockCrossmember" % id)
					check(reach < 0.02, "%s: the other shock eye is %.2f from its mount lug" % [id, reach])


# The Yamaha R1's layout: the chain runs inside the frame's leg and through the arm, and its full section touches neither.
func _check_chain_window(id: String, dt: Drivetrain, chassis: Node3D, pivot: Vector3) -> void:
	var outer: float = dt._dims.outer_face
	for v in _vertices(_part(chassis, "PivotPlate1")):
		if v.y <= pivot.y + 0.5 and v.x < absf(dt._chain_x) + outer:
			check(false, "%s: the frame leg reaches in to x %.2f, over the chain" % [id, v.x])
			break
	check(_part(chassis, "ChainSlider").get_aabb().get_center().x * dt._chain_x > 0.0, "%s: the chain slider is not on the chain's side" % id)
	var links: Array = dt._link_points
	for part_name in ["Swingarm1", "ChainSlider", "PivotPlate1", "SwingarmBrace", "SwingarmBridge", "LinkCrossmember", "RearsetBoss1", "RearsetBossUpper1"]:
		var part := _part(chassis, part_name)
		if part == null:
			part = dt.find_child(part_name, true, false) as MeshInstance3D
		check(part != null, "%s: %s is missing" % [id, part_name])
		if part == null:
			continue
		var solid := part.mesh.generate_triangle_mesh()
		var to_part := part.global_transform.affine_inverse()
		var hits := 0
		for i in links.size():
			for x: float in [-outer, 0.0, outer]:
				for y: float in [-0.07, 0.07]: # half a 525 side plate's height
					var shift := Vector3(x, y, 0.0)
					if not solid.intersect_segment(to_part * (links[i] + shift), to_part * (links[(i + 1) % links.size()] + shift)).is_empty():
						hits += 1
		check(hits == 0, "%s: the chain passes through %s (%d hits)" % [id, part_name, hits])


func _part(chassis: Node, node_name: String) -> MeshInstance3D:
	return chassis.get_node_or_null(node_name) as MeshInstance3D


func _starts_with_any(text: String, prefixes: Array) -> bool:
	for prefix in prefixes:
		if text.begins_with(prefix):
			return true
	return false


# World-space vertices of every surface.
func _vertices(mesh: MeshInstance3D) -> Array:
	var out := []
	if mesh.mesh == null:
		return out
	for s in mesh.mesh.get_surface_count():
		var verts: PackedVector3Array = mesh.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for v in verts:
			out.append(mesh.global_transform * v)
	return out


# World-space triangles, indexed or unindexed.
func _triangles(mesh: MeshInstance3D) -> Array:
	var out := []
	for s in mesh.mesh.get_surface_count():
		if mesh.mesh is ArrayMesh and (mesh.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arrays := mesh.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index = arrays[Mesh.ARRAY_INDEX]
		var count: int = index.size() if index != null else verts.size()
		for t in range(0, count - 2, 3):
			var i0: int = index[t] if index != null else t
			var i1: int = index[t + 1] if index != null else t + 1
			var i2: int = index[t + 2] if index != null else t + 2
			out.append([mesh.global_transform * verts[i0], mesh.global_transform * verts[i1], mesh.global_transform * verts[i2]])
	return out


# Barycentric grid over one triangle, spaced at most SAMPLE_STEP along each edge.
func _sample(tri: Array) -> Array:
	var a: Vector3 = tri[0]
	var b: Vector3 = tri[1]
	var c: Vector3 = tri[2]
	var edge := maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
	var n := maxi(1, ceili(edge / SAMPLE_STEP))
	var out := []
	for i in range(n + 1):
		for j in range(n + 1 - i):
			out.append(a + (b - a) * (float(i) / n) + (c - a) * (float(j) / n))
	return out


func _in_tyre(p: Vector3, dt: Drivetrain) -> bool:
	return absf(p.x) < dt._rear_half - 0.01 \
		and Vector2(p.y - dt.rear_axle.y, p.z - dt.rear_axle.z).length() < dt._rear_tire_radius + 0.1
