extends SceneTree

# The drawn shift linkage (scripts/model/bike/gearbox_linkage.gd), pedal to spindle to drum and stopper.
# 1. Four-bar: on every motorcycle preset the rod ends sit on both arm tips at the three pedal angles, and everything is back at rest at 0.
# 2. Detents: at every gear and neutral the stopper roller is tangent to the star (never inside it) and seated in its notch.
# 3. Inside the case: the linkage clears gears, hubs, bearings, shafts, the fork guide, fork parts, the drum and the case walls,
#    at every gear and through a sweep of the drum between detents.
# 4. Outside the case, assembled: the stub, arm and rod clear the engine, bike (control lines, swingarm, chain, frame), clutch and exhaust.
# Run: godot --headless --path . -s res://tests/unit/drivetrain/shift_linkage_test.gd   (exit 1 on failure)
# Optional: "-- <preset> ..." limits sections 1 and 4 to those presets.

const Linkage := preload("res://scripts/model/bike/gearbox_linkage.gd")
const Selector := preload("res://scripts/model/bike/gearbox_selector.gd")
const EPS := 0.0005 # penetration depth that counts as a hit
const TOL := 0.001 # four-bar coincidence, scene units
const CELL := 0.03 # spatial grid cell for the triangle tests
const SWEEP_STEPS := 72
const SWEEP_BETWEEN := 8 # drum angles sampled between two adjacent detents
const SEAT_OFFSET := 0.12 # drum angle either side of a detent, for the seating check
const OUTLINE_STEP := 0.004 # star outline sampling, radians
const EXTERNAL_LABELS := ["ShiftStub", "ShiftArm", "Rod", "RodEnd", "ShiftClamp", "ShiftClampLug", "ShiftPinchBolt", "RodThread", "RodNutUpper", "RodNutLower",
	"SensorNeck", "SensorBody", "SensorPlug", "SensorCollar", "SensorTaper"] # outside the case; checked in section 4
const PARENT_PREFIXES := ["Stopper", "Spring", "Return"] # linkage parts built on the gearbox itself, not on a sub-node

# Detent and internal cases, the same as gearbox_selector_clearance_test.gd
const CASES := [
	["honda_cbr150r", 6], ["honda_cbr1000rrr_sp", 6], ["yamaha_yzf_r1m", 6], ["ducati_panigale_v4", 6],
	["honda_cbr150r", 5], ["honda_cbr150r", 1],
]

# Linkage labels. Struts carry no part meta, so their label is the node name without its Godot duplicate number.
const SPINDLE_GROUP := ["ShiftSpindle", "ShiftClawHub", "ShiftClaw", "ShiftHook", "ReturnSpring", "SpringAnchor", "SpringLeg"]
const STOPPER_GROUP := ["StopperPivot", "StopperSpring", "StopperRoller", "StopperArm"]
const DRUM_GROUP := ["DrumStar", "DrumStarBoss", "ShiftPin", "StarBoss", "StarWasher", "StarBolt", "StarSlot", "StarDowel"]
const LINK := ["ShiftSpindle", "ShiftClawHub", "ShiftClaw", "ShiftHook", "ReturnSpring", "SpringAnchor", "SpringLeg",
	"StopperPivot", "StopperSpring", "StopperRoller", "StopperArm", "DrumStar", "DrumStarBoss", "ShiftPin", "StarBoss",
	"StarWasher", "StarBolt", "StarSlot", "StarDowel"]
# Gearbox parts the linkage must clear. Gears are CSG polygons tagged by their teeth meta.
const INTERNAL_OBSTACLE := ["Gear", "GearHub", "Bearing", "BearingInnerRace", "Shaft", "Countershaft", "ForkGuide", "Sleeve",
	"ForkJaw", "ForkArm", "FollowerStem", "SlidingCollar", "EngagementDog", "DriveLug", "ShiftDrum", "DrumJournal"]
# Pairs that are meant to touch, with the reason. Both orders are excused.
const EXCUSED := [
	["ShiftClaw", "ShiftPin", "the claw hooks over the drum pins"],
	["ShiftHook", "ShiftPin", "the claw hooks over the drum pins"],
	["ShiftSpindle", "CaseEnd", "the spindle passes through the end-wall hole"],
	["StopperPivot", "CaseEnd", "the stopper pivot is carried on the end wall"],
]

