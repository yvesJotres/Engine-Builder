extends RefCounted

# Forced-induction placement for EngineModel: where the turbo or blower is drawn, how it is seated on the exhaust, the compressed-air
# loop to the throttle, and the wheel spin. Moved out of engine_model.gd unchanged (a pure move: same code, same node names, same
# creation order). Every function takes the model as `m` and the state stays on the model (boost_model, _ports, _port_directions,
# _throttle_local, _preset_id, _spec), so nothing outside this file changes how it reaches them. Preloaded, not class_name, like
# the other model helpers, so an OTA patch can add it without touching the global class list.

const MM := Units.MM_TO_SCENE

# H2R blower shaft from the crank centre, in cylinder bores: behind it, above it and toward the rider's left. Read off the cutaway photos
# (docs/engine_physics/15_turbo_compressor_research.md, section 15) with the 76 mm bore as the scale, about +-15 mm.
const H2R_BLOWER_BORES := Vector3(1.9, 2.6, -1.66)
# The intermediate shaft's direction from the crank, above horizontal-behind (degrees): an estimate, read off Kawasaki Technical Review 180
# fig. 4 and clear of the gearbox. No dimension is published.
const H2R_JACK_DEG := 55.0
const EXHAUST_COLOR := Color(0.55, 0.5, 0.46)
const FLANGE_NECK := 1.35 # ESTIMATE, 135 mm: from where the header pipes meet to the turbine flange, where no merge funnel sets it (Bugatti)


# Forced-induction hardware beside the engine (BoostHardware), drawn only for engines that have a compressor. WHAT IS DRAWN IS A STAND-IN
# for the turbo: only the catalogue Garrett GTX3076R's wheel sizes exist (assets/turbo_parts), so every turbo engine shows that shape,
# marked with the meta "visual_placeholder"; it is not any car's own turbo. A blower is drawn only for the H2R, the one with references.
static func attach(m: Node3D, spec: EngineSpec) -> void:
	m.boost_model = null
	if spec.electric_compressor or spec.max_boost_ratio <= 1.0 or m._ports.is_empty():
		return
	# group the exhaust ports by the way they face: one group per bank
	var groups: Array[Dictionary] = []
	for i in m._ports.size():
		var d: Vector3 = m._port_directions[i].normalized()
		var hit := false
		for g in groups:
			if (g.dir as Vector3).dot(d) > 0.99:
				g.centre += m._ports[i]
				g.n += 1
				hit = true
				break
		if not hit:
			groups.append({"dir": d, "centre": m._ports[i], "n": 1})
	var bore := spec.bore_mm * MM
	if spec.mechanical_blower:
		if m._oe_parts.get("blower_model") == "centrifugal_gear_drive":
			_attach_h2r_blower(m, spec)
		return
	# a multi-bank engine gets one turbo per bank (a twin-turbo V6, the quad-turbo W16); a single-bank or single-turbo one gets one.
	# Formula 1 allows one (2022 technical regulations, article 5.1.4), whatever header the panel saves.
	m.boost_model = Node3D.new()
	m.boost_model.name = "TurboSet"
	m.boost_model.set_meta("boost_kind", "turbo") # not the name: a rebuild keeps the old node a frame longer, so Godot renames this one
	var count: int = 1 if spec.header == "turbo" or m._oe_parts.get("hot_v_single_turbo", false) else mini(groups.size(), 4)
	for k in count:
		var g: Dictionary = groups[k]
		var t := BoostHardware.make_turbo(BoostHardware.load_part(), spec.turbo_blade_count)
		t.set_meta("visual_placeholder", "catalogue GTX3076R shape; not this car's turbo")
		t.position = g.centre / g.n + g.dir * (bore * 1.5 + 0.6)
		t.rotation_degrees = Vector3(0.0, 90.0, 0.0) # shaft across the engine, not along the crank
		m.boost_model.add_child(t)
	m.add_child(m.boost_model)


static func is_turbo_set(m: Node3D) -> bool:
	return m.boost_model != null and m.boost_model.get_meta("boost_kind", "") == "turbo"


