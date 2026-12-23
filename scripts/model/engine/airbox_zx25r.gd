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
	_slab(box, "LowerCase", _outline(width, 0.65), -0.16, 0.18, plastic)
	_slab(box, "Seal", _outline(width + 0.05, 0.69), 0.18, 0.21, rib)
	var element: MeshInstance3D = m._add_box(box, Vector3(width * 0.72, 0.05, 0.42), Vector3(0, 0.23, 0.03), m._mat(Color(0.75, 0.68, 0.45), 0.9))
	element.name = "Element"
	m._add_box(box, Vector3(width * 0.75, 0.03, 0.46), Vector3(0, 0.215, 0.03), rib).name = "ElementFrame"
	for i in 14:
		m._add_box(box, Vector3(0.012, 0.02, 0.4), Vector3(width * 0.68 * (i / 13.0 - 0.5), 0.265, 0.03), rib).name = "Pleat%d" % i
	_slab(box, "Lid", _outline(width - 0.1, 0.6), 0.21, 0.51, plastic)
	for i in 6:
		m._add_box(box, Vector3(0.07, 0.035, 0.5), Vector3((width - 0.4) * (i / 5.0 - 0.5), 0.525, -0.01), rib).name = "LidRib%d" % i
	var screw: Material = m._mat(Color(0.6, 0.61, 0.64), 0.35)
	var rim := _outline(width - 0.02, 0.62)
	for i in rim.size():
		m._add_cyl(box, 0.025, 0.05, Vector3(rim[i].x, 0.225, rim[i].y), screw).name = "LidScrew%d" % i
	# drain hoses with their end plugs, out of the floor (92192, 92192A, 92066)
	for side in [-1.0, 1.0]:
		var top := Vector3(side * width * 0.3, -0.16, -0.22)
		CableMesh.add(box, "Drain%d" % int(side), PackedVector3Array([top, top + Vector3(0, -0.45, 0), top + Vector3(side * 0.08, -0.75, 0.05)]), 0.03, rib)
		m._add_cyl(box, 0.04, 0.07, top + Vector3(side * 0.08, -0.77, 0.05), rib).name = "DrainPlug%d" % int(side)
	# intake air temperature sensor 21176A, screwed into the case side
	var iat := Vector3(-width * 0.5 - 0.02, 0.06, 0.1)
	m._add_box(box, Vector3(0.09, 0.08, 0.1), iat, rib).name = "IntakeAirTempSensor"
	var left := width * 0.5
	# the elbow out of the case; the run on to the nose is the bike's (scripts/model/bike/ram_duct.gd)
	CableMesh.add(box, "RamAirDuct", PackedVector3Array([Vector3(left - 0.1, 0.0, 0.1), Vector3(left + 0.17, 0.22, 0.35)]), 0.14, rib)
	# the band clamp at the case (92171) and the resonator on the duct (16181)
	m._add_cyl(box, 0.165, 0.07, Vector3(left + 0.02, 0.06, 0.15), screw).name = "DuctClamp"
	(box.get_node("DuctClamp") as Node3D).rotation.z = PI / 2.0
	m._add_box(box, Vector3(0.16, 0.24, 0.5), Vector3(left + 0.12, 0.3, -0.15), rib).name = "Resonator"
	_throttle_rack(m, centre)
	m._airbox_top = centre.y + 0.545
	m._airbox_bounds = AABB(centre + Vector3(-width * 0.5, -0.16, -0.35), Vector3(width, 0.71, 0.7))
	IntakeModel._tag_intake(m, mark)


# Plan outline with cut corners, narrower towards the front, as the opened case shows.
static func _outline(width: float, depth: float) -> PackedVector2Array:
	var w := width * 0.5
	var d := depth * 0.5
	return PackedVector2Array([Vector2(-w, -d + 0.1), Vector2(-w + 0.14, -d), Vector2(w - 0.14, -d), Vector2(w, -d + 0.1),
		Vector2(w, d - 0.22), Vector2(w - 0.28, d), Vector2(-w + 0.28, d), Vector2(-w, d - 0.22)])


