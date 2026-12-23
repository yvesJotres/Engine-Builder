extends RefCounted

# Drawn ignition: spark plugs, coils, high tension leads, caps and the crank trigger. 1 unit = 100 mm.
# Sources, variants and what is estimated: docs/ignition_references.md. Preloaded by EngineModel like the other helpers.

const Revolved := preload("res://scripts/model/parts/revolved_mesh.gd")

# Coil types other than a stick coil on each plug: lead coils, each listing the cylinders it fires.
const LEAD_COILS := {
	"honda_cbr150r": [[0]], "honda_cbr150r_k45r": [[0]], "kawasaki_ninja_150rr": [[0]], "honda_trx520": [[0]],
	"honda_cbr250rr": [[0], [1]], "honda_cbr250rr_2020": [[0], [1]], "honda_cbr250rr_sp_qs": [[0], [1]],
	"honda_cbr250rr_mc14": [[0, 3], [1, 2]], "harley_sportster_883": [[0, 1]], "yamaha_rd350": [[0], [1]],
}
const SIDE_PLUG := ["harley_sportster_883", "honda_trx520"] # screwed into the left face of the head at an angle
const SIDE_TILT := PI * 0.25 # from the cylinder axis, estimate from photographs
# Toothed trigger rotor on the primary drive end of the crank: preset to tooth slots (0 marks a missing one).
const TRIGGERS := {
	"honda_cbr250rr_mc14": [1, 1, 1, 1, 1, 1, 1, 0], # MC22 manual: 7 projections at 45 degrees
	# OEM parts list "ROTOR,15T"; where the gap sits is estimated
	"kawasaki_zx25r": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0],
	"kawasaki_zx25r_se": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0],
}
const ECU_PRESETS := ["kawasaki_zx25r", "kawasaki_zx25r_se"] # the only ECU with a sourced mounting place
const ECU_SIZE := Vector3(1.3, 0.3, 0.7) # estimate from a photo of the unit in a hand
const STICK_HEAD := 0.19 # coil head above the cover, estimate
const COIL_RISE := 0.25 # lead coil centre above the cover or two-stroke head, estimate
const LEAD_R := 0.035 # 7 mm high tension lead


# Plug dimensions, scene units: thread radius, reach, hex radius across corners.
static func plug_size(spec: EngineSpec, preset: String) -> Vector3:
	if spec.stroke_type == "two_stroke":
		return Vector3(0.07, 0.127, 0.12) # M14, 12.7 mm reach
	if preset in SIDE_PLUG:
		return Vector3(0.06, 0.19, 0.092) # M12, 19 mm reach, 16 mm hex
	return Vector3(0.05, 0.19, 0.092) # M10, 19 mm reach, 16 mm hex


static func well_radius(bore: float) -> float:
	return minf(0.115, bore * 0.215)


# Height of the cam cover's roof at the plug, in bank coordinates.
static func cover_top(m: Node3D, deck: float, head_h: float) -> float:
	var spec: EngineSpec = m._spec
	var lift: float = maxf(spec.intake_lift_mm, spec.exhaust_lift_mm) * 0.01
	var top: float = deck + head_h * 1.1 + 2.0 * m._cam_base() + lift + 0.05
	if m._twin_crown():
		top -= m._cam_base() + lift # the plug gallery sits between the two cam crowns
	return top


