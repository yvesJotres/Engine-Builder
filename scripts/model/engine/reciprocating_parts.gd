extends RefCounted

const Revolved := preload("res://scripts/model/parts/revolved_mesh.gd")


static func piston(parent: Node3D, spec: EngineSpec, crown: float, skirt_depth: float, steel: Material) -> Node3D:
	var node := Node3D.new()
	node.name = "Piston"
	parent.add_child(node)
	var aluminium := _material(Color(0.70, 0.73, 0.77), 0.33)
	var ring_steel := _material(Color(0.23, 0.26, 0.30), 0.28)
	var bore := spec.bore_mm * Units.MM_TO_SCENE
	var two_stroke := spec.stroke_type == "two_stroke"
	var radius := bore * 0.5 - minf(0.01, bore * 0.015)
	var inner := radius - bore * 0.057
	var shoulder := crown - bore * 0.18
	var crown_edge := crown - bore * 0.012
	var grooves: Array[Vector2] = [
		Vector2(crown - bore * 0.093, bore * 0.025),
		Vector2(crown - bore * 0.045, bore * 0.025),
	]
	if not two_stroke:
		grooves.push_front(Vector2(crown - bore * 0.145, bore * 0.036))
	var profile := PackedVector2Array([
		Vector2(0.0, crown - bore * 0.085), Vector2(inner, crown - bore * 0.085),
		Vector2(inner, shoulder), Vector2(radius, shoulder),
	])
	var groove_root := radius - bore * 0.036
	for i in grooves.size():
		var groove := grooves[i]
		var low := groove.x - groove.y * 0.5
		var high := groove.x + groove.y * 0.5
		profile.append_array(PackedVector2Array([
			Vector2(radius, low), Vector2(groove_root, low), Vector2(groove_root, high), Vector2(radius, high),
		]))
		var ring_outer := radius + bore * 0.005
		var gap := float(i % 2) * PI if two_stroke else float(i) * TAU / 3.0
		if not two_stroke and i == 0:
			var spacer := Revolved.ring(radius - bore * 0.009, groove_root, groove.y * 0.91, gap + 0.024, TAU - 0.048)
			_mesh(node, "OilRingExpander", spacer, Vector3(0.0, groove.x, 0.0), ring_steel)
			for side in [-1.0, 1.0]:
				var rail := Revolved.ring(ring_outer, groove_root, groove.y * 0.19, gap + 0.024, TAU - 0.048)
				_mesh(node, "OilRingRail", rail, Vector3(0.0, groove.x + side * groove.y * 0.35, 0.0), ring_steel)
		else:
			var ring := Revolved.ring(ring_outer, groove_root, groove.y * 0.87, gap + 0.024, TAU - 0.048)
			_mesh(node, "CompressionRing", ring, Vector3(0.0, groove.x, 0.0), ring_steel)
	profile.append_array(PackedVector2Array([
		Vector2(radius, crown_edge), Vector2(radius - bore * 0.01, crown), Vector2(0.0, crown),
	]))
	_mesh(node, "PistonBody", Revolved.build(profile), Vector3.ZERO, aluminium)
	# The open top of each skirt slots into the ring belt.
	var skirt := PackedVector2Array([
		Vector2(inner + bore * 0.002, shoulder + bore * 0.004),
		Vector2(inner, -skirt_depth), Vector2(radius - bore * 0.016, -skirt_depth),
		Vector2(radius, -skirt_depth + bore * 0.04), Vector2(radius, shoulder - bore * 0.01),
		Vector2(radius - bore * 0.001, shoulder + bore * 0.004),
	])
	# Relieve the skirt corners over the crank cheeks at bottom dead center.
	var cheek_edge := EngineSpec.CRANK_PIN_WIDTH * Units.M_TO_SCENE * 0.5
	var cheek_radius := maxf(spec.counterweight_radius_m(), spec.web_arm_radius_m()) * Units.M_TO_SCENE
	var pin_height := spec.stroke_mm * Units.MM_TO_SCENE * (spec.rod_ratio - 0.5)
	var relief := func(point: Vector3) -> Vector3:
		var edge_blend := smoothstep(cheek_edge - bore * 0.024, cheek_edge - bore * 0.004, absf(point.x))
		var cheek_top := sqrt(maxf(0.0, cheek_radius * cheek_radius - point.z * point.z)) - pin_height + bore * 0.01
		var lift := maxf(0.0, minf(shoulder - bore * 0.045, cheek_top) + skirt_depth)
		point.y += lift * edge_blend * maxf(0.0, shoulder - point.y) / (shoulder + skirt_depth)
		return point
	# Ported cylinders keep a full skirt on the thrust sides.
	var sweep := PI - 0.38 if two_stroke else 1.60
	for angle in [PI * 0.5, PI * 1.5]:
		var shape := Revolved.build(skirt, angle - sweep * 0.5, sweep, 48, relief)
		_mesh(node, "ThrustSkirt", shape, Vector3.ZERO, aluminium)
	var pin_radius := bore * 0.105
	var pin_end := bore * 0.435
	var pin_mesh := Revolved.ring(pin_radius, pin_radius * 0.61, pin_end * 2.0)
	_mesh(node, "WristPin", pin_mesh, Vector3.ZERO, steel).rotation.z = PI * 0.5
	for side in [-1.0, 1.0]:
		var boss := Revolved.ring(bore * 0.158, pin_radius, bore * 0.195)
		_mesh(node, "WristPinBoss", boss, Vector3(side * bore * 0.331, 0, 0), aluminium).rotation.z = PI * 0.5
		var bridge := BoxMesh.new()
		bridge.size = Vector3(0.151, 0.125, 0.151) * bore
		_mesh(node, "PinBossBridge", bridge, Vector3(side * bore * 0.331, crown - bore * 0.126, 0), aluminium)
		var clip := Revolved.ring(pin_radius * 1.07, pin_radius * 0.83, bore * 0.012, 0.12, TAU - 0.24)
		_mesh(node, "PinCirclip", clip, Vector3(side * pin_end, 0, 0), ring_steel).rotation.z = PI * 0.5
	return node