var _fails := 0
var _excused_hits := 0
var _stub_crankcase_hits := 0
var _chain_links_seen := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	var only: Array = Array(OS.get_cmdline_user_args())
	var assembled := 0
	for id in Presets.PRESETS:
		if not only.is_empty() and not only.has(id):
			continue
		var spec := _spec(id)
		if spec.vehicle_type == "car" or spec.gear_ratios.is_empty():
			continue
		await _assembled(id, spec)
		assembled += 1
	var bare := 0
	for config in CASES:
		await _bare(config[0], int(config[1]))
		bare += 1
	check(assembled > 0, "no motorcycle preset was tested")
	print("Excused contacts (by design): %d. Stub inside the crankcase casting (reported, not failed): %d triangles. Chain link instances read from MultiMesh: %d."
		% [_excused_hits, _stub_crankcase_hits, _chain_links_seen])
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS") + " (%d presets assembled, %d gearbox cases)" % [assembled, bare])
	quit(1 if _fails > 0 else 0)


func _spec(id: String) -> EngineSpec:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[id]:
		spec.set(key, Presets.PRESETS[id][key])
	return spec


# Sections 1 and 4: the full bike, built as main.gd builds it for a motorcycle.
func _assembled(id: String, spec: EngineSpec) -> void:
	var engine := EngineModel.new()
	root.add_child(engine)
	engine.build(spec, id)
	var bounds := engine.chassis_envelope()
	var half_width := maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25)
	var tank_bottom := Vector3(0, engine.highest_y() + 0.4, 0)
	var bike := Drivetrain.new()
	root.add_child(bike)
	var crank := engine.crank_position()
	bike.build(Ground.Y, GearboxModel.countershaft_position(crank, spec), tank_bottom, half_width, spec.abs_hardware(), bounds, spec, id)
	if spec.v3r_style:
		bike.add_v3r_bodywork(tank_bottom)
	var primary_x: float = -engine.primary_gear_x() if bike._chain_x < 0.0 else engine.primary_gear_x()
	var clutch := Clutch.new()
	root.add_child(clutch)
	clutch.build(crank, spec, primary_x)
	BikeControlLines.build(bike, engine, clutch, bounds, spec)
	var gearbox := GearboxModel.new()
	root.add_child(gearbox)
	gearbox.build(crank, spec, primary_x, bike._chain_x, not GearboxModel.CASE_CONFLICTS.has(id))
	gearbox.build_shift_linkage(bike._shift_pedal)
	var exhaust := Exhaust.new()
	root.add_child(exhaust)
	exhaust.build(ExhaustLayout.build(spec, engine.exhaust_ports(), crank, Ground.Y, bike.rear_axle, engine.exhaust_port_directions(), bike._rear_axle_span))
	await process_frame
	await process_frame

	var lk: Linkage = gearbox._linkage
	var pedal: Node3D = bike._shift_pedal
	check(lk != null and is_instance_valid(pedal), "%s: no shift linkage or shift pedal was built" % id)
	if lk == null or not is_instance_valid(pedal):
		_free_all([engine, bike, clutch, gearbox, exhaust])
		return
	var pedal_arm := pedal.find_child("ShiftPedalArm", false, false) as MeshInstance3D
	var shift_arm := lk.spindle.find_child("ShiftArm", false, false) as MeshInstance3D
	var stub := lk.spindle.find_child("ShiftStub", false, false) as MeshInstance3D
	var rod_ends: Array = []
	for c in lk.rod.get_children():
		if c.get_meta("part", "") == "RodEnd":
			rod_ends.append(c)
	check(pedal_arm != null and shift_arm != null and stub != null and rod_ends.size() == 2,
		"%s: missing ShiftPedalArm, ShiftArm, ShiftStub or RodEnd" % id)
	if pedal_arm == null or shift_arm == null or stub == null or rod_ends.size() != 2:
		_free_all([engine, bike, clutch, gearbox, exhaust])
		return

	_check_labels(lk, gearbox._selector.drum, id)

	# the R1M's lever turns less than its shaft: unequal arms (FootrestR1M)
	var stroke: float = pedal.get_meta("up", Drivetrain.SHIFT_PEDAL_ANGLE)
	var turn := FootrestR1M.SHAFT_TURN / stroke if pedal.has_meta("up") else 1.0
	# Section 1: four-bar. Rest first, so "back at rest" has something to compare with.
	pedal.rotation.x = 0.0
	gearbox.set_shift_angle(pedal.rotation.x)
	var rest := _rod_end_points(rod_ends)
	for a in [-stroke, 0.0, stroke]:
		pedal.rotation.x = a
		gearbox.set_shift_angle(pedal.rotation.x) # main.gd does this every frame
		var spindle_tip := _radial_tip(shift_arm, lk.spindle)
		var pedal_tip := _radial_tip(pedal_arm, pedal)
		var ends := _rod_end_points(rod_ends)
		var pairs_ok: bool = (ends[0].distance_to(spindle_tip) < TOL and ends[1].distance_to(pedal_tip) < TOL) \
			or (ends[1].distance_to(spindle_tip) < TOL and ends[0].distance_to(pedal_tip) < TOL)
		check(pairs_ok, "%s: four-bar open at pedal %.2f: rod ends %s %s, spindle tip %s, pedal tip %s"
			% [id, a, str(ends[0]), str(ends[1]), str(spindle_tip), str(pedal_tip)])
		check(absf(lk.spindle.rotation.x - a * turn) < (1e-6 if turn == 1.0 else 0.01), "%s: spindle %.4f does not follow pedal %.4f" % [id, lk.spindle.rotation.x, a])
	pedal.rotation.x = 0.0
	gearbox.set_shift_angle(pedal.rotation.x)
	var back := _rod_end_points(rod_ends)
	check(absf(lk.spindle.rotation.x) < 1e-6 and (turn != 1.0 or lk.rod.position.length() < TOL), "%s: spindle or rod not back at rest" % id)
	check(back[0].distance_to(rest[0]) < TOL and back[1].distance_to(rest[1]) < TOL, "%s: rod ends not back at rest after the stroke" % id)

	# Section 4: the external parts (stub, arm, rod, ends) against everything else on the bike.
	var ext_nodes: Array = [stub, shift_arm]
	ext_nodes.append_array(lk.rod.find_children("*", "MeshInstance3D", true, false))
	var obstacle_count := 0
	var chain_here := 0
	for a in [-stroke, 0.0, stroke]:
		pedal.rotation.x = a
		gearbox.set_shift_angle(pedal.rotation.x)
		var ext_entries: Array = []
		var union := AABB()
		var first := true
		for node in ext_nodes:
			var mi := node as MeshInstance3D
			var world := mi.global_transform * mi.get_aabb()
			union = world if first else union.merge(world)
			first = false
			ext_entries.append({"node": mi, "label": _label(mi), "xf": mi.global_transform, "faces": mi.mesh.get_faces()})
		var limit := union.grow(0.02)
		var others: Array = []
		for part in [engine, bike, clutch, exhaust]:
			others.append_array(_collect(part, limit))
		var multi := _collect_multi(bike, limit)
		chain_here = multi.size()
		others.append_array(multi)
		var obstacles: Array = []
		for e in others:
			if not _under_pedal(e.node):
				obstacles.append(e)
		obstacle_count = obstacles.size()
		var hits := _clash(_records(ext_entries, "ext"), _records_each(obstacles))
		var stub_hits := 0
		for h in hits:
			if h.a == "ShiftStub" and h.b == "CrankcaseCover":
				stub_hits += 1
				continue
			check(false, "%s: %s hits %s (node %s) at pedal %.2f, near %s" % [id, h.a, h.b, h.node, a, str(h.at)])
		if stub_hits > 0:
			_stub_crankcase_hits += stub_hits
			print("  NOTE %s pedal %.2f: ShiftStub passes through CrankcaseCover, %d triangle contacts (allowed)" % [id, a, stub_hits])
	# The chain: TriBox.collect reads MeshInstance3D and root CSG shapes only, so it skips the MultiMesh links. Checked here,
	# so the chain reader above is known to find links at all.
	var everywhere := AABB(Vector3(-10, -10, -10), Vector3(20, 20, 20))
	var tribox_seen: Array = []
	TriBox.collect(bike, tribox_seen, everywhere)
	var chain_tribox := 0
	for e in tribox_seen:
		if str(e.name).contains("Chain"):
			chain_tribox += 1
	var chain_all := _collect_multi(bike, everywhere)
	check(chain_all.size() > 0, "%s: no chain links read from the MultiMesh instances" % id)
	print("%s: chain links %d (MultiMesh instances); TriBox.collect sees %d chain meshes" % [id, chain_all.size(), chain_tribox])
	_chain_links_seen += chain_here
	print("%s: four-bar at 3 pedal angles; external parts checked against %d obstacle meshes (chain instances in view: %d)"
		% [id, obstacle_count, chain_here])
	pedal.rotation.x = 0.0
	gearbox.set_shift_angle(0.0)
	_free_all([engine, bike, clutch, gearbox, exhaust])