# The plug of one cylinder, its electrode at the chamber roof. Returns the highest point of the ignition part on it.
static func plug(m: Node3D, bank: Node3D, xf: Transform3D, index: int, x: float, bore: float, deck: float, head_h: float) -> float:
	var spec: EngineSpec = m._spec
	var preset: String = m._preset_id
	var two_stroke := spec.stroke_type == "two_stroke"
	var size := plug_size(spec, preset)
	var side := preset in SIDE_PLUG
	var axis := Vector3(sin(SIDE_TILT), cos(SIDE_TILT), 0) if side else Vector3.UP
	var node := Node3D.new()
	node.name = "SparkPlug%d" % index
	# a two-stroke head is deeper than the reach: its plug seats on top, over the dome of the chamber
	var seat := Vector3(x, deck + head_h, 0) if two_stroke else Vector3(x, deck - 0.01, 0) + axis * size.y
	node.transform = Transform3D(Basis(Quaternion(Vector3.UP, axis)), seat)
	bank.add_child(node)
	var steel: Material = m._mat(Color(0.66, 0.67, 0.70), 0.28)
	var white: Material = m._mat(Color(0.93, 0.92, 0.88), 0.3)
	var t := size.x
	var reach := size.y
	_turned(node, "Thread", [[0.0, -reach], [t * 0.8, -reach], [t, -reach + 0.012], [t, 0.0], [0.0, 0.0]], steel)
	_turned(node, "Electrode", [[0.0, -reach - 0.012], [0.008, -reach - 0.012], [0.008, -reach], [0.0, -reach]], steel)
	m._add_box(node, Vector3(0.012, 0.004, t * 0.9), Vector3(0, -reach - 0.018, t * 0.45), steel).name = "GroundStrap"
	_turned(node, "Gasket", [[0.0, 0.0], [t * 1.35, 0.0], [t * 1.35, 0.018], [0.0, 0.018]], steel)
	_turned(node, "MetalBody", [[0.0, 0.018], [t * 1.3, 0.018], [t * 1.3, 0.062], [size.z * 0.8, 0.068], [0.0, 0.068]], steel)
	var hex: MeshInstance3D = m._add_cyl(node, size.z, 0.085, Vector3(0, 0.11, 0), steel)
	(hex.mesh as CylinderMesh).radial_segments = 6
	hex.name = "Hex"
	var porcelain := [[0.0, 0.152], [0.057, 0.152], [0.052, 0.19]]
	for i in 5: # flashover ribs
		var y := 0.22 + 0.034 * i
		porcelain.append_array([[0.043, y], [0.048, y + 0.012], [0.048, y + 0.022], [0.043, y + 0.032]])
	porcelain.append_array([[0.038, 0.40], [0.0, 0.40]])
	_turned(node, "CeramicInsulator", porcelain, white)
	_turned(node, "Terminal", [[0.0, 0.40], [0.018, 0.40], [0.018, 0.425], [0.032, 0.44], [0.032, 0.49], [0.018, 0.50], [0.0, 0.50]], steel)
	var top := seat.y + 0.50 * axis.y
	if LEAD_COILS.has(preset):
		if side:
			return top + 0.15
		# the coil sits above the engine, under the tank
		return (deck + head_h if two_stroke else cover_top(m, deck, head_h)) + COIL_RISE + 0.33
	return cover_top(m, deck, head_h) + STICK_HEAD + 0.03


# Coils, leads, caps and the trigger, built once the plugs and covers exist.
static func build(m: Node3D, bore: float) -> void:
	var spec: EngineSpec = m._spec
	var preset: String = m._preset_id
	var black: Material = m._mat(Color(0.06, 0.06, 0.07), 0.55)
	var root := Node3D.new()
	root.name = "Ignition"
	m.add_child(root)
	var plugs: Array[Node3D] = []
	for i in m._banks.size():
		plugs.append(m._banks[i].get_node("SparkPlug%d" % i))
	if LEAD_COILS.has(preset):
		var coils: Array = LEAD_COILS[preset]
		for k in coils.size():
			_lead_coil(m, root, k, coils[k], plugs, bore, black)
	else:
		for i in plugs.size():
			_stick_coil(m, i, plugs[i], bore, black)
	if TRIGGERS.has(preset):
		_trigger(m, root, TRIGGERS[preset])
	if preset in ECU_PRESETS:
		_ecu(m, root, plugs, bore, black)