# The H2R's blower stands upright behind the cylinders, shaft across the bike with the inlet on the rider's left; its duct rises at the rear into
# the aluminium chamber that the intake funnels open into. Built in an upright frame, since the cylinders lean and the gearbox does not.
static func _attach_h2r_blower(m: Node3D, spec: EngineSpec) -> void:
	var upright := Basis(Vector3.RIGHT, -deg_to_rad(spec.slant_deg)) # upright directions in the leaning engine's space
	var crank: Vector3 = m._crank_node.position
	var shaft := H2R_BLOWER_BORES * spec.bore_mm * MM # from the crank, upright
	var case_top := GearboxModel.mainshaft_position(Vector3.ZERO, spec).y + maxf(GearboxModel.main_tip_radius(spec), GearboxModel.counter_tip_radius(spec)) + GearboxModel.CASE_GAP + GearboxModel.CASE_WALL # outer face of the case's top: the blower's feet stand on it
	var mouths: Array[Vector3] = []
	var middle := Vector3.ZERO
	var reach := 0.0
	for mouth in m._intake_mouths:
		mouths.append(upright.inverse() * (mouth - crank) - shaft)
		middle += mouths[-1] / m._intake_mouths.size()
	for mouth in mouths:
		reach = maxf(reach, absf(mouth.x - middle.x))
	var chamber: Node3D = null
	var duct_top := 1.3
	if not mouths.is_empty():
		var funnel := spec.throttle_bore_mm * 0.5 * MM * 1.6 # room round the outer funnels
		chamber = BoostHardware.make_intake_chamber(2.0 * (reach + funnel), BoostHardware.CHAMBER_LITRES)
		duct_top = middle.y + 0.2 # the duct ends inside the chamber, level with the funnels
	var webs: Array[float] = []
	for lobe in (m._crank_node as Crankshaft).counterweights:
		webs.append((lobe.get_parent() as Node3D).position.x + lobe.position.x - lobe.depth * 0.5)
	webs.sort()
	webs.reverse() # from the rider's left
	var web_x: float = webs[5] # the 6th web
	var reach_jack := (BoostHardware.CRANK_TEETH + BoostHardware.JACK_TEETH) * BoostHardware.GEAR_MODULE * 0.5
	var jack := Vector2.from_angle(deg_to_rad(H2R_JACK_DEG)) * reach_jack # (behind the crank, above it)
	var blower := BoostHardware.make_centrifugal_blower(69.0, duct_top, case_top - shaft.y,
		Vector3(web_x - shaft.x, -shaft.y, -shaft.z), Vector2(jack.y - shaft.y, -jack.x - shaft.z))
	blower.set_meta("boost_kind", "blower")
	if chamber != null:
		var duct: Vector3 = blower.get_meta("duct_end")
		var half: float = chamber.get_meta("half")
		# it reaches forward over the cylinder head from just behind the duct
		chamber.position = Vector3(middle.x, middle.y - 0.25 + half, duct.z - 0.35 + half * BoostHardware.CHAMBER_DEPTH)
		m._high_points.append(crank + upright * (shaft + chamber.position + Vector3.UP * half)) # the tank sits above it
		blower.add_child(chamber)
		(blower.get_meta("covers") as Array).append_array([chamber.get_node("shell"), chamber.get_node("flange")])
	blower.transform = Transform3D(upright, crank + upright * shaft)
	m.boost_model = blower
	m.add_child(blower)
	m._covers.append_array(blower.get_meta("covers"))
	m.set_assembled_view(m._assembled)


