extends SceneTree

# The clutch in the assembled bike, built as main.gd builds it. It sticks out past the primary gear, so the frame, the exhaust and
# the engine's own covers must stay clear of the whole clutch envelope, with the plate engaged and with the lever pulled.
# Compared exactly, triangle against the clutch's bounding box (TriBox), so a diagonal frame tube beside it is not a false alarm.
# The gearbox is not "other": its shaft ends inside the hub and its primary gear is bolted to the basket by design.
# Also checks that the clutch faces outward on either side: the springs on the far side of the pack from the gear.
# Run: godot --headless --path . -s res://tests/unit/drivetrain/clutch_fit_test.gd   (exit 1 on failure)
# Optional: "-- <preset> ..." limits it to those presets.

const EPS := 0.0005
# Presets whose exhaust already ran through the clutch before this drawing was reworked (checked with the clutch cut back to its old depth:
# same result). Fixing one means re-routing that exhaust, not changing the clutch. The test holds the list both ways.
const KNOWN_CONFLICTS := {}

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _crosses(faces: PackedVector3Array, target: TriangleMesh) -> bool:
	for i in range(0, faces.size(), 3):
		for j in 3:
			if not target.intersect_segment(faces[i + j], faces[i + (j + 1) % 3]).is_empty():
				return true
	return false


func _envelope(clutch: Clutch) -> AABB:
	var box := AABB()
	var first := true
	for n in clutch.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.name in ["ClutchCover", "CrankEndCover"]:
			continue # the cover closes over the crank nose by design; it is checked against the frame and exhaust below
		if mi.get_parent().name == &"CoverFittings":
			continue # bolts and filler on that cover, checked with it
		if clutch._release != null and clutch._release.is_ancestor_of(mi):
			continue # stands still, and reaches past the pack or through the mainshaft: clutch_path_test checks it part by part
		var world_box := mi.global_transform * mi.get_aabb()
		box = world_box if first else box.merge(world_box)
		first = false
	return box


# Thin boxes (strips across the axis' z direction) that together cover the clutch's disc, tight to the circle. env is the clutch's
# bounding box: the disc's radius is half its height and its axis runs along x through the box's middle.
func _strips(env: AABB) -> Array[AABB]:
	var out: Array[AABB] = []
	var radius := maxf(env.size.y, env.size.z) * 0.5 - EPS
	var centre := env.get_center()
	var count := 24
	for k in count:
		var z0 := -radius + 2.0 * radius * float(k) / count
		var z1 := -radius + 2.0 * radius * float(k + 1) / count
		var nearest := 0.0 if z0 < 0.0 and z1 > 0.0 else minf(absf(z0), absf(z1))
		var half_y := sqrt(maxf(radius * radius - nearest * nearest, 0.0))
		out.append(AABB(Vector3(env.position.x + EPS, centre.y - half_y, centre.z + z0), Vector3(env.size.x - 2.0 * EPS, 2.0 * half_y, z1 - z0)))
	return out