static func _stick_coil(m: Node3D, index: int, at_plug: Node3D, bore: float, black: Material) -> void:
	var deck := at_plug.position.y - at_plug.basis.y.y * 0.19 + 0.01
	var top: float = cover_top(m, deck, m._head_height(bore)) - at_plug.position.y
	var coil := Node3D.new()
	coil.name = "StickCoil%d" % index
	at_plug.add_child(coil)
	var r := well_radius(bore)
	# rubber boot over the insulator, the slim body up the well, the sealing flange, then the head on the cover
	_turned(coil, "Boot", [[0.048, 0.25], [0.072, 0.25], [0.066, 0.31], [r * 0.82, 0.50], [r * 0.82, 0.54], [0.048, 0.54]], black)
	_turned(coil, "Body", [[0.0, 0.54], [r * 0.72, 0.54], [r * 0.72, top], [0.0, top]], black)
	_turned(coil, "Flange", [[0.0, top], [r * 1.3, top], [r * 1.3, top + 0.03], [0.0, top + 0.03]], black)
	var head_top := top + STICK_HEAD
	m._add_box(coil, Vector3(r * 1.7, STICK_HEAD - 0.03, r * 2.0), Vector3(0, head_top - (STICK_HEAD - 0.03) * 0.5, 0), black).name = "Head"
	var inward := 1.0 if m._banks[index].rotation.x < -0.01 else -1.0
	m._add_box(coil, Vector3(r * 1.1, 0.075, 0.12), Vector3(0, head_top - 0.06, inward * (r + 0.06)), black).name = "Connector"
	if at_plug.has_node("CeramicInsulator"):
		coil.set_meta("plug", index)


static func _lead_coil(m: Node3D, root: Node3D, k: int, cylinders: Array, plugs: Array[Node3D], bore: float, black: Material) -> void:
	var spec: EngineSpec = m._spec
	var iron: Material = m._mat(Color(0.30, 0.31, 0.33), 0.5)
	var mid := Vector3.ZERO
	var caps: Array[Vector3] = []
	var side: bool = m._preset_id in SIDE_PLUG
	for c in cylinders:
		var at_plug := plugs[c]
		var bank := at_plug.get_parent() as Node3D
		var axis := (bank.transform.basis * at_plug.basis.y).normalized()
		var seat := bank.transform * at_plug.position
		var terminal := seat + axis * 0.50
		# the cap grips the terminal; on an upright plug its stem rises until clear of the cover, then turns toward the coil
		var elbow := seat + axis * 0.55
		if not side and spec.stroke_type != "two_stroke":
			var deck := at_plug.position.y - 0.18
			elbow = seat + axis * maxf(0.55, cover_top(m, deck, m._head_height(bore)) + 0.07 - at_plug.position.y)
		var front := (bank.transform.basis * Vector3(0, 0, 1 if bank.rotation.x > -0.01 else -1)).normalized()
		var out := Vector3.RIGHT if side else front
		var cap: MeshInstance3D = CableMesh.add(root, "PlugCap%d" % c, PackedVector3Array([seat + axis * 0.30, elbow, elbow + out * 0.16]), 0.06, black)
		cap.set_meta("terminal", terminal)
		caps.append(elbow + out * 0.16)
		mid += seat
	mid /= cylinders.size()
	var at: Vector3
	if side:
		# between the heads on the rider's left, under where the tank sits
		var high := -INF
		for p in plugs:
			high = maxf(high, ((p.get_parent() as Node3D).transform * p.position).y)
		at = Vector3(mid.x + bore * 0.62 + 0.55, high + 0.25, mid.z)
	else:
		var bank := plugs[cylinders[0]].get_parent() as Node3D
		var deck := plugs[cylinders[0]].position.y - (0.0 if spec.stroke_type == "two_stroke" else 0.18)
		var head_h: float = m._head_height(bore)
		var height: float = (deck + head_h if spec.stroke_type == "two_stroke" else cover_top(m, deck, head_h)) + COIL_RISE
		# above the engine, under the tank; two coils sit side by side
		var shift: float = (k - (LEAD_COILS[m._preset_id].size() - 1) * 0.5) * 0.48
		var over: Vector3 = bank.transform * Vector3(0, height, 0)
		var forward := 0.28 if spec.stroke_type == "two_stroke" else 0.0
		at = Vector3(mid.x + shift, over.y, over.z + forward)
	var coil := Node3D.new()
	coil.name = "IgnitionCoil%d" % k
	coil.position = at
	root.add_child(coil)
	var double := cylinders.size() > 1
	var width := 0.42 if double else 0.30
	m._add_box(coil, Vector3(width, 0.36, 0.30), Vector3.ZERO, black).name = "Winding"
	m._add_box(coil, Vector3(width + 0.14, 0.14, 0.12), Vector3(0, -0.02, 0), iron).name = "Core" # laminations with the bolt ears
	for i in caps.size():
		var x := (i - (caps.size() - 1) * 0.5) * 0.22
		m._add_cyl(coil, 0.06, 0.12, Vector3(x, 0.22, 0), black).name = "Tower%d" % i
		var start := at + Vector3(x, 0.27, 0)
		var end := caps[i]
		var lift := maxf(start.y, end.y) + 0.12
		CableMesh.add(root, "Lead%d" % cylinders[i], PackedVector3Array([start, Vector3(start.x, lift, start.z),
			Vector3(end.x, lift, end.z), end]), LEAD_R, black)