static func rod(parent: Node3D, spec: EngineSpec, length: float, big_width: float, steel: Material) -> Array[MeshInstance3D]:
	var bore := spec.bore_mm * Units.MM_TO_SCENE
	var two_stroke := spec.stroke_type == "two_stroke"
	var roller_big_end := spec.rod_model == "pressed_roller" or (spec.rod_model == "auto" and two_stroke)
	var pin := EngineSpec.CRANK_PIN_RADIUS * Units.M_TO_SCENE
	var small_width := bore * 0.18
	var big_outer := maxf(bore * 0.215, pin * (1.36 if roller_big_end else 1.26))
	var small_outer := bore * 0.151
	var wrist_radius := bore * 0.105
	var big_bore := pin * (1.19 if roller_big_end else 1.092)
	var small_bore := wrist_radius * (1.22 if two_stroke else 1.09)
	var bronze := _material(Color(0.52, 0.36, 0.21), 0.32)
	var shell := _material(Color(0.54, 0.56, 0.60), 0.26)
	var small := _mesh(parent, "SmallEnd", Revolved.ring(small_outer, small_bore, small_width), Vector3(0, -length * 0.5, 0), steel)
	small.rotation.z = PI * 0.5
	if two_stroke:
		_needles(small, wrist_radius, small_bore, small_width, shell)
	else:
		_mesh(small, "WristPinBush", Revolved.ring(small_bore, wrist_radius, small_width * 1.015), Vector3.ZERO, bronze)
	var sweep := TAU if roller_big_end else PI - 0.024
	var start := 0.0 if roller_big_end else PI * 0.5 + 0.012
	var big := _mesh(parent, "BigEnd", Revolved.ring(big_outer, big_bore, big_width, start, sweep), Vector3(0, length * 0.5, 0), steel)
	big.rotation.z = PI * 0.5
	if roller_big_end:
		_needles(big, pin, big_bore, big_width, shell)
	else:
		_mesh(big, "RodCap", Revolved.ring(big_outer, big_bore, big_width, start + PI, sweep), Vector3.ZERO, steel)
		for i in 2:
			var bearing := Revolved.ring(big_bore, pin, big_width * 0.93, start + i * PI, sweep)
			_mesh(big, "BearingShell", bearing, Vector3.ZERO, shell)
		var lug := BoxMesh.new()
		lug.size = Vector3(big_width * 0.82, big_outer * 0.49, big_outer * 0.32)
		var bolt := CylinderMesh.new()
		bolt.height = big_outer * 0.115
		bolt.radial_segments = 6
		bolt.rings = 0
		bolt.top_radius = big_outer * 0.127
		bolt.bottom_radius = bolt.top_radius
		for side in [-1.0, 1.0]:
			var z: float = side * (big_outer * 0.98)
			_mesh(parent, "CapBoltBoss", lug, Vector3(0, length * 0.5, z), steel)
			_mesh(parent, "CapBolt", bolt, Vector3(0, length * 0.5 + lug.size.y * 0.5 + bolt.height * 0.5, z), shell)
	_mesh(parent, "RodWeb", _beam(length, small_outer, big_outer, small_width, big_width, bore), Vector3.ZERO, steel)
	return [small, big]


