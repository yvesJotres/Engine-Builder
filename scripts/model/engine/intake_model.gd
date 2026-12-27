class_name IntakeModel
extends RefCounted


# The intake drawing: throttle bodies with their plates, velocity stacks, the fuel rail, the two-stroke carburettor and
# reed block, and the airbox. Builds into an EngineModel, which keeps the state the physics and the tank read.

const HeadR1M := preload("res://scripts/model/engine/head_r1m.gd")
const MM := Units.MM_TO_SCENE

const STOCK_STACK_LENGTH := 0.35 # scene units, 35 mm stock stack between each throttle body and the airbox; the aftermarket stack length is set in the panel

const HEAD_TO_THROTTLE := 0.3 # scene units, the throttle body sits this close to the head: the intake manifold is the long part

const STACK_FLARE := 1.45 # the stack mouth is this many times the throttle bore

const CLEANER_X := -0.95 # scene units, where the Sportster's manifold reaches its air cleaner
const CLEANER_RADIUS := 0.8
const CLEANER_WIDTH := 0.45

const CARB_DIR := Vector3(0.0, 0.0, -1.0) # the carburettor bell faces straight back

const RUNNER_DIR := Vector3(0.0, 0.4, -0.917) # the intake runs up and back from the rear of the head, toward the airbox

# Throttle body length, as a share of its bore. A motorcycle body has to hold the butterfly, its shaft and bushes and the
# injector boss, and nothing else, so it comes out about one and a bit bores long: a 32 mm body is a 38-40 mm casting, not
# the 60 mm bar it was drawn as. Set from that proportion rather than as a fixed length so a 45 mm body (R1) stays
# proportional to a 32 mm one (CBR250RR). Real castings for sale quote the bore, not the length, so this is the ratio a
# parts-bin dimension check lands on, not a measured part: ESTIMATE.
const DRAWN_INTAKE_MAX := 0.6 # scene units, 60 mm from throttle body to the stack: ESTIMATE from photos
const OPEN_TUBE_WALL := 0.035 # scene units, 3.5 mm: the wall of a cast aluminium throttle body at its bore
const BODY_LENGTH_FACTOR := 1.2 # body length over bore, 1.2 bores
const BODY_LENGTH_MIN := 0.30 # scene units, 30 mm: even a tiny body has room for the shaft and plate
const BODY_LENGTH_MAX := 0.55 # scene units, 55 mm: a big-bore body stops growing with the bore