# Toothed rotor on the crank inboard of the primary gear, read by a pickup bolted to the crankcase end wall.
static func _trigger(m: Node3D, root: Node3D, slots: Array) -> void:
	var steel: Material = m._mat(Color(0.55, 0.57, 0.60), 0.3)
	var black: Material = m._mat(Color(0.06, 0.06, 0.07), 0.55)
	var crank_y: float = m._crank_y
	var x: float = m.primary_gear_x() + 0.047
	# the teeth stand proud of the journal the rotor is bolted to
	var journal := EngineSpec.MAIN_JOURNAL_RADIUS * Units.M_TO_SCENE
	var radius := journal + 0.075
	var rotor := Node3D.new()
	rotor.name = "TriggerRotor"
	rotor.position = Vector3(x, 0, 0)
	m._crank_node.add_child(rotor)
	var disc: MeshInstance3D = m._add_cyl(rotor, journal + 0.025, 0.028, Vector3.ZERO, steel)
	disc.rotation.z = PI * 0.5
	disc.name = "Disc"
	for i in slots.size():
		if slots[i] == 0:
			continue
		var turn := Basis(Vector3.RIGHT, TAU * i / slots.size())
		var tooth: MeshInstance3D = m._add_box(rotor, Vector3(0.028, 0.055, radius * 0.16), turn.y * (radius - 0.0275), steel)
		tooth.basis = turn
		tooth.name = "Tooth%d" % i
	# 1 mm air gap, the pickup in front of the rotor
	var pickup: MeshInstance3D = m._add_box(root, Vector3(0.028, 0.08, 0.14), Vector3(x, crank_y, radius + 0.01 + 0.07), black)
	pickup.name = "PickupCoil"
	pickup.set_meta("rotor_radius", radius)
	# a short lug back to the crankcase end face
	var face := x + 0.025
	m._add_box(root, Vector3(0.025, 0.03, 0.05), Vector3(x + 0.012, crank_y - 0.05, radius + 0.12), steel).name = "PickupBracket"
	CableMesh.add(root, "PickupWire", PackedVector3Array([Vector3(x, crank_y, radius + 0.15), Vector3(x, crank_y - 0.14, radius + 0.18),
		Vector3(face, crank_y - 0.14, radius + 0.18)]), 0.014, black)


