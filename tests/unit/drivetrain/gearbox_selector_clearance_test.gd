extends SceneTree

# The selector (forks, dog rings, drum, guide rod) must hang together, move with the selected gear, and stay out of the gear train:
#  - every fork's sleeve sits on the guide rod, and each fork's pieces touch each other
#  - for EVERY selected gear (neutral to top), no fork part overlaps a gear, a gear hub, a bearing or a shaft, and the dog ring
#    overlaps no gear, hub or bearing (it rides on its shaft, so it is allowed to touch that)
#  - the forks slide to the gear they engage and back, in the right direction, and the drum turns one detent per gear
#  - every gear sits on a hub, and a bearing stands either side of the gear stack on both shafts
# Boxes are compared axis-aligned; a gear's true outline is inside its box, so a clear box means a clear gear.
# Run: godot --headless --path . -s res://tests/unit/drivetrain/gearbox_selector_clearance_test.gd   (exit 1 on failure)

const PRESETS := ["honda_cbr150r", "honda_cbr1000rrr_sp", "yamaha_yzf_r1m", "ducati_panigale_v4"]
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
	for id in PRESETS:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		var box := GearboxModel.new()
		root.add_child(box)
		box.build(Vector3(0.0, 1.0, 0.0), spec, -0.6)
		await process_frame
		await process_frame
		var gears := spec.gear_ratios.size()
		var guide := _world_box(box.get_node("ForkGuide"))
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
		var forks: Array[Node3D] = []
		for fork in box.get_children():
			if String(fork.name).begins_with("ShiftFork"):
				forks.append(fork)
		check(forks.size() == ceili(gears * 0.5), "%s: %d forks for %d gears" % [id, forks.size(), gears])
		var start_x: Array[float] = []
		for fork in forks:
			start_x.append(fork.position.x)
		var drum_before: float = box._drum_pivot.rotation.x
		var drum_turn := 0.0
		for gear in range(0, gears + 1):
			box.snap_selector(gear)
			var turned: float = box._drum_pivot.rotation.x
			check(is_equal_approx(turned, deg_to_rad(float(gear) * 360.0 / float(gears + 1))), "%s gear %d: drum at %s rad" % [id, gear, str(turned)])
			drum_turn = maxf(drum_turn, turned)
			for k in forks.size():
				var fork := forks[k]
				var want := 0.0
				if gear == 2 * k + 1:
					want = -GearboxModel.FORK_STROKE
				elif gear == 2 * k + 2:
					want = GearboxModel.FORK_STROKE
				check(is_equal_approx(fork.position.x, want), "%s gear %d: fork %d at %s, want %s" % [id, gear, k + 1, str(fork.position.x), str(want)])
				var parts: Array[AABB] = []
				var sleeve: AABB
				var reaches_guide := false
				for part in fork.get_children():
					if part.get_meta("part", "") == "DogRing":
						var ring := _world_box(part)
						for r in rotating:
							if _overlap(ring, r):
								check(false, "%s gear %d fork %d: the dog ring overlaps a gear, hub or bearing at %s" % [id, gear, k + 1, str(ring)])
						continue
					var b := _world_box(part)
					parts.append(b)
					if part.get_meta("part", "") == "Sleeve":
						sleeve = b
						reaches_guide = _touch(b, guide)
				check(reaches_guide, "%s gear %d fork %d: the sleeve is not on the guide rod" % [id, gear, k + 1])
				var joined: Array[AABB] = [sleeve]
				var changed := true
				while changed:
					changed = false
					for b in parts:
						if joined.has(b):
							continue
						for j in joined:
							if _touch(b, j):
								joined.append(b)
								changed = true
								break
				check(joined.size() == parts.size(), "%s gear %d fork %d: %d of %d parts are not joined to the sleeve" % [id, gear, k + 1, parts.size() - joined.size(), parts.size()])
				for b in parts:
					for t in rotating + shafts + all_case:
						if _overlap(b, t):
							check(false, "%s gear %d fork %d: a fork part overlaps the gear train or the case at %s" % [id, gear, k + 1, str(b)])
			# the drum (with its lobe and bands, turned to this gear) and the guide rod stay inside the case and clear of the gears
			# The drum is a body of revolution about its own axis, so turning it leaves its shape unchanged: take its box with the
			# pivot at rest (a box round the rotated mesh box would swell by the diagonal). The lobe is not round: it is bounded
			# by the circle it sweeps.
			var turning: Array[AABB] = [guide]
			var pivot: Node3D = box._drum_pivot
			var pivot_angle := pivot.rotation.x
			pivot.rotation.x = 0.0
			for part in pivot.get_children():
				if part.get_meta("part", "") == "ShiftDrum" or part.get_meta("part", "") == "DrumGroove":
					turning.append(_world_box(part))
			pivot.rotation.x = pivot_angle
			# the lobe against each gear it shares a plane with: circle against circle in the YZ plane, not box against box
			var lobe_sweep := Vector2(GearboxModel.DRUM_RADIUS + 0.018, 0.025).length()
			var lobe_x: float = pivot.global_position.x + pivot.get_child(1).position.x
			for c in box.get_children():
				if c is CSGPolygon3D and c.has_meta("tip_radius") and not (c == box._primary_crank or c == box._primary_clutch):
					var gear_box := _world_box(c)
					if gear_box.position.x - 0.02 < lobe_x and lobe_x < gear_box.end.x + 0.02:
						var axis := Vector2((c as Node3D).global_position.y, (c as Node3D).global_position.z)
						var gap := axis.distance_to(Vector2(pivot.global_position.y, pivot.global_position.z)) - float(c.get_meta("tip_radius")) - lobe_sweep
						check(gap > 0.0, "%s gear %d: the drum lobe sweeps into a gear (gap %s)" % [id, gear, str(gap)])
			for b in turning:
				for t in rotating + shafts + all_case:
					if _overlap(b, t):
						check(false, "%s gear %d: the drum or guide rod overlaps the gear train or the case at %s" % [id, gear, str(b)])
		check(drum_turn > drum_before, "%s: the drum did not turn" % id)
		box.snap_selector(0)
		for k in forks.size():
			check(is_equal_approx(forks[k].position.x, start_x[k]), "%s: fork %d did not return to neutral" % [id, k + 1])
		# smooth motion: stepping in time moves the fork a bit at a time, never past its target
		box.advance_transmission(0.0, 0.01, 1, 2.0)
		check(forks[0].position.x < 0.0 and forks[0].position.x > -GearboxModel.FORK_STROKE, "%s: fork 1 moved %s in one 10 ms step (should be part-way)" % [id, str(forks[0].position.x)])
		print("%s: %d gear pairs, %d hubs, %d bearings, %d forks, all %d positions checked" % [id, gears, hubs, bearings, forks.size(), gears + 1])
		box.free()
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)
