class_name BikeControlLines
extends RefCounted

const CockpitR1M := preload("res://scripts/model/bike/parts/cockpit_r1m.gd")

# The clutch side follows parts drawings, see docs/clutch_references.md: the cable perch is the MC51 page F-4 (bracket, holder with two
# 6x22 bolts, lever on a pivot bolt with a flange nut, adjusting bolt with its fixing nut), the hydraulic one the H2R radial master.
# The release at the engine end is clutch_release.gd.

const EngineR1M := preload("res://scripts/model/engine/engine_r1m.gd")
const Release := preload("res://scripts/model/bike/clutch_release.gd")
const SHEATH_RADIUS := 0.026
const HOSE_RADIUS := 0.034
const HEAD_TUBE_RADIUS := 0.24 # as BikeChassis builds it


static func build(bike: Drivetrain, engine: EngineModel, clutch: Clutch, engine_bounds: AABB, spec: EngineSpec) -> void:
	var lines := Node3D.new()
	lines.name = "ControlLines"
	bike.add_child(lines)
	var jacket := BikeMaterials.make(Color(0.095, 0.10, 0.11), 0.54)
	var steel := Materials.steel()
	var throttle := engine.throttle_cable_position()
	if throttle.is_finite():
		var throttle_bar := BikeCockpit.clip_on(bike, bike._head, -1.0)
		var outlet := (throttle_bar[3] as Vector3) - (throttle_bar[2] as Vector3) * 0.09 + Vector3(0.0, -0.07, 0.11)
		var housing_at := (throttle_bar[3] as Vector3) - (throttle_bar[2] as Vector3) * 0.09
		BikeBrakes.add_tube(lines, "ThrottleHousing", housing_at, throttle_bar[2], 0.168, 0.17, jacket)
		var end := bike.to_local(throttle)
		var points := _route(bike, engine_bounds, outlet, end, -1.0)
		if CockpitR1M.fits(bike._running_gear): # in behind the fork leg, over the spar and back between the spars, under the tank
			var tube := BikeForks.steer_point(bike, 0.80)
			points = _ease(PackedVector3Array([outlet, outlet + Vector3(-0.02, -0.34, 0.08), outlet + Vector3(0.52, -0.36, 0.0), tube + Vector3(-1.05, 0.04, -0.34), tube + Vector3(-0.62, 0.14, -0.62),
				Vector3(-0.80, end.y + 0.95, end.z + 1.15), Vector3(end.x + 0.10, end.y + 0.42, end.z + 0.42), end]))
		if spec.throttle_link_model == "ride_by_wire":
			CableMesh.add(lines, "ThrottleHarness", points, 0.023, jacket)
		else:
			_bowden(lines, "ThrottleOpen", points, jacket, steel)
			if spec.throttle_link_model == "push_pull":
				var close_route := PackedVector3Array()
				var beside := Vector3(0.064, 0.0, 0.029) # at the cable stop; followed back to the grip so the pair never cross
				for i in range(points.size() - 1, -1, -1):
					var way := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
					if i < points.size() - 1:
						beside = beside.slide(way).normalized() * 0.07
					close_route.append(points[i] + beside)
				close_route.reverse()
				close_route[0] = points[0] + beside.slide((throttle_bar[2] as Vector3).normalized()).normalized() * 0.07 # beside it on the housing, not off its end
				_bowden(lines, "ThrottleClose", close_route, jacket, steel)

	if spec.transmission_type != "manual":
		return
	if not clutch.has_control():
		# an automatic clutch has nothing for the left lever to pull
		bike._clutch_lever.free()
		bike.get_node("Cockpit/LeverPerchLeft").free()
		return
	var hydraulic := clutch.release_model() == "shaft_slave"
	var perch := _build_perch(bike, lines, hydraulic, jacket, steel)
	var at := bike.to_local(clutch.control_position())
	var route := _clutch_route(bike, engine, clutch, engine_bounds, perch, at, clutch.control_direction())
	if hydraulic:
		CableMesh.add(lines, "ClutchHydraulicLine", route, HOSE_RADIUS, jacket)
	else:
		_bowden(lines, "ClutchCable", route, jacket, steel)