# Builds one four-stroke intake: the runner from the head to the throttle body, the body with its plate, and the stack.
static func build_runner(model: EngineModel, bank: Node3D, x: float, bore: float, deck: float, head_h: float, index: int, xf: Transform3D, alu: Material, steel: Material, inboard := -1.0) -> void:
	# intake: a runner from the valley side of the head to the throttle body, as long as the airflow model's runner.
	# inboard is +1 when the valley lies toward +z (a bank leaning back) and -1 when it lies toward -z (a bank leaning
	# forward, or an upright cylinder, whose intake is at the rear)
	var runner_r := sqrt(Cylinder.runner_area_of(model._spec) / PI) * Units.M_TO_SCENE
	var throttle_r := model._spec.throttle_bore_mm * 0.5 * MM
	var body_length := clampf(2.0 * throttle_r * BODY_LENGTH_FACTOR, BODY_LENGTH_MIN, BODY_LENGTH_MAX)
	var side := signf(inboard) if absf(inboard) > 0.001 else -1.0
	var port := Vector3(x, deck + head_h * 0.5, side * model.head_half_depth(bore))
	var dir := Vector3(RUNNER_DIR.x, RUNNER_DIR.y, absf(RUNNER_DIR.z) * side).normalized()
	var port_dir := Vector3(0.0, 0.0, side)
	if HeadR1M.fits(model): # a down-draught port, its flange leaning back
		port = HeadR1M.intake_port(x, deck)
		port_dir = HeadR1M.intake_direction(false)
		dir = HeadR1M.intake_direction(true)
	# the throttle body bolts to the head, as on a real bike; the long intake manifold runs from it back to the airbox
	var stub_end := port + port_dir * 0.10
	var at := stub_end + dir * HEAD_TO_THROTTLE
	var intake_mark := bank.get_child_count()
	var joint_end := at - dir * body_length * 0.5
	var joint := _open_joint(bank, port, stub_end, runner_r, alu)
	joint.name = "IntakePortJoint%d" % index
	joint.set_meta("port", port)
	joint.set_meta("end", stub_end)
	if joint_end.distance_to(stub_end) > 0.001:
		_open_joint(bank, stub_end, joint_end, runner_r, alu, throttle_r + 0.04).name = "IntakeBendJoint%d" % index
	var rubber := EngineModel._mat(Color(0.06, 0.06, 0.07), 0.8)
	var body_end := at + dir * body_length * 0.5
	var open_stacks := model._spec.resolved_intake_display() == "velocity_stack"
	var stack_length := maxf(1.0, model._spec.velocity_stack_length_mm) * MM if open_stacks else STOCK_STACK_LENGTH
	var drawn := model._spec.runner_length_m * Units.M_TO_SCENE
	if EngineModel.AirCleaner.has(model._preset_id):
		drawn = minf(drawn, DRAWN_INTAKE_MAX) # the tuned length runs on inside the head and air box, so it is not drawn as pipe
	var manifold_start := at + dir * drawn
	if open_stacks:
		# The stack must sit beyond the throttle outlet, even with a short tuned runner.
		manifold_start = body_end + dir * maxf(drawn - body_length * 0.5, OPEN_TUBE_WALL)
	var manifold_end := manifold_start + dir * stack_length
	if _has_side_cleaner(model): # both manifolds meet in the valley and turn out to the right; the physics runner length is not drawn
		var mid: Vector3 = xf * at
		manifold_start = xf.affine_inverse() * Vector3(mid.x, mid.y, 0.0)
		manifold_end = xf.affine_inverse() * Vector3(CLEANER_X, mid.y, 0.0)
	_open_joint(bank, body_end, manifold_start, throttle_r + 0.04, rubber).name = "IntakeManifold%d" % index
	var stack_material := alu if open_stacks else rubber
	_open_joint(bank, manifold_start, manifold_end, throttle_r + 0.04, stack_material, throttle_r * STACK_FLARE).name = "IntakeStack%d" % index
	var stack_end := manifold_end
	model._intake_mouths.append(xf * stack_end)
	model.airbox_direction = dir
	_tag_intake(bank, intake_mark)
	var body := Node3D.new() # the Y axis runs along the flow
	body.position = at
	body.quaternion = Quaternion(Vector3.UP, dir)
	body.name = "ThrottleBody%d" % index
	body.set_meta("length", body_length) # scene units, so a test can hold the drawn body against its bore
	body.set_meta("bore", 2.0 * throttle_r)
	bank.add_child(body)
	model._throttle_bodies.append(body)
	_open_tube(body, throttle_r + 0.04, body_length, EngineModel._mat(Color(0.45, 0.45, 0.48), 0.4)) # open at both ends: the bore and the plate show
	var shaft := EngineModel._add_cyl(body, 0.012, throttle_r * 3.4, Vector3.ZERO, steel) # the shaft runs through the body, its ends stick out past it
	shaft.rotation.x = PI / 2.0 # shaft across the bore
	model._plates.append(EngineModel._add_cyl(body, throttle_r * 0.95, 0.02, Vector3.ZERO, EngineModel._mat(Color(0.82, 0.83, 0.86), 0.3))) # bright plate, so it reads inside the dark bore
	model._high_points.append(xf * (at + Vector3(0.0, throttle_r + 0.1, 0.0)))
	model._injector_points.append(xf * (at + Vector3(0.0, 0.0, side * (throttle_r + 0.04)))) # nozzle on the valley face of each body, aimed down the runner
	if index == 0:
		model._throttle_local = xf * at
		model._injector_local = model._injector_points[0]
		var shaft_end := Vector3(0.0, 0.0, throttle_r * 1.70)
		var actuator: MeshInstance3D
		var cable_stop := shaft_end + Vector3(-0.09, body_length * 0.35, 0.0)
		if model._spec.throttle_link_model == "ride_by_wire":
			actuator = EngineModel._add_box(body, Vector3(0.19, 0.22, 0.14), shaft_end, rubber)
			cable_stop = shaft_end + Vector3(-0.095, 0.036, 0.041)
		else:
			actuator = EngineModel._add_cyl(body, maxf(0.066, throttle_r * 0.68), 0.049, shaft_end, steel)
			actuator.rotation.x = PI * 0.5
			EngineModel._add_box(body, Vector3(0.15, 0.10, 0.085), cable_stop, alu).name = "CableStop"
		actuator.name = "ThrottleActuator"
		model._throttle_cable_local = xf * (body.transform * cable_stop)