# Seats each drawn turbo on the exhaust the way one bolts to a manifold: the turbine inlet faces the header pipes where they have
# merged, the shaft lies across the flow, and the downpipe leaves the turbine's end and drops back onto its own run. The drawn pipe
# leaves that stretch out (Pipe.gap). The F1 car's single turbo stands apart on the centre line. Routes and the sim's exhaust model
# are not changed; it still has no turbine in the path. layout is an ExhaustLayout in this model's parent space.
static func place(m: Node3D, layout: ExhaustLayout) -> void:
	if not is_turbo_set(m):
		return
	var starts: Array[ExhaustLayout.Pipe] = []
	for pipe in layout.pipes:
		if pipe.kind == "secondary":
			starts.append(pipe)
	if starts.is_empty():
		for pipe in layout.pipes:
			if pipe.kind == "collector":
				starts.append(pipe)
	if starts.is_empty():
		return
	if m.boost_model.get_child_count() == 1 and starts.size() > 1 and not m._oe_parts.get("hot_v_single_turbo", false):
		for pipe in layout.pipes: # a single turbo takes all the gas, so it sits after the halves have merged
			if pipe.kind == "collector":
				starts = [pipe]
				break
	build_charge_loop(m) # clears the old pipes; drawn again below, once the turbos are in place
	var inverse := m.transform.affine_inverse()
	var crank: Vector3 = m.transform * m._crank_node.position
	var hot := BoostHardware._material(EXHAUST_COLOR, 0.6, 0.5)
	var ducts: Array[PackedVector3Array] = []
	var duct_radii: Array[float] = []
	var necks: Array[Array] = []
	# where a collector's feeders are redrawn to meet it, the turbo follows the pipe as drawn, not as routed
	var drawn := {}
	for pipe in layout.pipes:
		if Exhaust._merges(layout, pipe):
			Exhaust._cluster(layout, pipe, drawn)
	for k in m.boost_model.get_child_count():
		var turbo := m.boost_model.get_child(k) as Node3D
		var pipe: ExhaustLayout.Pipe = starts[mini(k, starts.size() - 1)]
		var inlet: Vector3 = turbo.get_meta("turbine_inlet")
		if m._oe_parts.get("hot_v_single_turbo", false):
			var back_flow := (pipe.pts[1] - pipe.pts[0]).normalized()
			var across := Basis(-back_flow, Vector3.UP, (-back_flow).cross(Vector3.UP))
			var seated := Transform3D(across, _f1_turbo_position(m, crank, back_flow))
			for start in starts: # one turbine takes the gas of both banks
				var top := seated * inlet
				ducts.append(PackedVector3Array([start.pts[0], Vector3(start.pts[0].x, top.y + 0.3, start.pts[0].z), top + Vector3.UP * 0.3, top]))
				duct_radii.append(0.25)
			var out_end: Vector3 = seated * (turbo.get_meta("turbine_outlet") as Vector3)
			ducts.append(PackedVector3Array([out_end, out_end - seated.basis.x * 0.4, _pipe_point(pipe.pts, pipe.pts[0].distance_to(out_end) + 1.0)]))
			duct_radii.append(0.25)
			turbo.transform = inverse * seated
			continue
		var run := _run_from(layout, pipe)
		# a merge funnel ends where its collector does; a pipe that starts at the merge itself needs a short neck first
		var neck: float = _length(_path(pipe, drawn)) if Exhaust._merges(layout, pipe) else minf(FLANGE_NECK, _length(_path(pipe, drawn)))
		var at := _run_point(run, drawn, neck)
		var flow := (_run_point(run, drawn, neck + 0.1) - at).normalized()
		var outboard := at - crank
		outboard.y = 0.0
		var x_axis := outboard - flow * outboard.dot(flow)
		if x_axis.length() < 0.01:
			x_axis = flow.cross(Vector3.UP)
		x_axis = x_axis.normalized()
		var basis := Basis(x_axis, -flow, x_axis.cross(-flow)) # the inlet duct's mouth is the turbo's +Y
		var world := Transform3D(basis, at - basis * inlet)
		# the turbine scroll reaches this far past its inlet, along the run
		var span := inlet.y * 4.0 / 3.0 + inlet.z + pipe.outer_radii()[0]
		var covered := 0.0
		for part in run:
			var from := maxf(neck - covered, 0.0)
			var to := minf(neck + span - covered, _length(_path(part, drawn)))
			if to > from:
				part.gap = Vector2(from, to)
			covered += _length(_path(part, drawn))
		var exit: Vector3 = world * (turbo.get_meta("turbine_outlet") as Vector3)
		var back := _run_point(run, drawn, neck + span)
		var onward := (_run_point(run, drawn, neck + span + 0.1) - back).normalized()
		var elbow := PackedVector3Array()
		var reach := exit.distance_to(back) * 0.4
		for i in 17: # leaves along the shaft and arrives along the pipe, so neither end shows a slot
			elbow.append(exit.bezier_interpolate(exit - x_axis * reach, back - onward * reach, back, i / 16.0))
		ducts.append(elbow)
		# the elbow opens out to whatever it meets, which on a short collector is the catalyst's body
		var back_r: float = pipe.outer_radii()[-1]
		for part in run:
			var path := _path(part, drawn)
			if part.gap.y > 0.0 and part.gap.y < _length(path):
				var sizes: PackedFloat32Array = drawn[part][1] if drawn.has(part) else part.outer_radii()
				back_r = Exhaust._stretch(path, sizes, Vector2(part.gap.y, INF))[1][0]
		duct_radii.append(back_r)
		# the manifold necks into the turbine housing's smaller inlet
		var rho := inlet.y / 3.0
		var flange_r: float = pipe.outer_radii()[-1] if Exhaust._merges(layout, pipe) else pipe.outer_radii()[0]
		necks.append([PackedVector3Array([at, at + flow * rho * 2.5]), flange_r, rho * 1.15])
		turbo.transform = inverse * world
	build_charge_loop(m)
	var loop := m.get_node("ChargeLoop")
	for i in ducts.size():
		var outlet_r: float = minf(duct_radii[i], 0.28) # the drawn turbine outlet's size
		_exhaust_tube(loop, "ExhaustDuct%d" % i, inverse * ducts[i], outlet_r, duct_radii[i], hot)
	for i in necks.size():
		_exhaust_tube(loop, "TurbineInlet%d" % i, inverse * (necks[i][0] as PackedVector3Array), necks[i][1], necks[i][2], hot)