static func _needles(parent: Node3D, inner: float, outer: float, width: float, material: Material) -> void:
	var roller := (outer - inner) * 0.5
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 8
	mesh.rings = 0
	mesh.top_radius = roller
	mesh.bottom_radius = roller
	mesh.height = width * 0.88
	var pitch := (inner + outer) * 0.5
	for i in 16:
		var a := Vector2.from_angle(TAU * i / 16.0) * pitch
		_mesh(parent, "NeedleRoller", mesh, Vector3(a.x, 0, a.y), material)


static func _beam(length: float, small: float, big: float, small_width: float, big_width: float, bore: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sections: Array[PackedVector3Array] = []
	var low := -length * 0.5 + small * 0.76
	var high := length * 0.5 - big * 0.76
	var stations: Array[Vector3] = [
		Vector3(low, small_width * 0.45, small * 0.67),
		Vector3(lerpf(low, high, 0.24), small_width * 0.38, bore * 0.086),
		Vector3(lerpf(low, high, 0.70), big_width * 0.32, bore * 0.105),
		Vector3(high, big_width * 0.47, big * 0.61),
	]
	for station in stations:
		var x := station.y
		var z := station.z
		var web := x * 0.40
		var lip := z * 0.65
		var section := PackedVector3Array()
		for point in [
			Vector2(-x, -z), Vector2(x, -z), Vector2(x, -lip), Vector2(web, -lip),
			Vector2(web, lip), Vector2(x, lip), Vector2(x, z), Vector2(-x, z),
			Vector2(-x, lip), Vector2(-web, lip), Vector2(-web, -lip), Vector2(-x, -lip),
		]:
			section.append(Vector3(point.x, station.x, point.y))
		sections.append(section)
	for row in sections.size() - 1:
		for i in sections[row].size():
			var next := (i + 1) % sections[row].size()
			var a := sections[row][i]
			var b := sections[row][next]
			var c := sections[row + 1][i]
			var d := sections[row + 1][next]
			Revolved.triangle(surface, a, b, c)
			Revolved.triangle(surface, b, d, c)
	return preload("res://scripts/model/parts/mesh_finish.gd").commit(surface)


static func _mesh(parent: Node3D, label: String, shape: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.set_meta("part", label)
	node.mesh = shape
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node


static func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = 0.84
	preload("res://scripts/model/wear.gd").apply(material, "steel")
	return material
