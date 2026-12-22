extends RefCounted

# ZX-25R air cleaner and injector details, in engine space. Layout from the OEM Air Cleaner and Throttle diagrams; sizes
# are estimates (docs/fuel_system_references.md). 1 unit = 100 mm, +X rider's left, +Z front.

const PRESETS := ["kawasaki_zx25r", "kawasaki_zx25r_se"]


# Lower case round the stack mouths, the flat element, the ribbed lid and the ram air duct to the front.
static func build(m: Node3D, bore: float) -> void:
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for p: Vector3 in m._intake_mouths:
		lo = lo.min(p)
		hi = hi.max(p)
	var centre := Vector3((lo.x + hi.x) * 0.5, hi.y, hi.z - 0.05) # stops short of the seat
	var width: float = hi.x - lo.x + 0.9
	var mark := m.get_child_count()
	var box := Node3D.new()
	box.name = "AirCleaner"
	box.position = centre
	m.add_child(box)
	var plastic: Material = m._mat(Color(0.07, 0.07, 0.08), 0.6, 0.6) # see the element and stacks through it
	var rib: Material = m._mat(Color(0.05, 0.05, 0.055), 0.6)
	m._add_box(box, Vector3(width, 0.34, 0.65), Vector3(0, 0.01, 0), plastic).name = "LowerCase"
	m._add_box(box, Vector3(width + 0.05, 0.03, 0.69), Vector3(0, 0.195, 0), rib).name = "Seal"
	var element: MeshInstance3D = m._add_box(box, Vector3(width * 0.72, 0.05, 0.42), Vector3(0, 0.23, 0.03), m._mat(Color(0.75, 0.68, 0.45), 0.9))
	element.name = "Element"
	for i in 14:
		m._add_box(box, Vector3(0.012, 0.02, 0.4), Vector3(width * 0.68 * (i / 13.0 - 0.5), 0.265, 0.03), rib).name = "Pleat%d" % i
	m._add_box(box, Vector3(width - 0.1, 0.3, 0.6), Vector3(0, 0.36, -0.01), plastic).name = "Lid"
	for i in 6:
		m._add_box(box, Vector3(0.07, 0.035, 0.5), Vector3((width - 0.4) * (i / 5.0 - 0.5), 0.525, -0.01), rib).name = "LidRib%d" % i
	var left := width * 0.5
	var front := bore * 0.62 + 1.1
	CableMesh.add(box, "RamAirDuct", PackedVector3Array([Vector3(left - 0.1, 0.0, 0.1), Vector3(left + 0.25, 0.22, 0.35),
		Vector3(left + 0.28, 0.26, front - centre.z - 0.5), Vector3(left + 0.05, 0.05, front - centre.z)]), 0.15, rib)
	m._airbox_top = centre.y + 0.545
	m._airbox_bounds = AABB(centre + Vector3(-width * 0.5, -0.16, -0.35), Vector3(width, 0.71, 0.7))
	IntakeModel._tag_intake(m, mark)


# The injector bodies on the rail, and the tee the hose plugs into between its two halves.
static func build_injectors(m: Node3D) -> void:
	var metal: Material = m._mat(Color(0.55, 0.56, 0.6), 0.3)
	var black: Material = m._mat(Color(0.05, 0.05, 0.06), 0.6)
	var mid := Vector3.ZERO
	for i in m._injector_points.size():
		var p: Vector3 = m._injector_points[i]
		mid += p / m._injector_points.size()
		m._add_cyl(m, 0.05, 0.11, p + Vector3(0, 0.055, 0), metal).name = "Injector%d" % i
		m._add_box(m, Vector3(0.07, 0.05, 0.08), p + Vector3(0, 0.07, -0.07), black).name = "InjectorPlug%d" % i
	var tee := mid + Vector3(0, 0.12, 0)
	m._add_cyl(m, 0.05, 0.14, tee, black).name = "RailTee"
	m._rail_feed = tee + Vector3(0, 0.07, 0)