# A pipe and the ones it flows into, in order.
static func _run_from(layout: ExhaustLayout, pipe: ExhaustLayout.Pipe) -> Array[ExhaustLayout.Pipe]:
	var run: Array[ExhaustLayout.Pipe] = [pipe]
	var index := layout.pipes.find(pipe)
	for next in range(index + 1, layout.pipes.size()):
		if layout.pipes[next].feeders.has(index):
			run.append(layout.pipes[next])
			index = next
	return run


static func _path(pipe: ExhaustLayout.Pipe, drawn: Dictionary) -> PackedVector3Array:
	return drawn[pipe][0] if drawn.has(pipe) else pipe.pts


static func _length(path: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i - 1].distance_to(path[i])
	return total


static func _run_point(run: Array[ExhaustLayout.Pipe], drawn: Dictionary, along: float) -> Vector3:
	for pipe in run:
		var path := _path(pipe, drawn)
		var length := _length(path)
		if along <= length or pipe == run[-1]:
			return _pipe_point(path, along)
		along -= length
	return Vector3.ZERO


# The point `along` scene units down a pipe from its start, or its end.
static func _pipe_point(path: PackedVector3Array, along: float) -> Vector3:
	for i in range(1, path.size()):
		var step := path[i - 1].distance_to(path[i])
		if along <= step:
			return path[i - 1].lerp(path[i], along / maxf(step, 1e-6))
		along -= step
	return path[path.size() - 1]


# On the crank's plane of symmetry with the shaft along the crank, as article 5.1.4 requires. No published drawing places it fore and aft or
# gives its height, so it goes to the first clear spot behind the block, on top of the bellhousing.
static func _f1_turbo_position(m: Node3D, crank: Vector3, flow: Vector3) -> Vector3:
	var block: AABB = m.transform * m.chassis_envelope()
	var behind := maxf(flow.dot(block.position - crank), flow.dot(block.end - crank))
	var at := crank + flow * (behind + 1.2)
	return Vector3(at.x, crank.y + CarDrivetrain.BELL_R + 0.6, at.z) # 0.6: the scroll below the shaft