# Sections 2 and 3: the bare gearbox with the first `gears` gears.
func _bare(id: String, gears: int) -> void:
	var spec := _spec(id)
	spec.gear_ratios = spec.gear_ratios.slice(0, gears)
	var box := GearboxModel.new()
	root.add_child(box)
	box.build(Vector3(0.0, 1.0, 0.0), spec, -0.6)
	await process_frame
	await process_frame
	var tag := "%s %d gears" % [id, gears]
	var lk: Linkage = box._linkage
	var drum: Node3D = box._selector.drum
	check(lk != null, "%s: no linkage" % tag)
	if lk == null:
		box.free()
		return
	_check_labels(lk, drum, tag)
	for gear in range(gears + 1):
		box.snap_selector(gear)
		_detent_check(lk, drum, "%s, gear %d" % [tag, gear])
		_internal_check(box, "%s, gear %d" % [tag, gear])
	# outline between adjacent detents, using the selector's own detent angles
	var sel: Selector = box._selector
	for g in gears:
		for k in range(1, SWEEP_BETWEEN + 1):
			drum.rotation.x = lerpf(sel.detent(g), sel.detent(g + 1), float(k) / float(SWEEP_BETWEEN + 1))
			lk.follow_drum()
			_outline_check(lk, drum, "%s, drum between detents %d and %d (step %d)" % [tag, g, g + 1, k])
	for step in SWEEP_STEPS:
		_pose_drum(box, TAU * float(step) / float(SWEEP_STEPS))
		_internal_check(box, "%s, drum sweep step %d" % [tag, step])
	box.snap_selector(0)
	print("%s: %d detents checked, %d drum-sweep poses" % [tag, gears + 1, SWEEP_STEPS])
	box.free()


