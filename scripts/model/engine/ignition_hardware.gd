extends RefCounted

# Drawn ignition: spark plugs and the crank trigger. Coils, leads and looms: electrical/ignition_wiring.gd. 1 unit = 100 mm.
# Sources, variants and what is estimated: docs/ignition_references.md. Preloaded by EngineModel like the other helpers.

const Revolved := preload("res://scripts/model/parts/revolved_mesh.gd")
const Wiring := preload("res://scripts/model/electrical/ignition_wiring.gd")

const SIDE_PLUG := ["harley_sportster_883", "honda_trx520"] # screwed into the left face of the head at an angle
const SIDE_TILT := PI * 0.25 # from the cylinder axis, estimate from photographs
# Toothed trigger rotor on the primary drive end of the crank: preset to tooth slots (0 marks a missing one).
const TRIGGERS := {
	"honda_cbr250rr_mc14": [1, 1, 1, 1, 1, 1, 1, 0], # MC22 manual: 7 projections at 45 degrees
	# OEM parts list "ROTOR,15T"; where the gap sits is estimated
	"kawasaki_zx25r": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0],
	"kawasaki_zx25r_se": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0],
}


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
	if Wiring.LEAD_COILS.has(preset):
		if side:
			return top + 0.15
		# the coil sits above the engine, under the tank
		return (deck + head_h if two_stroke else cover_top(m, deck, head_h)) + Wiring.COIL_RISE + 0.33
	return cover_top(m, deck, head_h) + Wiring.STICK_HEAD + 0.03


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
	if Wiring.LEAD_COILS.has(preset):
		var coils: Array = Wiring.LEAD_COILS[preset]
		for k in coils.size():
			Wiring.lead_coil(m, root, k, coils[k], plugs, bore, black)
	else:
		for i in plugs.size():
			Wiring.stick_coil(m, i, plugs[i], bore, black)
	if TRIGGERS.has(preset):
		_trigger(m, root, TRIGGERS[preset])
	if preset in Wiring.ECU_PRESETS:
		Wiring.ecu(m, root, plugs, bore, black)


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