static func _slab(parent: Node3D, part_name: String, outline: PackedVector2Array, y0: float, y1: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := Vector3(0, (y0 + y1) * 0.5, 0)
	var tris: Array = []
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		tris.append([Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y)])
		tris.append([Vector3(a.x, y0, a.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)])
		for y in [y0, y1]:
			tris.append([Vector3(0, y, 0), Vector3(a.x, y, a.y), Vector3(b.x, y, b.y)])
	for t: Array in tris:
		# Godot's front faces wind clockwise seen from outside
		var out: Vector3 = (t[0] + t[1] + t[2]) / 3.0 - mid
		if (t[1] - t[0]).cross(t[2] - t[0]).dot(out) > 0.0:
			t = [t[0], t[2], t[1]]
		for v: Vector3 in t:
			st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)


# The four bodies as one rack: joining castings, rubber clamps, the centre motor of the electronic throttle, the two
# pressure sensors and their balance hoses (OEM Throttle and Air Cleaner diagrams, photo of the removed assembly).
static func _throttle_rack(m: Node3D, box_centre: Vector3) -> void:
	var at: Array[Vector3] = []
	for body: Node3D in m._throttle_bodies:
		at.append((body.get_parent() as Node3D).transform * body.position)
	if at.size() < 4:
		return
	var alu: Material = m._mat(Color(0.55, 0.56, 0.6), 0.35)
	var black: Material = m._mat(Color(0.05, 0.05, 0.055), 0.6)
	var steel: Material = m._mat(Color(0.65, 0.66, 0.7), 0.3)
	var bore: float = m._spec.throttle_bore_mm * 0.005 # radius, scene units
	var flow := ((m._throttle_bodies[0] as Node3D).get_parent() as Node3D).transform.basis * (m._throttle_bodies[0] as Node3D).basis.y
	flow = flow.normalized()
	var up := flow.cross(Vector3.RIGHT).normalized()
	if up.y < 0.0:
		up = -up
	var rack := Node3D.new()
	rack.name = "ThrottleRack"
	m.add_child(rack)
	for i in 3:
		for side in [-1.0, 1.0]:
			var link: Vector3 = up * side * bore * 0.7
			IntakeModel._tube(rack, at[i] + link, at[i + 1] + link, 0.03, alu)
	var mid := (at[1] + at[2]) * 0.5
	var gear: MeshInstance3D = m._add_box(rack, Vector3(0.11, 0.5, 0.2), mid - up * 0.08, alu)
	gear.name = "ThrottleGearbox"
	gear.quaternion = Quaternion(Vector3.UP, up)
	var motor: MeshInstance3D = m._add_cyl(rack, 0.11, 0.32, mid - up * (bore + 0.16) + Vector3(0.14, 0, 0), black)
	motor.name = "ThrottleMotor"
	motor.rotation.z = PI / 2.0
	for i in 4:
		for k in [-1.0, 1.0]:
			var clamp_ring: MeshInstance3D = m._add_cyl(rack, bore + 0.07, 0.035, at[i] + flow * k * 0.24, steel)
			clamp_ring.name = "Clamp%d_%d" % [i, int(k)]
			clamp_ring.quaternion = Quaternion(Vector3.UP, flow)
	for side in 2:
		var a := at[side * 2]
		var b := at[side * 2 + 1]
		var sensor := (a + b) * 0.5 + up * (bore + 0.16)
		m._add_box(rack, Vector3(0.16, 0.09, 0.12), sensor, black).name = "MapSensor%d" % side
		var tee := sensor + up * 0.09
		for p: Vector3 in [a, b]:
			var nipple := p + up * (bore + 0.04)
			CableMesh.add(rack, "BalanceHose%d_%d" % [side, int(p.x * 100.0)], PackedVector3Array([nipple, nipple + up * 0.2, tee]), 0.022, black)
	# air switching valve 49116, fed from the case, with its hoses down to the two ends of the head cover
	var valve := Vector3(mid.x, box_centre.y - 0.05, box_centre.z + 0.55)
	m._add_cyl(rack, 0.1, 0.22, valve, black).name = "AirSwitchingValve"
	CableMesh.add(rack, "AirSwitchingFeed", PackedVector3Array([box_centre + Vector3(0, 0.0, 0.32), valve + Vector3(0, 0.11, 0)]), 0.05, black)
	for k in [-1.0, 1.0]:
		var end := Vector3(mid.x + k * 0.55, at[0].y - 0.05, valve.z + 0.3)
		CableMesh.add(rack, "AirSwitchingHose%d" % int(k), PackedVector3Array([valve + Vector3(k * 0.1, 0, 0), Vector3(end.x, valve.y - 0.05, valve.z), end]), 0.05, black)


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
