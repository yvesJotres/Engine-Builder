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
const EXHAUST_COLOR := Color(0.55, 0.5, 0.46)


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
		if m._preset_id == "kawasaki_h2r":
			_attach_h2r_blower(m, spec)
		return
	# a multi-bank engine gets one turbo per bank (a twin-turbo V6, the quad-turbo W16); a single-bank or single-turbo one gets one.
	# Formula 1 allows one (2022 technical regulations, article 5.1.4), whatever header the panel saves.
	m.boost_model = Node3D.new()
	m.boost_model.name = "TurboSet"
	m.boost_model.set_meta("boost_kind", "turbo") # not the name: a rebuild keeps the old node a frame longer, so Godot renames this one
	var count: int = 1 if spec.header == "turbo" or m._preset_id == "amg_v6_w17" else mini(groups.size(), 4)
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
	var case_top := GearboxModel.mainshaft_position(Vector3.ZERO, spec).y + maxf(GearboxModel.main_tip_radius(spec), GearboxModel.counter_tip_radius(spec)) + GearboxModel.CASE_GAP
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
	var blower := BoostHardware.make_centrifugal_blower(69.0, duct_top, case_top - shaft.y)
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


# Seats each drawn turbo on the exhaust: its turbine inlet at the start of a secondary (a twin-turbo's bank merge) or of the collector.
# The shaft lies along that pipe and the gas leaves along it, except where a reference shows otherwise: the Bugatti W16's compressors face
# outboard, and the F1 car's single turbo sits on the centre line. The pipes already exist and are not changed, and the sim's exhaust model
# still has no turbine in the path. layout is an ExhaustLayout in this model's parent space.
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
	build_charge_loop(m) # clears the old pipes; drawn again below, once the turbos are in place
	var inverse := m.transform.affine_inverse()
	var crank: Vector3 = m.transform * m._crank_node.position
	var hot := BoostHardware._material(EXHAUST_COLOR, 0.6, 0.5)
	var ducts: Array[PackedVector3Array] = []
	for k in m.boost_model.get_child_count():
		var turbo := m.boost_model.get_child(k) as Node3D
		var pipe: ExhaustLayout.Pipe = starts[mini(k, starts.size() - 1)]
		var flow := (pipe.pts[1] - pipe.pts[0]).normalized()
		var x_axis := -flow # the turbine's exit end is its -X side
		if m._preset_id == "bugatti_centodieci":
			var out := pipe.pts[0] - crank
			out.y = 0.0
			x_axis = (out - flow * out.dot(flow)).normalized()
		var y_axis := Vector3.UP - x_axis * Vector3.UP.dot(x_axis)
		if y_axis.length() < 0.01:
			y_axis = Vector3(0.0, 0.0, 1.0) - x_axis * x_axis.z
		y_axis = y_axis.normalized()
		var basis := Basis(x_axis, y_axis, x_axis.cross(y_axis))
		var inlet: Vector3 = turbo.get_meta("turbine_inlet")
		var world := Transform3D(basis, pipe.pts[0] - basis * inlet)
		if m._preset_id == "amg_v6_w17":
			world.origin = _f1_turbo_position(m, crank, flow)
			for start in starts: # one turbine takes the gas of both banks
				var top := world * inlet
				ducts.append(PackedVector3Array([start.pts[0], Vector3(start.pts[0].x, top.y + 0.3, start.pts[0].z), top + Vector3.UP * 0.3, top]))
		elif x_axis.dot(flow) > -0.5: # the turbine blows inboard: an elbow back to its own pipe
			var exit: Vector3 = world * (turbo.get_meta("turbine_outlet") as Vector3)
			ducts.append(PackedVector3Array([exit, exit - x_axis * 0.4 + flow * 0.2, pipe.pts[0] + flow * 1.6 - x_axis * 0.3, pipe.pts[0] + flow * 2.0]))
		turbo.transform = inverse * world
	build_charge_loop(m)
	var loop := m.get_node("ChargeLoop")
	for i in ducts.size():
		charge_pipe(loop, "ExhaustDuct%d" % i, inverse * ducts[i], 0.25, hot)


# On the crank's plane of symmetry with the shaft along the crank, as article 5.1.4 requires. No published drawing places it fore and aft or
# gives its height, so it goes to the first clear spot behind the block, on top of the bellhousing.
static func _f1_turbo_position(m: Node3D, crank: Vector3, flow: Vector3) -> Vector3:
	var block: AABB = m.transform * m.chassis_envelope()
	var behind := maxf(flow.dot(block.position - crank), flow.dot(block.end - crank))
	var at := crank + flow * (behind + 1.2)
	return Vector3(at.x, crank.y + CarDrivetrain.BELL_R + 0.6, at.z) # 0.6: the scroll below the shaft


# The compressed-air side: a pipe from each compressor outlet to the intercooler (only when the spec has one), and from there to the throttle
# body; without a cooler the pipe runs straight from the outlet to the throttle. Each leaves the compressor upward, the way its outlet points.
# The cooler's place is a guess: above the engine, in front of the throttle. The drawn path matches the sim's: compressor -> cooler ->
# throttle -> manifold.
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
	var throttle: Vector3 = m._throttle_local
	var target := throttle
	var pipe_name := "ToThrottle%d"
	if m._spec.intercooler_effectiveness > 0.0:
		var cooler := BoostHardware.make_intercooler(3.0, 1.3, 0.6)
		cooler.position = throttle + Vector3(0.0, 1.8, 1.4)
		loop.add_child(cooler)
		target = cooler.position + (cooler.get_meta("inlet") as Vector3)
		pipe_name = "ToCooler%d"
		charge_pipe(loop, "CoolerToThrottle", PackedVector3Array([cooler.position + (cooler.get_meta("outlet") as Vector3), throttle]), 0.2, pipe_mat)
	for k in m.boost_model.get_child_count():
		var turbo := m.boost_model.get_child(k) as Node3D
		var outlet: Vector3 = turbo.transform * (turbo.get_meta("compressor_outlet") as Vector3)
		charge_pipe(loop, pipe_name % k, PackedVector3Array([outlet, Vector3(outlet.x, lerpf(outlet.y, target.y, 0.7), outlet.z), target]), 0.2, pipe_mat)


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
	BoostHardware._mesh_node(pipe_name, BoostHardware._grid(path.size() - 1, 20, func(i: int, j: int) -> Vector3:
		var a := TAU * float(j) / 20.0
		return path[i] + rings[i] * Vector3(cos(a), 0.0, sin(a)) * radius), mat, parent)


# Turns the drawn wheels. A turbo follows shaft_rpm; a blower its own drive ratio x crank speed. The drawn speed is capped (DRAWN_RPM_CAP).
static func update(m: Node3D, shaft_rpm: float, crank_rpm: float, dt: float) -> void:
	if m.boost_model == null:
		return
	var turbo := is_turbo_set(m)
	var rpm := minf(shaft_rpm if turbo else crank_rpm * m._spec.supercharger_drive_ratio, BoostHardware.DRAWN_RPM_CAP)
	for part in (m.boost_model.get_children() if turbo else [m.boost_model]):
		BoostHardware.spin(part, rpm, dt)