# The clutch lever's perch, built on the bar in its own frame: x outboard along the bar, z forward, origin on the bar's centre line
# beside the lever pivot. Adds the lever's boss and what it pulls or pushes to the lever itself. Returns where the line starts
# and the way it leaves.
static func _build_perch(bike: Drivetrain, lines: Node3D, hydraulic: bool, casting: Material, steel: Material) -> PackedVector3Array:
	var lever := bike._clutch_lever
	var along: Vector3 = BikeCockpit.clip_on(bike, bike._head, 1.0)[2]
	var out := Vector3(along.x, 0, along.z).normalized()
	var forward := out.cross(Vector3.UP)
	var reach := BikeCockpit.LEVER_PIVOT_OFFSET.dot(forward)
	var perch := Node3D.new()
	perch.name = "ClutchPerch"
	perch.transform = Transform3D(Basis(out, Vector3.UP, forward), lever.position - forward * reach)
	if CockpitR1M.fits(bike._running_gear): # this one leans with its bar
		var bar := CockpitR1M.frame(bike, 1.0)
		reach = CockpitR1M.CLUTCH_PIVOT.y * CockpitR1M.MM
		perch.transform = Transform3D(CockpitR1M._basis(bar, 1.0), CockpitR1M.spot(bar, CockpitR1M.CLUTCH_PIVOT.x))
	lines.add_child(perch)
	var pivot := Vector3(0, 0, reach)

	# bracket half and holder half round the bar, joined by two bolts from behind
	Release.member(perch, "ClutchPerchClamp", Vector3(-0.09, 0, 0), Vector3(0.09, 0, 0), 0.135, casting)
	for side in [-1.0, 1.0]:
		var y: float = side * 0.15
		Release.bar(perch, "ClutchHolderLug%d" % (side + 2), Vector3(0, y, -0.06), Vector3(0, y, 0.07), 0.13, 0.08, Vector3.UP, casting)
		Release.bolt(perch, "ClutchHolderBolt%d" % (side + 2), Vector3(0, y, -0.06), Vector3(0, 0, -1), 0.12, steel)
		# the bracket's two jaws, above and below the lever
		Release.bar(perch, "ClutchPerchJaw%d" % (side + 2), Vector3(0, side * 0.058, 0.08), Vector3(0, side * 0.058, reach + 0.07), 0.15, 0.036, Vector3.UP, casting)
	Release.member(perch, "ClutchPivotBolt", pivot + Vector3(0, -0.11, 0), pivot + Vector3(0, 0.08, 0), 0.03, steel)
	Release.hex(perch, "ClutchPivotBoltHead", pivot + Vector3(0, 0.076, 0), pivot + Vector3(0, 0.105, 0), 0.05, steel)
	Release.hex(perch, "ClutchPivotNut", pivot + Vector3(0, -0.105, 0), pivot + Vector3(0, -0.076, 0), 0.05, steel)
	Release.member(lever, "LeverBoss", Vector3(0, -0.04, 0), Vector3(0, 0.04, 0), 0.075, steel)

	if hydraulic:
		return _build_radial_master(bike, perch, lever, reach, casting, steel)

	# the lever's cable arm reaches ahead of the pivot, so pulling the blade in carries the nipple outboard, away from the adjuster
	var rest := -Drivetrain.LEVER_TRAVEL * 0.5
	var nipple := lever.basis.inverse() * perch.basis * Vector3(sin(rest), 0, cos(rest)) * Release.NIPPLE_ARM
	Release.bar(lever, "LeverCableArm", Vector3.ZERO, nipple, 0.08, 0.06, Vector3.UP, steel)
	Release.member(lever, "LeverCableNipple", nipple + Vector3(0, -0.045, 0), nipple + Vector3(0, 0.045, 0), 0.04, steel)
	var ahead := reach + Release.NIPPLE_ARM
	Release.bar(perch, "ClutchPerchArm", Vector3(-0.05, 0, 0.12), Vector3(-0.27, 0, ahead), 0.09, 0.08, Vector3.UP, casting)
	Release.member(perch, "ClutchAdjusterBoss", Vector3(-0.21, 0, ahead), Vector3(-0.33, 0, ahead), 0.06, casting)
	Release.member(perch, "ClutchAdjusterBolt", Vector3(-0.20, 0, ahead), Vector3(-0.50, 0, ahead), 0.035, steel)
	Release.member(perch, "ClutchAdjusterLockNut", Vector3(-0.33, 0, ahead), Vector3(-0.36, 0, ahead), 0.075, steel)
	Release.member(perch, "ClutchAdjusterKnob", Vector3(-0.42, 0, ahead), Vector3(-0.49, 0, ahead), 0.065, steel)
	var wire := Release.wire(perch, "ClutchLeverWire")
	wire.set_meta("from", Vector3(-0.20, 0, ahead))
	wire.set_meta("nipple", nipple)
	lever.set_meta("wire", wire)
	follow_lever(lever)
	return PackedVector3Array([perch.transform * Vector3(-0.50, 0, ahead), -out])