# The compressed-air side: a pipe from each compressor outlet to the intercooler (only when the spec has one), from there into the plenums
# over the intake mouths, and so through the drawn throttles to the ports; without a cooler the outlet pipes run straight to the plenums. Each
# leaves the compressor upward, the way its outlet points. Without an intercooler_placement override the cooler's place is a guess,
# above the engine; the override can give a real position, size, rotation and charge-pipe waypoints.
# shortcut: a plenum is a plain pipe over a row of mouths, not the maker's manifold; model that when its drawings are sourced.
static func build_charge_loop(m: Node3D) -> void:
	var old := m.get_node_or_null("ChargeLoop")
	if old != null:
		old.free()
	if not is_turbo_set(m) or m.boost_model.get_child_count() == 0:
		return
	var loop := Node3D.new()
	loop.name = "ChargeLoop"
	m.add_child(loop)
	var pipe_mat := BoostHardware._material(Color(0.6, 0.62, 0.66), 0.8, 0.35)
	var feeds := _plenums(m, loop, pipe_mat) # the -X end of each
	var turbos: int = m.boost_model.get_child_count()
	var placement: Dictionary = m._spec.intercooler_placement
	var origin := _placement_origin(m)
	if m._spec.intercooler_effectiveness > 0.0:
		var size := Vector3(3.0, 1.3, 0.6)
		var size_mm := _placement_vec(placement, "size_mm")
		if size_mm != Vector3.INF:
			size = size_mm * MM
		var cooler := BoostHardware.make_intercooler(size.x, size.y, size.z)
		var position_mm := _placement_vec(placement, "position_mm")
		cooler.position = origin + position_mm * MM if position_mm != Vector3.INF else _generic_cooler_position(m, feeds)
		var rotation := _placement_vec(placement, "rotation_deg")
		if rotation != Vector3.INF:
			cooler.rotation_degrees = rotation
		loop.add_child(cooler)
		var inlet: Vector3 = cooler.transform * (cooler.get_meta("inlet") as Vector3)
		var outlet: Vector3 = cooler.transform * (cooler.get_meta("outlet") as Vector3)
		var route_out := _placement_route(placement, "outlet_route_mm", origin)
		if not route_out.is_empty() and feeds.size() == 1:
			var points := PackedVector3Array([outlet])
			points.append_array(route_out)
			points.append(feeds[0])
			charge_pipe(loop, "CoolerToPlenum0", points, 0.2, pipe_mat)
		else:
			for i in feeds.size():
				charge_pipe(loop, "CoolerToPlenum%d" % i, PackedVector3Array([outlet, Vector3(feeds[i].x - 0.5, feeds[i].y, lerpf(outlet.z, feeds[i].z, 0.7)), feeds[i]]), 0.2, pipe_mat)
		var route_in := _placement_route(placement, "inlet_route_mm", origin)
		if not route_in.is_empty() and turbos == 1:
			var points := PackedVector3Array([_turbo_outlet(m.boost_model.get_child(0) as Node3D)])
			points.append_array(route_in)
			points.append(inlet)
			charge_pipe(loop, "ToCooler0", points, 0.2, pipe_mat)
		else:
			for k in turbos:
				_outlet_pipe(loop, "ToCooler%d" % k, m.boost_model.get_child(k) as Node3D, inlet, pipe_mat)
	else:
		for k in maxi(turbos, feeds.size()):
			_outlet_pipe(loop, "ToPlenum%d" % k, m.boost_model.get_child(k % turbos) as Node3D, feeds[k % feeds.size()], pipe_mat)


# The crank's position in the engine model's own space. Placement positions and route waypoints are given from the crank, the same
# reference the exhaust anchors use, so a preset does not depend on the model's build origin.
static func _placement_origin(m: Node3D) -> Vector3:
	return m._crank_node.position if m._crank_node != null else Vector3.ZERO


static func _generic_cooler_position(m: Node3D, feeds: Array[Vector3]) -> Vector3:
	var throttle: Vector3 = m._throttle_local
	var top := throttle.y + 1.8
	for feed in feeds:
		top = maxf(top, feed.y + 1.3) # clear of the plenums
	return Vector3(throttle.x, top, throttle.z + 1.4)


# One [x, y, z] entry from a visual placement dictionary, or Vector3.INF when it is absent or malformed. The value is returned as
# written: the caller multiplies lengths by MM and keeps rotation in degrees.
static func _placement_vec(placement: Dictionary, key: String) -> Vector3:
	if not placement.has(key):
		return Vector3.INF
	var value: Variant = placement[key]
	if not (value is Array) or (value as Array).size() != 3:
		return Vector3.INF
	var a: Array = value
	for v in a:
		if not (v is float or v is int):
			return Vector3.INF
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