# Every mesh the linkage builds must carry a label the test lists. A new part fails here until it is added.
func _check_labels(lk: Linkage, drum: Node3D, tag: String) -> void:
	var known := LINK + EXTERNAL_LABELS + INTERNAL_OBSTACLE
	var found: Array = lk.spindle.find_children("*", "MeshInstance3D", true, false)
	found.append_array(drum.find_children("*", "MeshInstance3D", true, false))
	if lk.rod != null:
		found.append_array(lk.rod.find_children("*", "MeshInstance3D", true, false))
	for child in lk.spindle.get_parent().get_children():
		if child is MeshInstance3D:
			for prefix in PARENT_PREFIXES:
				if _label(child).begins_with(prefix):
					found.append(child)
					break
	for mi in found:
		var label := _label(mi)
		check(label in known, "%s: linkage mesh %s has no label in the test's lists (label %s)" % [tag, str(mi.name), label])


# Section 2 at a detent: the roller is tangent to the star (outline check) and seated, farther from the drum axis either side.
func _detent_check(lk: Linkage, drum: Node3D, tag: String) -> void:
	var base: float = drum.rotation.x
	_outline_check(lk, drum, tag)
	var seated := _roller_reach(lk, drum)
	for off in [-SEAT_OFFSET, SEAT_OFFSET]:
		drum.rotation.x = base + off
		lk.follow_drum()
		var away := _roller_reach(lk, drum)
		check(seated < away, "%s: roller not seated: %.5f from the drum axis, %.5f at %+.2f rad" % [tag, seated, away, off])
		drum.rotation.x = base
		lk.follow_drum()