# H2R F2380: a radial master, its bore square to the bar, with the round reservoir on its own bracket and a hose down to the body.
static func _build_radial_master(bike: Drivetrain, perch: Node3D, lever: Node3D, reach: float, casting: Material, steel: Material) -> PackedVector3Array:
	const BORE_X := -0.15 # the lever's push point, inboard of the pivot
	var out := perch.basis.x
	Release.bar(lever, "LeverCam", Vector3.ZERO, out * BORE_X, 0.09, 0.06, Vector3.UP, steel)
	# pushed in, the piston rod runs forward into the bore: it is as long as the lever's swing needs and stays in the lever's cam
	Release.member(lever, "MasterPushRod", out * BORE_X, out * BORE_X + perch.basis.z * 0.16, 0.022, steel) # thin enough to tilt with the lever inside the bore
	Release.member(perch, "ClutchMaster", Vector3(BORE_X, 0, reach + 0.11), Vector3(BORE_X, 0, reach + 0.46), 0.085, casting)
	Release.bar(perch, "ClutchMasterBracket", Vector3(-0.06, 0, 0.12), Vector3(BORE_X - 0.09, 0, reach + 0.10), 0.06, 0.08, Vector3.UP, casting)
	Release.bar(perch, "ClutchMasterRib", Vector3(BORE_X - 0.09, 0, reach + 0.06), Vector3(BORE_X - 0.06, 0, reach + 0.22), 0.06, 0.08, Vector3.UP, casting)
	Release.banjo(perch, "ClutchMasterBanjo", Vector3(BORE_X, 0, reach + 0.46), Vector3(0, 0, 1), Vector3(-1, 0, 0), steel)
	var cup := Vector3(BORE_X - 0.14, 0.42, reach + 0.30)
	Release.member(perch, "ClutchReservoir", cup + Vector3(0, -0.11, 0), cup + Vector3(0, 0.10, 0), 0.11, BikeMaterials.make(Color(0.84, 0.78, 0.55), 0.35), 0.12)
	Release.member(perch, "ClutchReservoirCap", cup + Vector3(0, 0.10, 0), cup + Vector3(0, 0.14, 0), 0.13, casting)
	Release.bar(perch, "ClutchReservoirBracket", Vector3(BORE_X - 0.02, 0.06, reach + 0.18), cup + Vector3(0, 0, -0.115), 0.05, 0.02, Vector3(0, 0, 1), steel)
	CableMesh.add(perch, "ClutchReservoirHose", _ease(PackedVector3Array([cup + Vector3(0, -0.10, 0), Vector3(cup.x, 0.19, cup.z), Vector3(BORE_X, 0.19, reach + 0.34), Vector3(BORE_X, 0.07, reach + 0.34)])), 0.03, casting)
	return PackedVector3Array([perch.transform * Vector3(BORE_X - 0.12, 0, reach + 0.482), -out])


# Lays the bare wire between the adjuster and the nipple in the lever, wherever the lever is.
static func follow_lever(lever: Node3D) -> void:
	if not lever.has_meta("wire"):
		return
	var wire: MeshInstance3D = lever.get_meta("wire")
	var perch := wire.get_parent() as Node3D
	var nipple := perch.transform.affine_inverse() * (lever.transform * (wire.get_meta("nipple") as Vector3))
	Release.stretch(wire, wire.get_meta("from"), nipple)