# A fuel rail along the nozzles, from one to the next, so the fuel reaches every injector.
static func build_fuel_rail(model: EngineModel, mat: Material) -> void:
	var intake_mark := model.get_child_count()
	for point in model._injector_points:
		_tube(model, point, point + Vector3(0.0, 0.12, 0.0), 0.025, mat)
	for i in model._injector_points.size() - 1:
		var a := model._injector_points[i] + Vector3(0.0, 0.12, 0.0)
		var b := model._injector_points[i + 1] + Vector3(0.0, 0.12, 0.0)
		_tube(model, a, b, 0.03, mat)
		EngineModel._add_cyl(model, 0.045, 0.06, (a + b) * 0.5, EngineModel._mat(Color(0.12, 0.12, 0.13), 0.5)) # the connector at each joint
	_tag_intake(model, intake_mark)

# A carburettor for a two-stroke: a flared bell at the mouth, a throttle plate across the neck, a float bowl below the body,
# and the main jet at the venturi, which is where the fuel comes out.
static func build_carburettor(model: EngineModel, bank: Node3D, x: float, bore: float, bottom: float, xf: Transform3D, index: int) -> void:
	var intake_mark := bank.get_child_count()
	var alu := EngineModel._mat(Color(0.55, 0.56, 0.6), 0.35)
	var black := EngineModel._mat(Color(0.05, 0.05, 0.05), 0.6)
	var back := Vector3(x, bottom - bore * 0.2, -bore * 0.55) # where the bell meets the reed block
	var neck := back + Vector3(0.0, 0.0, -0.3)
	var mouth := back + Vector3(0.0, 0.0, -0.8)
	_cone(bank, back, neck, bore * 0.2, bore * 0.22, alu) # the venturi throat
	_cone(bank, neck, mouth, bore * 0.22, bore * 0.4, alu) # the flared bell mouth
	EngineModel._add_cyl(bank, bore * 0.26, bore * 0.5, back + Vector3(0.0, -bore * 0.32, -0.12), alu) # the float bowl
	EngineModel._add_cyl(bank, bore * 0.09, bore * 0.18, back + Vector3(0.0, -bore * 0.1, -0.12), black) # the bowl's drain plug
	var plate := Node3D.new()
	plate.position = neck
	plate.quaternion = Quaternion(Vector3.UP, Vector3(0.0, 0.0, -1.0))
	bank.add_child(plate)
	var blade := EngineModel._add_cyl(plate, bore * 0.21, 0.02, Vector3.ZERO, black)
	var shaft := EngineModel._add_cyl(plate, 0.012, bore * 0.5, Vector3.ZERO, black)
	shaft.rotation.x = PI / 2.0
	model._plates.append(blade)
	var jet := back + Vector3(0.0, 0.0, -0.22) # main jet in the throat, above the bowl
	model._injector_points.append(xf * jet)
	model._carb_feed_points.append(xf * (back + Vector3(0.0, -bore * 0.32, -0.12 - bore * 0.26)))
	model._high_points.append(xf * (mouth + Vector3(0.0, bore * 0.4 + 0.1, 0.0)))
	model._intake_mouths.append(xf * mouth)
	model.airbox_direction = CARB_DIR
	model._airbox_gap = 0.3
	# the rubber boot from the bell to the airbox, with ribs so it reads as a flexible hose
	var rubber := EngineModel._mat(Color(0.05, 0.05, 0.05), 0.8)
	var boot_end := mouth + CARB_DIR * 0.3
	_cone(bank, mouth, boot_end, bore * 0.4, bore * 0.42, rubber)
	for k in 2:
		EngineModel._add_cyl(bank, bore * 0.44, 0.02, mouth.lerp(boot_end, 0.35 + 0.3 * k), rubber)
	# the carburettor's top cap, over the float bowl and the slide
	EngineModel._add_cyl(bank, bore * 0.2, bore * 0.12, back + Vector3(0.0, bore * 0.32, -0.12), black)
	if index == 0:
		model._throttle_local = xf * neck
		model._injector_local = xf * jet
		model._throttle_cable_local = xf * (back + Vector3(0.0, bore * 0.39, -0.12))
	_tag_intake(bank, intake_mark)