# The ECU lies on top of the intake, under the tank, its two couplers toward the head. Its loom feeds each stick coil
# and takes the pickup's signal back. Routing is illustrative.
static func _ecu(m: Node3D, root: Node3D, plugs: Array[Node3D], bore: float, black: Material) -> void:
	var top := 0.0
	for p: Vector3 in m._high_points:
		top = maxf(top, p.y)
	var grey: Material = m._mat(Color(0.16, 0.16, 0.18), 0.45)
	var ecu := Node3D.new()
	ecu.name = "Ecu"
	ecu.position = Vector3(0, top + 0.02 + ECU_SIZE.y * 0.5, m._throttle_local.z)
	if m._airbox_top > -INF: # in its rubber holder on the air cleaner lid
		ecu.position = Vector3(0, m._airbox_top + 0.02 + ECU_SIZE.y * 0.5, m._airbox_bounds.get_center().z)
		m._airbox_bounds = m._airbox_bounds.merge(AABB(ecu.position - ECU_SIZE * 0.5, ECU_SIZE + Vector3(0, 0.03, 0.2)))
	root.add_child(ecu)
	m._add_box(ecu, ECU_SIZE, Vector3.ZERO, black).name = "Case"
	for i in 5: # cooling ribs across the lid
		m._add_box(ecu, Vector3(0.06, 0.03, ECU_SIZE.z * 0.7), Vector3(-0.4 + 0.2 * i, ECU_SIZE.y * 0.5 + 0.012, -0.08), black).name = "Rib%d" % i
	var couplers: Array[Vector3] = []
	for side in [-1.0, 1.0]:
		var at := Vector3(side * 0.38, -0.02, ECU_SIZE.z * 0.5 + 0.08)
		m._add_box(ecu, Vector3(0.5, 0.2, 0.16), at, grey).name = "Coupler%d" % (0 if side < 0.0 else 1)
		couplers.append(ecu.position + at + Vector3(0, 0, 0.08))
	var ends: Array[Vector3] = []
	for i in plugs.size():
		var bank := plugs[i].get_parent() as Node3D
		var connector := plugs[i].get_node("StickCoil%d/Connector" % i) as Node3D
		ends.append(bank.transform * (plugs[i].transform * connector.position) + Vector3(0, 0, -0.06))
	var left := ends[0].x
	var right := ends[0].x
	for e in ends:
		left = minf(left, e.x)
		right = maxf(right, e.x)
	var y := ends[0].y
	var z := ends[0].z - 0.14
	CableMesh.add(root, "CoilLoom", PackedVector3Array([Vector3(left, y, z), Vector3(right, y, z)]), 0.045, black)
	CableMesh.add(root, "CoilTrunk", PackedVector3Array([Vector3(couplers[1].x, y, z), Vector3(couplers[1].x, y, couplers[1].z + 0.06), couplers[1]]), 0.055, black)
	for i in ends.size():
		CableMesh.add(root, "CoilWire%d" % i, PackedVector3Array([Vector3(ends[i].x, y, z), Vector3(ends[i].x, ends[i].y, z + 0.06), ends[i]]), 0.022, black)
	for i in m._injector_points.size():
		var p: Vector3 = m._injector_points[i] + Vector3(0, 0.07, -0.11)
		CableMesh.add(root, "InjectorWire%d" % i, PackedVector3Array([couplers[0] + Vector3(0.1, 0, 0), Vector3(p.x, couplers[0].y - 0.3, z - 0.12), p]), 0.018, black)
	# the intake sensors report to the ECU too
	var sensors: Array[Vector3] = []
	var box := m.get_node_or_null("AirCleaner") as Node3D
	if box:
		sensors.append(box.position + (box.get_node("IntakeAirTempSensor") as Node3D).position)
	for i in 2:
		var map := m.get_node_or_null("ThrottleRack/MapSensor%d" % i) as Node3D
		if map:
			sensors.append(map.position)
	for i in sensors.size():
		CableMesh.add(root, "SensorWire%d" % i, PackedVector3Array([couplers[1] + Vector3(-0.1, 0, 0), Vector3(sensors[i].x, couplers[1].y - 0.2, z - 0.06), sensors[i]]), 0.018, black)
	var pickup := root.get_node("PickupCoil") as Node3D
	var from := Vector3(pickup.position.x + 0.025, m._crank_y - 0.14, float(pickup.get_meta("rotor_radius")) + 0.18)
	var outside := left - bore * 0.8
	CableMesh.add(root, "PickupLoom", PackedVector3Array([from, Vector3(outside, from.y + 0.1, from.z), Vector3(outside, y, z),
		Vector3(couplers[0].x, y, couplers[0].z + 0.1), couplers[0]]), 0.028, black)


static func _turned(parent: Node3D, part: String, profile: Array, material: Material) -> void:
	var section := PackedVector2Array()
	for p in profile:
		section.append(Vector2(p[0], p[1]))
	if section[0].x > 0.0:
		section.append(section[0]) # a tube: close the inner wall
	var mesh := MeshInstance3D.new()
	mesh.name = part
	mesh.mesh = Revolved.build(section, 0.0, TAU, 24)
	mesh.material_override = material
	parent.add_child(mesh)
