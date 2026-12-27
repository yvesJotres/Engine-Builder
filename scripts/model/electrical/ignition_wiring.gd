extends RefCounted

# Electrical parts of the ignition: coils, high tension leads, plug caps, the ECU and its looms. 1 unit = 100 mm.
# Plugs and the crank trigger stay in ignition_hardware.gd. Sources: docs/ignition_references.md.

const Ignition := preload("res://scripts/model/engine/ignition_hardware.gd")

# Coil types other than a stick coil on each plug: lead coils, each listing the cylinders it fires.
const LEAD_COILS := {
	"honda_cbr150r": [[0]], "honda_cbr150r_k45r": [[0]], "kawasaki_ninja_150rr": [[0]], "honda_trx520": [[0]],
	"honda_cbr250rr": [[0], [1]], "honda_cbr250rr_2020": [[0], [1]], "honda_cbr250rr_sp_qs": [[0], [1]],
	"honda_cbr250rr_mc14": [[0, 3], [1, 2]], "harley_sportster_883": [[0, 1]], "yamaha_rd350": [[0], [1]],
}
const ECU_PRESETS := ["kawasaki_zx25r", "kawasaki_zx25r_se"] # the only ECU with a sourced mounting place
const ECU_SIZE := Vector3(1.3, 0.3, 0.7) # estimate from a photo of the unit in a hand
const STICK_HEAD := 0.19 # coil head above the cover, estimate
const COIL_RISE := 0.25 # lead coil centre above the cover or two-stroke head, estimate
const LEAD_R := 0.035 # 7 mm high tension lead


static func stick_coil(m: Node3D, index: int, at_plug: Node3D, bore: float, black: Material) -> void:
	var deck := at_plug.position.y - at_plug.basis.y.y * 0.19 + 0.01
	var top: float = Ignition.cover_top(m, deck, m._head_height(bore)) - at_plug.position.y
	var coil := Node3D.new()
	coil.name = "StickCoil%d" % index
	at_plug.add_child(coil)
	var r := Ignition.well_radius(bore)
	# rubber boot over the insulator, the slim body up the well, the sealing flange, then the head on the cover
	Ignition._turned(coil, "Boot", [[0.048, 0.25], [0.072, 0.25], [0.066, 0.31], [r * 0.82, 0.50], [r * 0.82, 0.54], [0.048, 0.54]], black)
	Ignition._turned(coil, "Body", [[0.0, 0.54], [r * 0.72, 0.54], [r * 0.72, top], [0.0, top]], black)
	Ignition._turned(coil, "Flange", [[0.0, top], [r * 1.3, top], [r * 1.3, top + 0.03], [0.0, top + 0.03]], black)
	var head_top := top + STICK_HEAD
	m._add_box(coil, Vector3(r * 1.7, STICK_HEAD - 0.03, r * 2.0), Vector3(0, head_top - (STICK_HEAD - 0.03) * 0.5, 0), black).name = "Head"
	var inward := 1.0 if m._banks[index].rotation.x < -0.01 else -1.0
	m._add_box(coil, Vector3(r * 1.1, 0.075, 0.12), Vector3(0, head_top - 0.06, inward * (r + 0.06)), black).name = "Connector"
	if at_plug.has_node("CeramicInsulator"):
		coil.set_meta("plug", index)


static func lead_coil(m: Node3D, root: Node3D, k: int, cylinders: Array, plugs: Array[Node3D], bore: float, black: Material) -> void:
	var spec: EngineSpec = m._spec
	var iron: Material = m._mat(Color(0.30, 0.31, 0.33), 0.5)
	var mid := Vector3.ZERO
	var caps: Array[Vector3] = []
	var side: bool = m._preset_id in Ignition.SIDE_PLUG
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
			elbow = seat + axis * maxf(0.55, Ignition.cover_top(m, deck, m._head_height(bore)) + 0.07 - at_plug.position.y)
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
		var height: float = (deck + head_h if spec.stroke_type == "two_stroke" else Ignition.cover_top(m, deck, head_h)) + COIL_RISE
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


# The ECU lies on top of the intake, under the tank, its two couplers toward the head. Its loom feeds each stick coil
# and takes the pickup's signal back. Routing is illustrative.
static func ecu(m: Node3D, root: Node3D, plugs: Array[Node3D], bore: float, black: Material) -> void:
	var top := 0.0
	for p: Vector3 in m._high_points:
		top = maxf(top, p.y)
	var grey: Material = m._mat(Color(0.16, 0.16, 0.18), 0.45)
	var box_ecu := Node3D.new()
	box_ecu.name = "Ecu"
	box_ecu.position = Vector3(0, top + 0.02 + ECU_SIZE.y * 0.5, m._throttle_local.z)
	if m._airbox_top > -INF: # in its rubber holder on the air cleaner lid
		box_ecu.position = Vector3(0, m._airbox_top + 0.02 + ECU_SIZE.y * 0.5, m._airbox_bounds.get_center().z)
		m._airbox_bounds = m._airbox_bounds.merge(AABB(box_ecu.position - ECU_SIZE * 0.5, ECU_SIZE + Vector3(0, 0.03, 0.2)))
	root.add_child(box_ecu)
	m._add_box(box_ecu, ECU_SIZE, Vector3.ZERO, black).name = "Case"
	for i in 5: # cooling ribs across the lid
		m._add_box(box_ecu, Vector3(0.06, 0.03, ECU_SIZE.z * 0.7), Vector3(-0.4 + 0.2 * i, ECU_SIZE.y * 0.5 + 0.012, -0.08), black).name = "Rib%d" % i
	var couplers: Array[Vector3] = []
	for side in [-1.0, 1.0]:
		var at := Vector3(side * 0.38, -0.02, ECU_SIZE.z * 0.5 + 0.08)
		m._add_box(box_ecu, Vector3(0.5, 0.2, 0.16), at, grey).name = "Coupler%d" % (0 if side < 0.0 else 1)
		couplers.append(box_ecu.position + at + Vector3(0, 0, 0.08))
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