# The reed valve: a cage you can see into, with three petals, each a thin plate hinged at the bottom of the cage and angled open
# toward the carburettor. The petals sit in the crankcase passage, so the cage shows them.
static func build_reed_block(_model: EngineModel, bank: Node3D, x: float, bore: float, bottom: float) -> void:
	var intake_mark := bank.get_child_count()
	var cage := EngineModel._mat(Color(0.08, 0.08, 0.09), 0.55, 0.45)
	var petal := EngineModel._mat(Color(0.42, 0.44, 0.48), 0.35)
	var centre := Vector3(x, bottom - bore * 0.2, -bore * 0.35)
	EngineModel._add_box(bank, Vector3(bore * 0.5, bore * 0.3, bore * 0.4), centre, cage)
	for k in 3:
		var px := x + (k - 1) * bore * 0.16
		var holder := Node3D.new()
		holder.position = Vector3(px, bottom - bore * 0.2 - bore * 0.12, -bore * 0.2)
		holder.rotation.x = deg_to_rad(-24.0) # the petal lifts toward the carburettor
		bank.add_child(holder)
		EngineModel._add_box(holder, Vector3(bore * 0.13, bore * 0.2, bore * 0.012), Vector3(0.0, bore * 0.1, 0.0), petal)
	# the stop: a bar behind the petals that limits how far they open
	EngineModel._add_box(bank, Vector3(bore * 0.55, bore * 0.04, bore * 0.04), Vector3(x, bottom - bore * 0.2, -bore * 0.46), cage)
	_tag_intake(bank, intake_mark)

# The airbox: a housing the stacks and the carburettor mouths breathe from. Its front wall sits over the mouths, the air runs
# from a snorkel at its rear, through a paper element across the box, to the mouths. The housing is see-through, so the element
# and the stacks show. Axis-aligned, so it stays clear of the tank and the frame.
static func build_airbox(model: EngineModel, _spec: EngineSpec, steel: Material) -> void:
	var intake_mark := model.get_child_count()
	var mouth_centre := Vector3.ZERO
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for m in model._intake_mouths:
		mouth_centre += m / model._intake_mouths.size()
		lo = lo.min(m)
		hi = hi.max(m)
	var back := signf(model.airbox_direction.z) if absf(model.airbox_direction.z) > 0.01 else -1.0 # the way the box lies from the mouths: back is -z for the runners
	var width := maxf(0.9, hi.x - lo.x + 0.9)
	var depth := 0.9
	var height := 0.8
	var centre := Vector3(mouth_centre.x, mouth_centre.y, mouth_centre.z + back * (depth * 0.5 - 0.05 + model._airbox_gap)) # the mouths sit 5 mm inside the front wall, or at the end of the boot
	var housing := EngineModel._mat(Color(0.12, 0.12, 0.14), 0.4, 0.85) # mostly solid, so the filter reads as sitting inside the case
	EngineModel._add_box(model, Vector3(width, height, depth), centre, housing)
	var paper := EngineModel._mat(Color(0.86, 0.8, 0.62), 0.9)
	var element_z := centre.z - back * depth * 0.2 # across the box, nearer the snorkel than the mouths
	EngineModel._add_box(model, Vector3(width * 0.84, height * 0.84, 0.1), Vector3(centre.x, centre.y, element_z), paper)
	# the snorkel: out of the rear wall, up and back to the air
	var rear := Vector3(centre.x, centre.y + height * 0.3, centre.z - back * depth * 0.5)
	var snorkel_end := rear + Vector3(0.0, 0.3, -back * 0.3)
	_tube(model, rear, snorkel_end, 0.12, steel)
	EngineModel._add_cyl(model, 0.14, 0.04, snorkel_end, steel) # the lip of the snorkel
	if model._airbox_gap == 0.0:
		# ram-air duct: from the top front of the airbox, forward and up to the air under the screen
		var duct_start := Vector3(centre.x, centre.y + height * 0.5, centre.z - back * depth * 0.4)
		var duct_end := duct_start + Vector3(0.0, 0.25, -back * 0.7)
		_tube(model, duct_start, duct_end, 0.1, steel)
		EngineModel._add_cyl(model, 0.12, 0.04, duct_end, steel) # the mouth of the duct
	_tag_intake(model, intake_mark)

# A V-twin's round air cleaner, as on the Sportster, on the right side between the heads. Size and position are ESTIMATE from photographs.
static func build_side_cleaner(model: EngineModel, steel: Material) -> void:
	var intake_mark := model.get_child_count()
	var at := model._intake_mouths[0] * 0.5 + model._intake_mouths[1] * 0.5
	var out := Vector3(CLEANER_WIDTH, 0.0, 0.0)
	_tube(model, at + out * 0.1, at - out, CLEANER_RADIUS, EngineModel._mat(Color(0.07, 0.07, 0.08), 0.5))
	_tube(model, at - out, at - out * 1.2, CLEANER_RADIUS * 0.8, steel)
	# as ArrayMesh: ClipCheck reads a CylinderMesh as a capsule, which puts a ball of this radius past each face
	for i in range(intake_mark, model.get_child_count()):
		var part := model.get_child(i) as MeshInstance3D
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, (part.mesh as PrimitiveMesh).get_mesh_arrays())
		part.mesh = mesh
	_tag_intake(model, intake_mark)


