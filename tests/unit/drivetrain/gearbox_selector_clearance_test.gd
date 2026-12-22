extends SceneTree

# Check the clearances of the selector, shafts, and case, and the driven lugs at each detent.
# Run: godot --headless --path . -s res://tests/unit/drivetrain/gearbox_selector_clearance_test.gd   (exit 1 on failure)

const CASES := [
	["honda_cbr150r", 6], ["honda_cbr1000rrr_sp", 6], ["yamaha_yzf_r1m", 6], ["ducati_panigale_v4", 6],
	["honda_cbr150r", 5], ["honda_cbr150r", 1],
]
const EPS := 0.0005

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _world_box(node: Node3D) -> AABB:
	var box: AABB
	if node is MeshInstance3D:
		box = (node as MeshInstance3D).get_aabb()
	elif node is CSGShape3D:
		box = (node as CSGShape3D).get_aabb()
	return node.global_transform * box


func _touch(a: AABB, b: AABB) -> bool:
	return a.grow(EPS).intersects(b)


func _overlap(a: AABB, b: AABB) -> bool:
	return a.grow(-EPS).intersects(b.grow(-EPS))


func _init() -> void:
	await process_frame
	for config in CASES:
		var id: String = config[0]
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		spec.gear_ratios = spec.gear_ratios.slice(0, int(config[1]))
		var box := GearboxModel.new()
		root.add_child(box)
		box.build(Vector3(0.0, 1.0, 0.0), spec, -0.6)
		await process_frame
		await process_frame
		var gears := spec.gear_ratios.size()
		var guide := _world_box(box._selector.guide)
		var shafts: Array[AABB] = []
		var rotating: Array[AABB] = [] # gears, hubs and bearings
		var hubs := 0
		var bearings := 0
		for c in box.get_children():
			if c is CSGPolygon3D and c.has_meta("teeth") and not (c == box._primary_crank or c == box._primary_clutch):
				rotating.append(_world_box(c))
			elif c.get_meta("part", "") == "GearHub": # Godot renames duplicate names, so parts carry a tag
				rotating.append(_world_box(c))
				hubs += 1
			elif c.get_meta("part", "") == "Bearing":
				rotating.append(_world_box(c))
				bearings += 1
			elif c.name == "Shaft" or c.name == "Countershaft":
				shafts.append(_world_box(c))
		check(hubs == 2 * gears, "%s: %d hubs for %d gear pairs" % [id, hubs, gears])
		check(bearings == 4, "%s: %d bearings (want 2 per shaft)" % [id, bearings])
		# the case: four walls round the gears, two end walls that hold the bearings
		var walls: Array[AABB] = []
		var ends: Array[AABB] = []
		for c in box.get_children():
			var kind: String = c.get_meta("part", "")
			if kind == "CaseEnd":
				ends.append(_world_box(c))
			elif kind.begins_with("Case"):
				walls.append(_world_box(c))
		check(walls.size() == 4 and ends.size() == 2, "%s: the case has %d walls and %d end walls (want 4 and 2)" % [id, walls.size(), ends.size()])
		var all_case: Array[AABB] = walls + ends
		for t in rotating + shafts:
			for wall in walls:
				if _overlap(t, wall):
					check(false, "%s: a gear, hub, bearing or shaft overlaps a case wall at %s" % [id, str(t)])
		for c in box.get_children():
			if c is CSGPolygon3D or c.get_meta("part", "") == "GearHub":
				for e in ends:
					if _overlap(_world_box(c), e):
						check(false, "%s: a gear or hub overlaps a case end wall at %s" % [id, str(_world_box(c))])
		for primary in [box._primary_crank, box._primary_clutch]:
			for part in all_case:
				if _overlap(_world_box(primary), part):
					check(false, "%s: a primary gear overlaps the case at %s" % [id, str(_world_box(primary))])
		# every bearing sits in an end-wall hole: its centre is within the wall's thickness
		for c in box.get_children():
			if c.get_meta("part", "") == "Bearing":
				var inside := false
				for e in ends:
					inside = inside or (e.position.x - EPS <= (c as Node3D).position.x and (c as Node3D).position.x <= e.end.x + EPS)
				check(inside, "%s: a bearing is not seated in an end wall" % id)
		var selector := box._selector
		check(selector.forks.size() == ceili(gears * 0.5), "%s: unexpected number of forks" % id)
		for gear in range(gears + 1):
			box.snap_selector(gear)
			check(is_equal_approx(selector.drum.rotation.x, selector.detent(gear)), "%s: missed detent %d" % [id, gear])
			for fork in selector.forks:
				var want := 0.0
				if gear != 0 and gear == int(fork.left):
					want = -GearboxModel.Selector.STROKE
				elif gear != 0 and gear == int(fork.right):
					want = GearboxModel.Selector.STROKE
				check(is_equal_approx(fork.node.position.x, want), "%s: wrong fork throw at %d" % [id, gear])
				check(is_equal_approx(fork.collar.position.x - float(fork.centre), want), "%s: collar left its fork" % id)
				var sleeve := _world_box(fork.node.get_node("Sleeve"))
				check(_touch(sleeve, guide), "%s: fork sleeve left guide" % id)
				for part in fork.node.get_children():
					var b := _world_box(part)
					for t in rotating + all_case:
						check(not _overlap(b, t), "%s: fork contacts gear, hub, bearing, or case at gear %d" % [id, gear])
				var jaw: MeshInstance3D = fork.node.get_node("ForkJaw")
				var jaw_vertices: PackedVector3Array = jaw.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				for p in jaw_vertices:
					check(Vector2(p.x, p.z).length() > GearboxModel.Selector.COLLAR_WAIST, "%s: fork rubs collar waist" % id)
				for side in [-1, 1]:
					var index := int(fork.left) if side < 0 else int(fork.right)
					if index == 0:
						continue
					var receiver: Node3D = box._gear_pairs[index - 1].receiver
					var lug := _world_box(receiver.get_child(0))
					# Read the actual dog faces, including the longer shoulders on sliding gears.
					var tooth_edge := float(fork.collar.position.x)
					for child in fork.collar.get_children():
						if child.get_meta("part", "") == "EngagementDog" and signf(child.position.x) == side:
							var tooth := _world_box(child)
							tooth_edge = tooth.position.x if side < 0 else tooth.end.x
					var overlap := tooth_edge - lug.position.x if side > 0 else lug.end.x - tooth_edge
					check(overlap > 0.0 if index == gear else overlap < 0.0, "%s: wrong dog overlap at %d" % [id, gear])
					if index == gear:
						var phase := fposmod(float(fork.collar.rotation.x) - receiver.rotation.x, TAU / 4.0)
						check(is_equal_approx(phase, TAU / 8.0), "%s: selected dogs miss the lug gaps at %d" % [id, gear])

		# Scan the continuous cam between detents. No two gears can be engaged at once.
		for step in 240:
			var angle := TAU * step / 240.0
			var moving := 0
			for fork in selector.forks:
				if absf(selector.track_offset(fork, angle)) > EPS:
					moving += 1
			check(moving <= 1, "%s: the cam drives multiple forks at once" % id)
		box.snap_selector(0)
		var ramp_time := selector.detent(0) * 0.7 / GearboxModel.Selector.SPEED
		box.advance_transmission(0.0, ramp_time, 1, 2.0)
		var fork_x: float = selector.forks[0].node.position.x
		check(fork_x < 0.0 and fork_x > -GearboxModel.Selector.STROKE, "%s: fork did not follow the ramp" % id)
		var drum_box: AABB = selector.drum.get_child(0).get_aabb()
		drum_box.position += selector.drum.position
		for wall in all_case:
			check(not _overlap(drum_box, wall), "%s: drum contacts the case" % id)
		print("%s: %d gear pairs, %d bearings, %d forks, %d positions checked" % [id, gears, bearings, selector.forks.size(), gears + 1])
		box.free()
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)