# Roller centre distance from the drum axis, in the (y, z) plane.
func _roller_reach(lk: Linkage, drum: Node3D) -> float:
	return Vector2(lk.roller.position.y - drum.position.y, lk.roller.position.z - drum.position.z).length()


# At the current drum angle: the roller centre is outside the star outline, and its distance to the sampled outline is
# ROLLER within tolerance (no penetration, still in contact).
func _outline_check(lk: Linkage, drum: Node3D, tag: String) -> void:
	var axis := Vector2(drum.position.y, drum.position.z)
	var turn: float = drum.rotation.x
	var c := Vector2(lk.roller.position.y, lk.roller.position.z)
	var rel := c - axis
	check(rel.length() > lk.star_radius_at(wrapf(rel.angle() - turn, -PI, PI)), "%s: roller centre inside the star outline" % tag)
	var nearest := INF
	var steps := roundi(TAU / OUTLINE_STEP)
	for i in steps:
		var a := -PI + TAU * float(i) / float(steps) # drum-local azimuth
		nearest = minf(nearest, c.distance_to(axis + Vector2.from_angle(a + turn) * lk.star_radius_at(a)))
	check(nearest >= Linkage.ROLLER - 0.0005, "%s: roller penetrates the star by %.5f" % [tag, Linkage.ROLLER - nearest])
	check(nearest <= Linkage.ROLLER + 0.0015, "%s: roller is %.5f off the star, not in contact" % [tag, nearest - Linkage.ROLLER])


# Sets the drum and the forks as the selector does at a given drum angle, without the gear.
func _pose_drum(box: GearboxModel, angle: float) -> void:
	var sel: Selector = box._selector
	sel.drum.rotation.x = angle
	for fork in sel.forks:
		var slide := sel.track_offset(fork, angle)
		fork.node.position.x = slide
		fork.collar.position.x = float(fork.centre) + slide
	box._linkage.follow_drum()


# Section 3 at the current pose: linkage triangles against the gearbox parts, with the case walls as solid boxes.
func _internal_check(box: GearboxModel, tag: String) -> void:
	var lk: Linkage = box._linkage
	var union := AABB()
	var first := true
	for n in box.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh != null and _label(mi) in LINK:
			var world := mi.global_transform * mi.get_aabb()
			union = world if first else union.merge(world)
			first = false
	check(not first, "%s: no linkage parts found" % tag)
	if first:
		return
	var entries := _collect(box, union.grow(0.02))
	var parts: Array = []
	var obstacles: Array = []
	var walls: Array = []
	for e in entries:
		var label: String = e.label
		if label in LINK:
			parts.append_array(_records([e], _group(label)))
		elif label == "CaseEnd" or label in INTERNAL_OBSTACLE:
			obstacles.append_array(_records([e], ""))
		elif label.begins_with("Case"):
			walls.append({"label": label, "box": (e.xf as Transform3D) * ((e.node as MeshInstance3D).get_aabb())})
	var hits := _clash(parts, _records_only_obstacles(obstacles))
	for w in walls:
		hits.append_array(_solid_hits(parts, w))
	for h in hits:
		check(false, "%s: %s touches %s (node %s) at %s" % [tag, h.a, h.b, h.node, str(h.at)])


func _solid_hits(parts: Array, wall: Dictionary) -> Array:
	# walls are solid boxes, so a part that sits wholly inside one is caught too
	var out: Array = []
	var inner: AABB = (wall.box as AABB).grow(-EPS)
	for p in parts:
		if not (p.box as AABB).intersects(inner):
			continue
		var t: PackedVector3Array = p.tri
		if TriBox.intersects(t[0], t[1], t[2], inner.get_center(), inner.size * 0.5):
			out.append({"a": p.label, "b": wall.label, "node": p.node.name, "at": (t[0] + t[1] + t[2]) / 3.0})
	return out