# From the perch in under the bar, along the engine's flank and into the clutch end along the way its fitting points. A line to the
# bike's other side first crosses close round the front of the head tube and back inside the other fork leg, as on the MC51 (photos).
# The frames differ too much for one path, so this takes the first of a few that clears the chassis and the other lines, trying
# those nearest the engine first. shortcut: only the MC51 routing at the head is sourced, replace this when routing diagrams are found.
static func _clutch_route(bike: Drivetrain, engine: Node3D, clutch: Node3D, bounds: AABB, perch: PackedVector3Array, end: Vector3, end_dir: Vector3) -> PackedVector3Array:
	var side := signf(end_dir.x) if absf(end_dir.x) > 0.5 else signf(end.x) # a cable that leaves sideways goes up that flank
	var head := bike._head
	var flank := maxf(bounds.end.x if side > 0.0 else -bounds.position.x, absf(end.x))
	var leg_x := BikeForks.leg(bike, 1.0)[0].x
	var gap := (leg_x - bike._running_gear.fork_outer_radius() + HEAD_TUBE_RADIUS) * 0.5 # midway between leg and head tube
	var leave := end + end_dir * 0.28
	var top := maxf(end.y + 0.5, bounds.end.y + 0.17)
	var obstacles := _obstacles(bike, engine, clutch, end)
	# first the way past the steering, then the way down to the clutch
	var start := PackedVector3Array()
	var fewest := 1 << 30
	for crossing in [-0.02, -0.25, -0.45, 0.12, -0.12, -0.35, -0.60]: # above the steering head, between the yokes
		var column := BikeForks.steer_point(bike, crossing)
		var tried := PackedVector3Array([perch[0], perch[0] + perch[1] * 0.30, Vector3(leg_x + 0.45, column.y, head.z - 0.30)])
		if CockpitR1M.fits(bike._running_gear): # its adjuster points across the front of the fork leg, so the cable crosses there
			tried[2] = Vector3(leg_x, column.y, column.z + bike._running_gear.fork_outer_radius() + 0.72)
			for x: float in [gap, -gap]:
				tried.append(column + Vector3(x, 0.0, HEAD_TUBE_RADIUS + 0.55))
			tried.append(Vector3(-leg_x, column.y, column.z + bike._running_gear.fork_outer_radius() + 0.72))
			tried.append(Vector3(-leg_x - 0.38, column.y, column.z + bike._running_gear.fork_outer_radius() + 0.50)) # round outside the leg
			tried.append(Vector3(-leg_x - bike._running_gear.fork_outer_radius() - 0.15, column.y, column.z + 0.05))
			tried.append(Vector3(-leg_x - 0.45, column.y, head.z - 0.40))
		elif side < 0.0:
			for at in [[gap, -0.10], [gap, HEAD_TUBE_RADIUS + 0.30], [-gap, HEAD_TUBE_RADIUS + 0.30], [-gap, -0.10]]:
				tried.append(column + Vector3(at[0], 0.0, at[1]))
			tried.append(Vector3(-leg_x - 0.35, column.y, head.z - 0.40))
		var hits := _route_hits(_hang(tried), obstacles, fewest)
		if hits < fewest:
			fewest = hits
			start = tried
	if end_dir.y < -0.1: # a lever under the clutch cover: in low from the front, as photographed on the 2015 YZF-R1
		var crank := bike.to_local(engine.crank_position())
		var low := start.duplicate()
		for p: Array in EngineR1M.CLUTCH_CABLE:
			low.append(crank + Vector3(-p[0], p[2], p[1]) * Units.MM_TO_SCENE)
		low.append_array([leave, end])
		return _hang(low)
	var best := PackedVector3Array()
	fewest = 1 << 30
	for back: float in [0.0, 0.9, 1.5, 2.2]: # 0 is one straight run down to the clutch, the way a cable hangs
		for step in [false, true]:
			for out in [0.15, 0.30, 0.50, 0.70, 0.95]:
				var lane: float = side * (flank + out)
				for y: float in [maxf(head.y - 0.5, top), maxf(head.y - 1.2, top), top]:
					for near in [Vector2(0.30, 0.35), Vector2(0.75, 0.10), Vector2(0.10, 0.70), Vector2(0.75, -0.30)]: # up and forward of the clutch end
						var down := PackedVector3Array([start[-1], Vector3(lane, y, head.z - back), Vector3(lane, end.y + near.x, leave.z + near.y), leave, end])
						if back == 0.0:
							down.remove_at(1)
						if step: # out past the frame rails before going back
							down.insert(1, Vector3(lane, start[-1].y, start[-1].z))
						if (down[-3] - leave).dot(end_dir) < -0.01: # past the fitting and folding back into it
							continue
						var whole := start + down.slice(1)
						var hits := _route_hits(_hang(whole), obstacles, fewest) # as it will be drawn
						if hits < fewest:
							fewest = hits
							best = whole
						if hits == 0:
							return _hang(whole)
	# last resort, for a leaning cam chain case that covers the fitting: down outside, then in behind the case
	for rise: float in [1.0, 0.75, 0.5]:
		for behind: float in [0.8, 0.45]:
			for out: float in [0.15, 0.50, 0.95, 1.4]:
				var y := end.y + rise
				var z := leave.z - behind
				var x := side * (flank + out)
				# out past the frame rails up high, then back and down
				for mid: Vector2 in [Vector2(start[-1].y, start[-1].z), Vector2(start[-1].y, head.z - 2.0), Vector2(y + 1.0, head.z - 1.5), Vector2(y, head.z - 2.5)]:
					var whole := start + PackedVector3Array([Vector3(x, start[-1].y, start[-1].z), Vector3(x, mid.x, mid.y), Vector3(x, y, z), Vector3(leave.x, y, z), Vector3(leave.x, lerpf(leave.y, y, 0.4), z + behind * 0.2), leave, end])
					var hits := _route_hits(_hang(whole), obstacles, fewest)
					if hits < fewest:
						fewest = hits
						best = whole
					if hits == 0:
						return _hang(whole)
	return _hang(best)


