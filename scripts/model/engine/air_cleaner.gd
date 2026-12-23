extends RefCounted

# Air cleaners for the injected bikes other than the ZX-25R. The layout comes from each model's parts diagrams or photos
# of the removed case; every size is an estimate (docs/fuel_system_references.md). +X rider's left, +Z front, 100 mm.

const Zx := preload("res://scripts/model/engine/airbox_zx25r.gd")

# on top of the throttle bodies, under the tank; the value is where the fresh air comes in
const TOP := {
	"yamaha_yzf_r6": "front", "yamaha_yzf_r1m": "front", "honda_cbr1000rrr_sp": "front", "ducati_panigale_v4": "front",
	"honda_cbr250rr": "side", "honda_cbr250rr_2020": "side", "honda_cbr250rr_sp_qs": "side", "honda_cbr250rr_mc14": "side",
	"kawasaki_ninja_300": "side", "yamaha_mt07": "side",
}
# behind the engine, joined to the throttle body by a rubber duct; the value is the element's shape
const REAR := {"honda_cbr150r": "panel", "honda_cbr150r_k45r": "panel", "honda_trx520": "round"}


static func has(id: String) -> bool:
	return TOP.has(id) or REAR.has(id) or id in Zx.PRESETS


static func build(m: Node3D, id: String) -> void:
	if m._intake_mouths.is_empty() or not (TOP.has(id) or REAR.has(id)):
		return
	var mark := m.get_child_count()
	var box := Node3D.new()
	box.name = "AirCleaner"
	m.add_child(box)
	if TOP.has(id):
		_top(m, box, TOP[id])
	else:
		_rear(m, box, REAR[id])
	_clamps(m)
	IntakeModel._tag_intake(m, mark)


static func _span(points: Array) -> AABB:
	var out := AABB(points[0], Vector3.ZERO)
	for p: Vector3 in points:
		out = out.expand(p)
	return out


static func _top(m: Node3D, box: Node3D, inlet: String) -> void:
	var span := _span(m._intake_mouths)
	var width: float = span.size.x + 0.65
	var depth: float = span.size.z + 0.65
	var floor_y: float = -span.size.y - 0.16 # a V's mouths sit at two heights
	box.position = Vector3(span.get_center().x, span.end.y, span.get_center().z)
	var plastic: Material = m._mat(Color(0.07, 0.07, 0.08), 0.6, 0.6)
	var black: Material = m._mat(Color(0.05, 0.05, 0.055), 0.6)
	var screw: Material = m._mat(Color(0.6, 0.61, 0.64), 0.35)
	Zx._slab(box, "LowerCase", Zx._outline(width, depth), floor_y, 0.16, plastic)
	Zx._slab(box, "Seal", Zx._outline(width + 0.05, depth + 0.04), 0.16, 0.19, black)
	m._add_box(box, Vector3(width * 0.6, 0.06, depth * 0.55), Vector3(0, 0.22, 0), m._mat(Color(0.75, 0.68, 0.45), 0.9)).name = "Element"
	Zx._slab(box, "Lid", Zx._outline(width - 0.1, depth - 0.06), 0.19, 0.46, plastic)
	var rim := Zx._outline(width - 0.02, depth - 0.02)
	for i in rim.size():
		m._add_cyl(box, 0.025, 0.05, Vector3(rim[i].x, 0.2, rim[i].y), screw).name = "LidScrew%d" % i
	if inlet == "front":
		# the ram air mouth at the front of the case; the duct on to the nose is not drawn
		m._add_box(box, Vector3(minf(width * 0.4, 0.7), 0.24, 0.3), Vector3(0, 0.02, depth * 0.5 + 0.12), black).name = "Inlet"
	else:
		var side := width * 0.5
		CableMesh.add(box, "Inlet", PackedVector3Array([Vector3(side - 0.08, 0.02, 0), Vector3(side + 0.14, 0.08, -0.05),
			Vector3(side + 0.16, 0.16, -depth * 0.5)]), 0.11, black)
	m._add_box(box, Vector3(0.09, 0.08, 0.1), Vector3(-width * 0.5 - 0.02, 0.04, 0), black).name = "IntakeAirTempSensor"
	m._airbox_top = box.position.y + 0.46
	m._airbox_bounds = AABB(box.position + Vector3(-width * 0.5, floor_y, -depth * 0.5), Vector3(width, 0.46 - floor_y, depth))