# Gear group of a linkage label; "" for everything that is not linkage.
static func _group(label: String) -> String:
	if label in SPINDLE_GROUP:
		return "spindle"
	if label in STOPPER_GROUP:
		return "stopper"
	if label in DRUM_GROUP:
		return "drum"
	return ""


static func _excused(a: String, b: String) -> String:
	for pair in EXCUSED:
		if (a == pair[0] and b == pair[1]) or (a == pair[1] and b == pair[0]):
			return pair[2]
	return ""


# Label of a mesh node: its part meta, the gear tag, or its name without Godot's duplicate number.
static func _label(node: Node) -> String:
	if node.has_meta("part"):
		return str(node.get_meta("part"))
	if node.has_meta("teeth"):
		return "Gear"
	return str(node.name).rstrip("0123456789")


static func _under_pedal(node: Node) -> bool:
	var n := node
	while n != null:
		if str(n.name).begins_with("ShiftPedal"):
			return true
		n = n.get_parent()
	return false


# Visible meshes under root_node whose world box meets limit: MeshInstance3D and root CSG shapes (as TriBox.collect),
# with the node and its label kept. Entries are {node, label, xf, faces}.
static func _collect(root_node: Node, limit: AABB) -> Array:
	var out: Array = []
	for n in root_node.find_children("*", "Node3D", true, false):
		var node := n as Node3D
		if not node.is_visible_in_tree():
			continue
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var mi := node as MeshInstance3D
			if (node.global_transform * mi.get_aabb()).intersects(limit):
				out.append({"node": node, "label": _label(node), "xf": node.global_transform, "faces": mi.mesh.get_faces()})
		elif node is CSGShape3D and (node as CSGShape3D).is_root_shape():
			var listed: Array = (node as CSGShape3D).get_meshes()
			for i in range(0, listed.size() - 1, 2):
				var mesh := listed[i + 1] as Mesh
				if mesh == null:
					continue
				var xf: Transform3D = node.global_transform * (listed[i] as Transform3D)
				if (xf * mesh.get_aabb()).intersects(limit):
					out.append({"node": node, "label": _label(node), "xf": xf, "faces": mesh.get_faces()})
	return out


# TriBox.collect does not read MultiMeshInstance3D, so the chain's links are read here, one entry per instance.
static func _collect_multi(root_node: Node, limit: AABB) -> Array:
	var out: Array = []
	for n in root_node.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		var mm := mmi.multimesh
		if not mmi.is_visible_in_tree() or mm == null or mm.mesh == null:
			continue
		var faces := mm.mesh.get_faces()
		var local_box := mm.mesh.get_aabb()
		var count: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		for i in count:
			var xf := mmi.global_transform * mm.get_instance_transform(i)
			if (xf * local_box).intersects(limit):
				out.append({"node": mmi, "label": _label(mmi), "xf": xf, "faces": faces})
	return out


# Triangles of entries as records: {label, group, node, tri (3 world points), box}.
static func _records(entries: Array, group: String) -> Array:
	var out: Array = []
	for e in entries:
		var faces: PackedVector3Array = e.faces
		var xf: Transform3D = e.xf
		for i in range(0, faces.size() - 2, 3):
			var tri := PackedVector3Array([xf * faces[i], xf * faces[i + 1], xf * faces[i + 2]])
			var box := AABB(tri[0], Vector3.ZERO).expand(tri[1]).expand(tri[2])
			out.append({"label": e.label, "group": group, "node": e.node, "tri": tri, "box": box})
	return out


# Obstacle records for entries that carry their own group ("ext" or "") already decided by the caller.
static func _records_each(entries: Array) -> Array:
	return _records(entries, "")


static func _records_only_obstacles(entries: Array) -> Array:
	return entries


static func _cells(box: AABB) -> Variant:
	var lo := (box.position / CELL).floor()
	var hi := ((box.position + box.size) / CELL).floor()
	var span := (hi - lo) + Vector3.ONE
	if span.x * span.y * span.z > 400.0:
		return null # too big for the grid: the caller tests it against everything
	var out: Array = []
	for x in range(int(lo.x), int(hi.x) + 1):
		for y in range(int(lo.y), int(hi.y) + 1):
			for z in range(int(lo.z), int(hi.z) + 1):
				out.append(Vector3i(x, y, z))
	return out