# A cable does not turn a tight corner: the bends are eased, then relaxed point by point. The last 0.3 at each end stays as it
# was, so the line leaves its fittings straight.
static func _hang(points: PackedVector3Array) -> PackedVector3Array:
	var eased := _ease(points)
	var route := PackedVector3Array([eased[0]])
	var walked := 0.0
	for i in range(1, eased.size()):
		var from := eased[i - 1]
		var length := from.distance_to(eased[i])
		var at := 0.1 - walked
		while at < length:
			route.append(from.move_toward(eased[i], at))
			at += 0.1
		walked = fmod(walked + length, 0.1)
	route.append(eased[-1])
	for n in 6:
		for i in range(3, route.size() - 3):
			route[i] = (route[i - 1] + route[i + 1]) * 0.5
	return route


# Bends as wide as the straight runs allow.
static func _ease(points: PackedVector3Array) -> PackedVector3Array:
	var route := PackedVector3Array([points[0]])
	for i in range(1, points.size() - 1):
		var corner := points[i]
		var trim := 0.45 * minf(corner.distance_to(points[i - 1]), corner.distance_to(points[i + 1]))
		var a := corner.move_toward(points[i - 1], trim)
		var b := corner.move_toward(points[i + 1], trim)
		for j in 6:
			route.append(a.lerp(corner, j / 5.0).lerp(corner.lerp(b, j / 5.0), j / 5.0))
	route.append(points[-1])
	return route