static func _has_side_cleaner(model: EngineModel) -> bool:
	return model._spec.resolved_intake_display() == "side_cleaner"


# A tube along the node's Y axis with its bore open at both ends, built as a real wall: an outer skin, an inner bore
# and a rim at each mouth, so the end reads as a 3.5 mm casting edge instead of a paper edge. Two-sided, so the bore
# shows from either side.
static func _open_tube(parent: Node3D, radius: float, height: float, mat: Material, wall := OPEN_TUBE_WALL, end_radius := -1.0) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var segments := 24
	var top := end_radius if end_radius > 0.0 else radius
	var inner := maxf(radius - wall, radius * 0.4) # never let a thin wall collapse the bore
	var y0 := -height * 0.5
	var y1 := height * 0.5
	# outer skin, normals out
	var outer := verts.size()
	for i in segments + 1:
		var angle := TAU * float(i) / segments
		var n := Vector3(cos(angle), 0.0, sin(angle))
		for y in [y0, y1]:
			verts.append(n * (radius if y == y0 else top) + Vector3(0.0, y, 0.0))
			normals.append(n)
	# bore, normals in
	var bore := verts.size()
	for i in segments + 1:
		var angle := TAU * float(i) / segments
		var n := Vector3(cos(angle), 0.0, sin(angle))
		for y in [y0, y1]:
			verts.append(n * (inner if y == y0 else maxf(top - wall, top * 0.4)) + Vector3(0.0, y, 0.0))
			normals.append(-n)
	for i in segments:
		var a := outer + i * 2
		var b := a + 1
		var c := a + 2
		var d := a + 3
		indices.append_array([a, b, c, b, d, c])
		var ia := bore + i * 2
		var ib := ia + 1
		var ic := ia + 2
		var id := ia + 3
		indices.append_array([ia, ic, ib, ib, ic, id]) # wound the other way, so it faces the bore
	# the rim at each mouth: an annulus from the outer skin to the bore, normal along the axis
	for end in 2:
		var y: float = y0 if end == 0 else y1
		var axis_normal := Vector3(0.0, -1.0 if end == 0 else 1.0, 0.0)
		var rim := verts.size()
		for i in segments + 1:
			var angle := TAU * float(i) / segments
			var n := Vector3(cos(angle), 0.0, sin(angle))
			verts.append(n * (radius if y == y0 else top) + Vector3(0.0, y, 0.0))
			normals.append(axis_normal)
			verts.append(n * (inner if y == y0 else maxf(top - wall, top * 0.4)) + Vector3(0.0, y, 0.0))
			normals.append(axis_normal)
		for i in segments:
			var a := rim + i * 2
			var b := a + 1
			var c := rim + ((i + 1) % segments) * 2
			var d := c + 1
			indices.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, preload("res://scripts/model/parts/mesh_finish.gd").wind(arrays))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var two_sided := mat.duplicate() as StandardMaterial3D
	two_sided.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = two_sided
	parent.add_child(mi)
	return mi

# A cone from a to b: radius r1 at a, r2 at b.
static func _cone(parent: Node3D, a: Vector3, b: Vector3, r1: float, r2: float, mat: Material) -> void:
	var dir := b - a
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = r1
	mesh.top_radius = r2
	mesh.height = dir.length()
	mesh.radial_segments = 24
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = (a + b) * 0.5
	mi.quaternion = Quaternion(Vector3.UP, dir.normalized())
	parent.add_child(mi)

static func _tube(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	var dir := b - a
	var mi := EngineModel._add_cyl(parent, radius, dir.length(), (a + b) * 0.5, mat)
	mi.quaternion = Quaternion(Vector3.UP, dir.normalized())


static func _open_joint(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material, end_radius := -1.0) -> Node3D:
	var joint := Node3D.new()
	joint.position = (a + b) * 0.5
	joint.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	parent.add_child(joint)
	_open_tube(joint, radius, a.distance_to(b), mat, OPEN_TUBE_WALL, end_radius)
	return joint

# Marks the nodes added to parent since from_count as intake, so the intake can be shown on its own.
static func _tag_intake(parent: Node, from_count: int) -> void:
	for i in range(from_count, parent.get_child_count()):
		parent.get_child(i).set_meta("intake", true)
