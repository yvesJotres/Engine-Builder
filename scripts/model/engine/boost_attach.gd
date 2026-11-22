extends RefCounted

# Forced-induction placement for EngineModel: where the turbo or blower is drawn, how it is seated on the exhaust, the compressed-air
# loop to the throttle, and the wheel spin. Moved out of engine_model.gd unchanged (a pure move: same code, same node names, same
# creation order). Every function takes the model as `m` and the state stays on the model (_boost, _ports, _port_directions,
# _throttle_local, _preset_id, _spec), so nothing outside this file changes how it reaches them. Preloaded, not class_name, like
# the other model helpers, so an OTA patch can add it without touching the global class list.

const MM := Units.MM_TO_SCENE

# Turns the drawn wheels. A turbo follows the sim's shaft speed (zero for engines without a shaft model: their wheels stand still,
# because no spin model exists to show). A blower turns at its sourced 9.2 x crank speed. Cosmetic cap: a wheel at 100,000 rpm
# would only strobe at 60 fps, so the drawn speed is limited to 900 rpm; the rpm is not otherwise changed.
const BLOWER_RATIO := 9.2 # Kawasaki: 1.15 step gear x 8 planetary
const DRAWN_RPM_CAP := 900.0


# Forced-induction hardware beside the engine (BoostHardware), drawn only for engines that have a compressor. WHAT IS DRAWN IS A STAND-IN
# for the turbo: only the catalogue Garrett GTX3076R's wheel sizes exist (assets/turbo_parts), so every turbo engine shows that shape,
# marked with the meta "visual_placeholder"; it is not any car's own turbo. A blower is drawn only for the H2R, whose 69 mm impeller is
# sourced; its position, and the turbo's, are visual guesses and the exhaust pipes are not routed through them.
static func attach(m: Node3D, spec: EngineSpec) -> void:
	m._boost = null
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
		if m._preset_id != "kawasaki_h2r":
			return
		var g0: Dictionary = groups[0]
		m._boost = BoostHardware.make_centrifugal_blower(69.0)
		m._boost.position = g0.centre / g0.n - g0.dir * (bore * 2.2) + Vector3(0.0, bore * 0.6, 0.0)
		m._boost.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		m.add_child(m._boost)
		return
	# a multi-bank engine gets one turbo per bank (a twin-turbo V6, the quad-turbo W16); a single-bank or single-turbo one gets one
	m._boost = Node3D.new()
	m._boost.name = "TurboSet"
	var count: int = 1 if spec.header == "turbo" else mini(groups.size(), 4)
	for k in count:
		var g: Dictionary = groups[k]
		var t := BoostHardware.make_turbo(BoostHardware.load_part())
		t.set_meta("visual_placeholder", "catalogue GTX3076R shape; not this car's turbo")
		t.position = g.centre / g.n + g.dir * (bore * 1.5 + 0.6)
		t.rotation_degrees = Vector3(0.0, 90.0, 0.0) # shaft across the engine, not along the crank
		m._boost.add_child(t)
	m.add_child(m._boost)


# Seats each drawn turbo on the exhaust: its turbine inlet at the start of a secondary (a twin-turbo's bank merge) or of the collector,
# and the gas leaving the turbine along that pipe. The pipes already exist and are not changed: the pipe's first stretch overlaps the
# turbine outlet, and the sim's exhaust model still has no turbine in the path. The compressor side is not connected to any intake pipe.
# layout is an ExhaustLayout in this model's parent space.
static func place(m: Node3D, layout: ExhaustLayout) -> void:
	if m._boost == null or m._boost.name != "TurboSet":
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
	var inverse := m.transform.affine_inverse()
	for k in m._boost.get_child_count():
		var turbo := m._boost.get_child(k) as Node3D
		var pipe: ExhaustLayout.Pipe = starts[mini(k, starts.size() - 1)]
		var flow := (pipe.pts[1] - pipe.pts[0]).normalized()
		var x_axis := -flow # the turbine's exit end is its -X side
		var y_axis := Vector3.UP - x_axis * Vector3.UP.dot(x_axis)
		if y_axis.length() < 0.01:
			y_axis = Vector3(0.0, 0.0, 1.0) - x_axis * x_axis.z
		y_axis = y_axis.normalized()
		var basis := Basis(x_axis, y_axis, x_axis.cross(y_axis))
		var inlet: Vector3 = turbo.get_meta("turbine_inlet")
		var world := Transform3D(basis, pipe.pts[0] - basis * inlet)
		turbo.transform = inverse * world
	build_charge_loop(m)


# The compressed-air side: a pipe from each compressor outlet to the intercooler (only when the spec has one), and from there to the throttle
# body; without a cooler the pipe runs straight from the outlet to the throttle. Placement is a guess: the cooler hangs above the engine, in
# front of the throttle. Straight tubes, no bends. The drawn path matches the sim's: compressor -> cooler -> throttle -> manifold.
static func build_charge_loop(m: Node3D) -> void:
	var old := m.get_node_or_null("ChargeLoop")
	if old != null:
		old.free()
	if m._boost == null or m._boost.name != "TurboSet" or m._boost.get_child_count() == 0:
		return
	var loop := Node3D.new()
	loop.name = "ChargeLoop"
	m.add_child(loop)
	var pipe_mat := BoostHardware._material(Color(0.6, 0.62, 0.66), 0.8, 0.35)
	var throttle: Vector3 = m._throttle_local
	var cooler_in := Vector3.ZERO
	var cooler_out := throttle
	if m._spec != null and m._spec.intercooler_effectiveness > 0.0:
		var cooler := BoostHardware.make_intercooler(3.0, 1.3, 0.6)
		cooler.position = throttle + Vector3(0.0, 1.8, 1.4)
		loop.add_child(cooler)
		cooler_in = cooler.position + (cooler.get_meta("inlet") as Vector3)
		cooler_out = cooler.position + (cooler.get_meta("outlet") as Vector3)
	for k in m._boost.get_child_count():
		var turbo := m._boost.get_child(k) as Node3D
		var outlet: Vector3 = turbo.transform * (turbo.get_meta("compressor_outlet") as Vector3)
		var target := cooler_in if m._spec.intercooler_effectiveness > 0.0 else throttle
		charge_pipe(loop, "ToCooler%d" % k if m._spec.intercooler_effectiveness > 0.0 else "ToThrottle%d" % k, outlet, target, 0.2, pipe_mat)
	if m._spec.intercooler_effectiveness > 0.0:
		charge_pipe(loop, "CoolerToThrottle", cooler_out, throttle, 0.2, pipe_mat)


static func charge_pipe(parent: Node3D, pipe_name: String, a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	var length := a.distance_to(b)
	if length < 0.01:
		return
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = length
	cm.radial_segments = 20
	var mi := MeshInstance3D.new()
	mi.name = pipe_name
	mi.mesh = cm
	mi.material_override = mat
	var y := (b - a).normalized()
	var x := y.cross(Vector3.UP if absf(y.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	parent.add_child(mi)


static func update(m: Node3D, shaft_rpm: float, crank_rpm: float, dt: float) -> void:
	if m._boost == null:
		return
	var blower: bool = m._boost.name == "CentrifugalBlower"
	var rpm := minf(crank_rpm * BLOWER_RATIO if blower else shaft_rpm, DRAWN_RPM_CAP)
	if blower:
		BoostHardware.spin(m._boost, rpm, dt)
	else:
		for t in m._boost.get_children():
			BoostHardware.spin(t, rpm, dt)