# The chassis parts and other lines a clutch line must miss: [bike to part, box round it, its mesh, its centre line if it is a swept tube, that tube's radius].
static func _obstacles(bike: Drivetrain, engine: Node3D, clutch: Node3D, end: Vector3) -> Array:
	var found := []
	for node: MeshInstance3D in bike.find_children("*", "MeshInstance3D", true, false) + engine.find_children("AlternatorCover", "MeshInstance3D", true, false) + engine.find_children("TimingChainGuide*", "MeshInstance3D", true, false) + engine.find_children("TimingTunnel", "MeshInstance3D", true, false) + engine.find_children("CrankcaseCover", "MeshInstance3D", true, false) + clutch.find_children("ClutchCover", "MeshInstance3D", true, false):
		# shortcut: a release on the gearbox's far end still sits inside the casing (docs/clutch_references.md), so its line must enter it
		if node.name in [&"CrankcaseCover", &"ClutchCover"] and node.get_aabb().has_point(node.global_transform.affine_inverse() * bike.global_transform * end):
			continue
		var line: PackedVector3Array = node.get_meta("route", PackedVector3Array())
		if not line.is_empty() or node.get_parent().name == &"Chassis" or node.name in [&"Teeth", &"BottomYoke", &"AlternatorCover", &"CrankcaseCover", &"ClutchCover", &"TimingTunnel"] or String(node.name).begins_with("TimingChainGuide"):
			found.append([node.global_transform.affine_inverse() * bike.global_transform, node.get_aabb().grow(HOSE_RADIUS + 0.02), node.mesh, line, node.get_meta("sheath_radius", HOSE_RADIUS), null])
	return found


# How many of them a route runs into, counting no further than enough.
static func _route_hits(route: PackedVector3Array, obstacles: Array, enough: int) -> int:
	var hits := 0
	for obstacle in obstacles:
		if hits >= enough:
			break
		var line: PackedVector3Array = obstacle[3]
		for i in route.size() - 1:
			var a: Vector3 = obstacle[0] * route[i]
			var b: Vector3 = obstacle[0] * route[i + 1]
			if not (obstacle[1] as AABB).intersects_segment(a, b):
				continue
			var hit := false
			if line.is_empty(): # the bare centre line and four lines round it, against the part's own surface
				# enlarged: TriangleMesh drops hits on small triangles (see clutch_path_test)
				if obstacle[5] == null:
					obstacle[5] = TriangleMesh.new()
					obstacle[5].create_from_faces(Transform3D(Basis.from_scale(Vector3.ONE * 100.0), Vector3.ZERO) * (obstacle[2] as Mesh).get_faces())
				var solid: TriangleMesh = obstacle[5]
				var across := (b - a).cross(Vector3.UP if absf((b - a).normalized().y) < 0.9 else Vector3.RIGHT).normalized() * (HOSE_RADIUS + 0.02)
				var up := across.cross(b - a).normalized() * (HOSE_RADIUS + 0.02)
				hit = [Vector3.ZERO, across, -across, up, -up].any(func(off: Vector3) -> bool: return not solid.intersect_segment((a + off) * 100.0, (b + off) * 100.0).is_empty())
			for j in line.size() - 1:
				var near := Geometry3D.get_closest_points_between_segments(a, b, line[j], line[j + 1])
				hit = hit or near[0].distance_to(near[1]) < HOSE_RADIUS + float(obstacle[4]) + 0.02
			if hit:
				hits += 1
				break
	return hits


static func _route(bike: Drivetrain, bounds: AABB, start: Vector3, end: Vector3, side: float) -> PackedVector3Array:
	var head := bike._head
	var lane := (bounds.end.x if side > 0.0 else bounds.position.x) + side * 0.18
	var over_engine := maxf(end.y + 0.31, bounds.end.y + 0.17)
	return PackedVector3Array([
		start,
		start + Vector3(0.0, -0.18, 0.19),
		head + Vector3(signf(start.x) * 0.63, -0.18, -0.04),
		Vector3(lane, maxf(head.y - 0.46, over_engine), head.z - 0.72),
		Vector3(lane, over_engine, end.z + 0.30),
		Vector3(end.x + side * 0.10, end.y + 0.22, end.z + 0.13),
		end,
	])


static func _bowden(parent: Node3D, part_name: String, path: PackedVector3Array, jacket: Material, steel: Material) -> void:
	CableMesh.add(parent, part_name, path, SHEATH_RADIUS, jacket)
	var from := path[0]
	var to := path[-1]
	BikeChassis.add_member(parent, part_name + "Adjuster", from,
		from + (path[1] - from).normalized() * 0.12, 0.044, steel)
	BikeChassis.add_member(parent, part_name + "Ferrule", to,
		to + (path[-2] - to).normalized() * 0.095, 0.037, steel)