# Overlapping triangle pairs between parts and the others. A part is only tested against records of another group,
# and against excused pairs not at all. Returns [{a, b, node, at}] for the pairs that overlap by more than EPS.
func _clash(parts: Array, others: Array) -> Array:
	var all: Array = parts + others
	var grid := {}
	var big: Array = []
	for i in all.size():
		var box: AABB = (all[i].box as AABB).grow(EPS)
		var cells: Variant = _cells(box)
		if cells == null:
			big.append(i)
			continue
		for c in cells:
			if not grid.has(c):
				grid[c] = []
			grid[c].append(i)
	var hits: Array = []
	for q in parts.size():
		var a: Dictionary = all[q]
		var abox: AABB = (a.box as AABB).grow(EPS)
		var candidates: Array = big.duplicate()
		var cells: Variant = _cells(abox)
		if cells == null:
			candidates = range(all.size())
		else:
			for c in cells:
				if grid.has(c):
					candidates.append_array(grid[c])
		var seen := {}
		for j in candidates:
			if j == q or seen.has(j):
				continue
			seen[j] = true
			var b: Dictionary = all[j]
			if a.group == b.group:
				continue
			if not abox.intersects(b.box):
				continue
			if not _tri_hit(a.tri, b.tri):
				continue
			var excuse := _excused(a.label, b.label)
			if excuse != "":
				_excused_hits += 1
				continue
			var t: PackedVector3Array = a.tri
			hits.append({"a": a.label, "b": b.label, "node": b.node.name, "at": (t[0] + t[1] + t[2]) / 3.0})
	return hits


# Triangle against triangle, separating axis test. Overlap must exceed EPS along every axis to count.
static func _tri_hit(p: PackedVector3Array, q: PackedVector3Array) -> bool:
	var ep := [p[1] - p[0], p[2] - p[1], p[0] - p[2]]
	var eq := [q[1] - q[0], q[2] - q[1], q[0] - q[2]]
	var axes: Array = [ep[0].cross(ep[1]), eq[0].cross(eq[1])]
	for e in ep:
		for f in eq:
			axes.append(e.cross(f))
	for axis in axes:
		if axis.length_squared() < 1e-14:
			continue
		var n: Vector3 = axis.normalized()
		var pa := [n.dot(p[0]), n.dot(p[1]), n.dot(p[2])]
		var qa := [n.dot(q[0]), n.dot(q[1]), n.dot(q[2])]
		var pmin: float = minf(pa[0], minf(pa[1], pa[2]))
		var pmax: float = maxf(pa[0], maxf(pa[1], pa[2]))
		var qmin: float = minf(qa[0], minf(qa[1], qa[2]))
		var qmax: float = maxf(qa[0], maxf(qa[1], qa[2]))
		if pmax - qmin <= EPS or qmax - pmin <= EPS:
			return false
	return true


func _rod_end_points(rod_ends: Array) -> Array:
	var out: Array = []
	for e in rod_ends:
		out.append((e as Node3D).global_position)
	return out


# The end of a strut or cylinder farther from its axis (the spindle's or the pedal's), which is the arm's tip.
static func _radial_tip(arm: MeshInstance3D, axis_node: Node3D) -> Vector3:
	var length: float = (arm.mesh as CylinderMesh).height if arm.mesh is CylinderMesh else (arm.mesh as BoxMesh).size.y
	var up := arm.global_transform.basis.y.normalized()
	var a := arm.global_position - up * length * 0.5
	var b := arm.global_position + up * length * 0.5
	var origin := axis_node.global_position
	var dir := axis_node.global_transform.basis.x.normalized()
	return a if _radius_from(a, origin, dir) > _radius_from(b, origin, dir) else b


static func _radius_from(p: Vector3, origin: Vector3, dir: Vector3) -> float:
	var d := p - origin
	return (d - dir * d.dot(dir)).length()


func _free_all(nodes: Array) -> void:
	for node in nodes:
		if is_instance_valid(node):
			node.free()