# Waypoints for a charge-pipe route, in scene units in the engine model's space. An empty result (or malformed data) keeps the
# generic elbow.
static func _placement_route(placement: Dictionary, key: String, origin: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	if not placement.has(key):
		return out
	var value: Variant = placement[key]
	if not (value is Array):
		return out
	for item in value:
		if not (item is Array) or (item as Array).size() != 3:
			return PackedVector3Array()
		var a: Array = item
		for v in a:
			if not (v is float or v is int):
				return PackedVector3Array()
		out.append(origin + Vector3(float(a[0]), float(a[1]), float(a[2])) * MM)
	return out


static func _turbo_outlet(turbo: Node3D) -> Vector3:
	return turbo.transform * (turbo.get_meta("compressor_outlet") as Vector3)


static func _outlet_pipe(loop: Node3D, pipe_name: String, turbo: Node3D, to: Vector3, mat: Material) -> void:
	var outlet := _turbo_outlet(turbo)
	charge_pipe(loop, pipe_name, PackedVector3Array([outlet, Vector3(outlet.x, lerpf(outlet.y, to.y, 0.7), outlet.z), to]), 0.2, mat)


# Without these the charge pipe would feed one throttle and leave the other mouths open to the air. One per row of mouths, rows that would
# overlap sharing one; the stacks end inside. Returns the middle of each one's -X end.
static func _plenums(m: Node3D, loop: Node3D, mat: Material) -> Array[Vector3]:
	var mouth_r: float = m._spec.throttle_bore_mm * 0.5 * MM * 1.45 # IntakeModel.STACK_FLARE
	var rows: Array[Array] = []
	for mouth: Vector3 in m._intake_mouths:
		var found := false
		for row in rows:
			if Vector2(row[0].y - mouth.y, row[0].z - mouth.z).length() < 2.6 * mouth_r:
				row.append(mouth)
				found = true
				break
		if not found:
			rows.append([mouth])
	var feeds: Array[Vector3] = []
	for i in rows.size():
		var low: Vector3 = rows[i][0]
		var high: Vector3 = rows[i][0]
		for mouth: Vector3 in rows[i]:
			low = low.min(mouth)
			high = high.max(mouth)
		var centre := (low + high) * 0.5
		var radius := mouth_r * 1.3 + Vector2(high.y - low.y, high.z - low.z).length() * 0.5
		var a := Vector3(low.x - mouth_r * 1.5, centre.y, centre.z)
		var b := Vector3(high.x + mouth_r * 1.5, centre.y, centre.z)
		charge_pipe(loop, "Plenum%d" % i, PackedVector3Array([a, b]), radius, mat)
		for end in [a, b]:
			BoostHardware._cylinder("Plenum%dEnd%d" % [i, int(end == b)], radius, radius, 0.02, end, mat, loop)
		feeds.append(a)
	return feeds


# A short exhaust piece, built like the exhaust's own tubes, its radius changing evenly along it.
static func _exhaust_tube(parent: Node3D, pipe_name: String, points: PackedVector3Array, from_r: float, to_r: float, mat: Material) -> void:
	var path := ExhaustLayout._spline(Array(points)) if points.size() > 2 and points.size() < 17 else points
	var radii := PackedFloat32Array()
	for i in path.size():
		radii.append(lerpf(from_r, to_r, float(i) / (path.size() - 1)))
	var node := MeshInstance3D.new()
	node.name = pipe_name
	node.mesh = Exhaust._tube(path, radii, false, Exhaust.WALL)
	node.material_override = mat
	node.set_meta("path", path)
	parent.add_child(node)


# A round pipe swept through the points; more than two points make a smooth bend.
static func charge_pipe(parent: Node3D, pipe_name: String, points: PackedVector3Array, radius: float, mat: Material) -> void:
	var path := ExhaustLayout._spline(Array(points)) if points.size() > 2 else points
	if path[0].distance_to(path[-1]) < 0.01:
		return
	var rings: Array[Basis] = []
	var dir := (path[1] - path[0]).normalized()
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT).normalized()
	for i in path.size():
		var next := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		side = (Quaternion(dir, next) * side).normalized() # carried along the path, so the tube does not twist
		dir = next
		rings.append(Basis(side, dir, side.cross(dir)))
	var node := BoostHardware._mesh_node(pipe_name, BoostHardware._grid(path.size() - 1, 20, func(i: int, j: int) -> Vector3:
		var a := TAU * float(j) / 20.0
		return path[i] + rings[i] * Vector3(cos(a), 0.0, sin(a)) * radius), mat, parent)
	node.set_meta("path", path)


# Turns a turbo's drawn wheels with shaft_rpm, capped (DRAWN_RPM_CAP).
static func update(m: Node3D, shaft_rpm: float, crank_rpm: float, dt: float) -> void:
	if m.boost_model == null:
		return
	if is_turbo_set(m): # a blower is geared to the crank and is posed with it, in EngineModel.update_crank
		for part in m.boost_model.get_children():
			BoostHardware.spin(part, minf(shaft_rpm, BoostHardware.DRAWN_RPM_CAP), dt)