static func _rear(m: Node3D, box: Node3D, element: String) -> void:
	var mouth: Vector3 = _span(m._intake_mouths).get_center()
	var body := m._throttle_bodies[0] as Node3D
	var flow: Vector3 = ((body.get_parent() as Node3D).transform.basis * body.basis.y).normalized()
	var face := mouth + flow * 0.2
	var size := Vector3(0.75, 0.6, 0.6)
	box.position = face + Vector3(0, 0.05, -size.z * 0.5)
	var plastic: Material = m._mat(Color(0.07, 0.07, 0.08), 0.6, 0.6)
	var black: Material = m._mat(Color(0.05, 0.05, 0.055), 0.6)
	var paper: Material = m._mat(Color(0.75, 0.68, 0.45), 0.9)
	m._add_box(box, size, Vector3.ZERO, plastic).name = "Case"
	m._add_box(box, Vector3(size.x + 0.04, 0.05, size.z + 0.04), Vector3(0, size.y * 0.5, 0), black).name = "Lid"
	if element == "round":
		var roll: MeshInstance3D = m._add_cyl(box, 0.2, size.x * 0.7, Vector3(0, 0, -0.05), paper)
		roll.rotation.z = PI / 2.0
		roll.name = "Element"
	else:
		m._add_box(box, Vector3(size.x * 0.7, size.y * 0.65, 0.06), Vector3(0, 0, -0.05), paper).name = "Element"
	var radius: float = m._spec.throttle_bore_mm * 0.007 + 0.03
	IntakeModel._open_joint(m, mouth, box.position + Vector3(0, -0.05, size.z * 0.5), radius, black).name = "IntakeBoot"
	var top := Vector3(size.x * 0.25, size.y * 0.5, 0.05)
	CableMesh.add(box, "Inlet", PackedVector3Array([top, top + Vector3(0, 0.18, 0.02), top + Vector3(0, 0.22, 0.3)]), 0.09, black)
	var drain := Vector3(-size.x * 0.25, -size.y * 0.5, 0)
	CableMesh.add(box, "Drain", PackedVector3Array([drain, drain + Vector3(0, -0.3, 0)]), 0.03, black)
	m._add_box(box, Vector3(0.09, 0.08, 0.1), Vector3(-size.x * 0.5 - 0.04, 0.1, 0), black).name = "IntakeAirTempSensor"


# The rubber duct clamps at each end of every throttle body, and the bars that gang an inline rack.
static func _clamps(m: Node3D) -> void:
	var steel: Material = m._mat(Color(0.65, 0.66, 0.7), 0.3)
	var alu: Material = m._mat(Color(0.55, 0.56, 0.6), 0.35)
	var rack := Node3D.new()
	rack.name = "ThrottleRack"
	m.add_child(rack)
	var radius: float = m._spec.throttle_bore_mm * 0.005
	var at: Array[Vector3] = []
	for i in m._throttle_bodies.size():
		var body := m._throttle_bodies[i] as Node3D
		var bank := (body.get_parent() as Node3D).transform
		var centre: Vector3 = bank * body.position
		var flow := (bank.basis * body.basis.y).normalized()
		at.append(centre)
		for k in [-1.0, 1.0]:
			var ring: MeshInstance3D = m._add_cyl(rack, radius + 0.07, 0.035, centre + flow * k * (float(body.get_meta("length")) * 0.5 - 0.02), steel)
			ring.quaternion = Quaternion(Vector3.UP, flow)
			ring.name = "Clamp%d_%d" % [i, int(k)]
	if m._spec.layout == "inline":
		for i in at.size() - 1:
			IntakeModel._tube(rack, at[i] + Vector3(0, -radius * 0.7, 0), at[i + 1] + Vector3(0, -radius * 0.7, 0), 0.03, alu)