func _init() -> void:
	await process_frame
	var only: Array = Array(OS.get_cmdline_user_args())
	var tested := 0
	for id in Presets.PRESETS:
		if not only.is_empty() and not only.has(id):
			continue
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		if spec.vehicle_type == "car" or spec.gear_ratios.is_empty():
			continue
		var engine := EngineModel.new()
		root.add_child(engine)
		engine.build(spec, id)
		var bounds := engine.chassis_envelope()
		var half_width := maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25)
		var bike := Drivetrain.new()
		root.add_child(bike)
		var crank := engine.crank_position()
		bike.build(Ground.Y, GearboxModel.countershaft_position(crank, spec), Vector3(0, engine.highest_y() + 0.4, 0), half_width, spec.abs_hardware(), bounds, spec, id)
		var primary_x: float = -engine.primary_gear_x() if bike._chain_x < 0.0 else engine.primary_gear_x()
		var clutch := Clutch.new()
		root.add_child(clutch)
		clutch.build(crank, spec, primary_x)
		var exhaust := Exhaust.new()
		root.add_child(exhaust)
		exhaust.build(ExhaustLayout.build(spec, engine.exhaust_ports(), crank, Ground.Y, bike.rear_axle, engine.exhaust_port_directions(), bike._rear_axle_span))
		await process_frame
		await process_frame
		# which way it faces: the spring caps are further from the primary gear than the basket's back web
		var out := 1.0 if primary_x >= 0.0 else -1.0
		var cap_x: float = (clutch.find_child("PostCap1", true, false) as Node3D).global_position.x
		check(out * (cap_x - primary_x) > 0.0, "%s: the spring caps do not face away from the primary gear (cap at x %.3f, gear at %.3f)" % [id, cap_x, primary_x])
		var all_seen: Array = []
		var names := {}
		for engaged in [1.0, 0.0]:
			clutch.update(0.0, engaged)
			var env := _envelope(clutch)
			var others: Array = []
			for parent in [engine, bike, exhaust]:
				TriBox.collect(parent, others, env.grow(0.02))
			all_seen.append_array(others)
			# The clutch is a disc about its axis, so cover it with thin strips that follow the circle, not with its square box
			var strips := _strips(env)
			for entry in others:
				var faces: PackedVector3Array = entry.faces
				var xf: Transform3D = entry.xf
				var hit := false
				for i in range(0, faces.size() - 2, 3):
					for strip in strips:
						if TriBox.intersects(xf * faces[i], xf * faces[i + 1], xf * faces[i + 2], strip.position + strip.size * 0.5, strip.size * 0.5):
							hit = true
							break
					if hit:
						names[entry.name] = true
						break
		if KNOWN_CONFLICTS.has(id):
			check(names.size() > 0, "%s is in KNOWN_CONFLICTS but nothing passes through its clutch now: remove it from the list" % id)
			print("   known conflict (%s): %d parts" % [KNOWN_CONFLICTS[id], names.size()])
		for name in names:
			if KNOWN_CONFLICTS.has(id):
				continue
			check(false, "%s: %s passes through the clutch envelope" % [id, name])
			var part_box := AABB()
			var seen := false
			for entry in all_seen:
				if entry.name == name:
					for f in entry.faces:
						var w: Vector3 = entry.xf * f
						part_box = AABB(w, Vector3.ZERO) if not seen else part_box.expand(w)
						seen = true
			print("    that part spans x %.3f..%.3f, y %.3f..%.3f, z %.3f..%.3f; the clutch spans x %.3f..%.3f" % [part_box.position.x, part_box.end.x, part_box.position.y, part_box.end.y, part_box.position.z, part_box.end.z, _envelope(clutch).position.x, _envelope(clutch).end.x])
		var side := clutch.find_child("ClutchCover", true, false) as MeshInstance3D
		if id in ["kawasaki_zx25r", "kawasaki_zx25r_se"]:
			check(side != null and spec.casting_profile == "ribbed_primary", "%s: missing referenced cover" % id)
		if side != null:
			var cover_box := side.global_transform * side.get_aabb()
			var shell := TriangleMesh.new()
			var triangles := side.global_transform * side.mesh.get_faces()
			shell.create_from_faces(triangles)
			# Probe a full rotation at both ends of the driven gear, including
			# the tooth tips. A missing wall must fail as well as a small one.
			var tip := (GearboxModel.primary_teeth(spec).y * 0.5 + 1.0) * GearboxModel.primary_module(spec)
			for depth in [0.0, GearboxModel.GEAR_WIDTH]:
				var origin := Vector3(primary_x + out * depth, clutch.global_position.y, clutch.global_position.z)
				for k in 96:
					var d := Vector2.from_angle(TAU * (k + 0.5) / 96)
					var hit := shell.intersect_ray(origin, Vector3(0, d.x, d.y))
					check(not hit.is_empty() and origin.distance_to(hit.position) > tip, "%s: primary tooth outside cover" % id)
			var cover_others: Array = []
			for parent in [bike, exhaust]:
				TriBox.collect(parent, cover_others, cover_box.grow(0.02))
			for fitting: MeshInstance3D in clutch.find_children("*", "MeshInstance3D", true, false).filter(func(n: Node) -> bool: return n.get_parent().name == &"CoverFittings"):
				var at := fitting.global_transform * fitting.get_aabb()
				var near: Array = []
				for parent in [bike, exhaust]:
					TriBox.collect(parent, near, at.grow(0.02))
				for entry in near:
					for i in range(0, entry.faces.size() - 2, 3):
						if TriBox.intersects(entry.xf * entry.faces[i], entry.xf * entry.faces[i + 1], entry.xf * entry.faces[i + 2], at.get_center(), at.size * 0.5 - Vector3.ONE * EPS):
							check(false, "%s: %s touches %s on the clutch cover" % [id, entry.name, fitting.name])
							break
			for entry in cover_others:
				var faces: PackedVector3Array = entry.faces
				var xf: Transform3D = entry.xf
				var nearby := PackedVector3Array()
				for i in range(0, faces.size() - 2, 3):
					if TriBox.intersects(xf * faces[i], xf * faces[i + 1], xf * faces[i + 2], cover_box.get_center(), cover_box.size * 0.5 - Vector3.ONE * EPS):
						nearby.append_array(PackedVector3Array([xf * faces[i], xf * faces[i + 1], xf * faces[i + 2]]))
				if nearby.is_empty():
					continue
				# The box includes empty space around the tapered shoulder and
				# release boss. Check edges against actual faces in both directions.
				var other := TriangleMesh.new()
				other.create_from_faces(nearby)
				check(not (_crosses(nearby, shell) or _crosses(triangles, other)),
					"%s: %s passes through the clutch cover" % [id, entry.name])
		print("%s: clutch envelope %s, %d parts intersect it" % [id, str(_envelope(clutch)), names.size()])
		for node in [engine, bike, clutch, exhaust]:
			node.free()
		tested += 1
	check(tested > 0, "no motorcycle preset was tested")
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS") + " (%d presets)" % tested)
	quit(1 if _fails > 0 else 0)
