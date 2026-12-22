class_name BoostHardware
extends RefCounted

# Procedural 3D parts for forced induction: a turbocharger, a centrifugal blower, a blow-off valve and Roots/screw rotors. All are
# original shapes built from numbers, checked by eye against the reference images in docs/reference_images (licences in LICENSES.md):
# a sectioned Garrett turbocharger and a NASA sectioned turbocharger (wheel shapes, volutes, centre housing), a Roots lobe drawing.
#
# What is sourced and what is only looks:
#  - Wheel diameters come from the caller; for the turbo, from assets/turbo_parts/garrett_gtx3076r_gen2.json (retailer listings of
#    Garrett's table, a catalogue part, not any car's turbo).
#  - The H2R blower: 69 mm impeller, 6 + 6 blades, the drive ratios and the 6 litre chamber are Kawasaki's published figures; its shape
#    and the drive's place along the shaft are read off the cutaway photos listed in docs/engine_physics/15_turbo_compressor_research.md.
#  - Everything else (blade height, backsweep, volute and housing proportions, spring, port sizes) is a VISUAL estimate. It
#    carries no physics: the simulator's compressor_* spec fields are the physical inputs and are not read from these meshes.
#  - The shaft axis is +X and every wheel turns y toward z (positive about +X). Units are scene units (1 unit = 100 mm).

const MM := Units.MM_TO_SCENE
const PART_FILE := "res://assets/turbo_parts/garrett_gtx3076r_gen2.json"

# visual-only proportions (estimates, see above)
const COMPRESSOR_BLADES := 8 # the GTX3076R listing's count; a preset's turbo_blade_count replaces it
const TURBINE_BLADES := 9
const VISUAL_BACKSWEEP_DEG := 30.0
const INDUCER_DEG := 55.0 # blade angle at the eye, from the axis
const DRAWN_RPM_CAP := 120.0 # any faster and, at 60 fps, the blades and the chain seem to stand still or run backward

# H2R blower. Kawasaki 2015 Ninja H2R press kit, p. 4 and 6: six blades at the tip, 12 at the base; 8x planetary; more than 200 L/s at up to
# 100 m/s, so 2,000 mm2 of inlet, which with the hub's 12 mm is a 52 mm eye; 6 litre chamber.
const BLOWER_BLADES := 12
const BLOWER_EYE := 0.52
const PLANETARY := 8.0
const CHAMBER_LITRES := 6.0
const CHAMBER_DEPTH := 1.6 # depth over height, judged from the cutaway photo
# Along the shaft from the impeller, read off the rear cutaway photo (about +-15 mm, no dimensioned drawing found)
const RING_X := -1.27
const SPROCKET_X := -2.0
const RING_PITCH_R := 0.40 # inside a 93 mm ring gear; 8x then sets the sun at 5 mm and the planets at 17.5 mm
const SPROCKET_R := 0.295
const CHAIN_PITCH := 0.08 # visual
const VOLUTE_STEPS := 48
const BLADE_STEPS := 10


# A surface through the grid p(i, j), i in [0, nu], j in [0, nv]; closed_u joins i = nu back to i = 0 visually (the caller repeats the point).
static func _grid(nu: int, nv: int, point: Callable) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in nu:
		for j in nv:
			var a: Vector3 = point.call(i, j)
			var b: Vector3 = point.call(i + 1, j)
			var c: Vector3 = point.call(i + 1, j + 1)
			var d: Vector3 = point.call(i, j + 1)
			for v in [a, b, c, a, c, d]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


static func _material(color: Color, metallic := 0.6, rough := 0.45, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.metallic = metallic
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func _mesh_node(node_name: String, mesh: Mesh, mat: Material, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _cylinder(node_name: String, r_top: float, r_bottom: float, length: float, at: Vector3, mat: Material, parent: Node3D, open := false) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.cap_top = not open
	cm.cap_bottom = not open
	cm.top_radius = r_top
	cm.bottom_radius = r_bottom
	cm.height = length
	cm.radial_segments = 32
	var mi := _mesh_node(node_name, cm, mat, parent)
	mi.rotation_degrees = Vector3(0.0, 0.0, -90.0) # the cylinder's +Y becomes +X
	mi.position = at
	return mi


# Flow-path walls of a radial wheel at t (0 = eye, 1 = rim) as (x, r): quarter ellipses that start along the axis and end radially.
static func _hub_at(t: float, d_tip: float, axial_len: float) -> Vector2:
	return Vector2(axial_len * (1.0 - sin(t * PI * 0.5)), lerpf(d_tip * 0.09, d_tip * 0.5, 1.0 - cos(t * PI * 0.5)))


static func _shroud_at(t: float, d_tip: float, d_eye: float, axial_len: float, exit_span: float) -> Vector2:
	return Vector2(lerpf(axial_len, exit_span, sin(t * PI * 0.5)), lerpf(d_eye * 0.5, d_tip * 0.5, 1.0 - cos(t * PI * 0.5)))


# Impeller or turbine wheel on the X axis: a hub of revolution plus n blades between the hub and the shroud line. The blades turn from
# INDUCER_DEG at the eye to beta_deg at the rim, trailing the rotation. splitters = every second blade starts part-way down the flow path.
static func make_wheel(d_tip: float, d_eye: float, blades: int, beta_deg: float, axial_len: float, exit_span: float, mat: Material, splitters := false) -> Node3D:
	var wheel := Node3D.new()
	_mesh_node("hub", _grid(BLADE_STEPS, 24, func(i: int, j: int) -> Vector3:
		var p := _hub_at(float(i) / BLADE_STEPS, d_tip, axial_len)
		var a := TAU * float(j) / 24.0
		return Vector3(p.x, p.y * sin(a), p.y * cos(a))), mat, wheel)
	var nose := d_tip * 0.09
	_cylinder("nose", nose * 0.3, nose, nose * 1.6, Vector3(axial_len + nose * 0.8, 0.0, 0.0), mat, wheel)
	# wrap angle along the mean line: d(angle) = tan(beta) d(length) / radius
	var wrap := PackedFloat32Array([0.0])
	for i in BLADE_STEPS:
		var t0 := float(i) / BLADE_STEPS
		var t1 := float(i + 1) / BLADE_STEPS
		var p0 := (_hub_at(t0, d_tip, axial_len) + _shroud_at(t0, d_tip, d_eye, axial_len, exit_span)) * 0.5
		var p1 := (_hub_at(t1, d_tip, axial_len) + _shroud_at(t1, d_tip, d_eye, axial_len, exit_span)) * 0.5
		wrap.append(wrap[i] + tan(deg_to_rad(lerpf(INDUCER_DEG, beta_deg, (t0 + t1) * 0.5))) * p0.distance_to(p1) / ((p0.y + p1.y) * 0.5))
	for k in blades:
		var base := TAU * float(k) / blades
		var first := int(BLADE_STEPS * 0.4) if splitters and k % 2 == 1 else 0
		_mesh_node("blade_%d" % k, _grid(BLADE_STEPS - first, 4, func(i: int, j: int) -> Vector3:
			var t := float(i + first) / BLADE_STEPS
			var p := _hub_at(t, d_tip, axial_len).lerp(_shroud_at(t, d_tip, d_eye, axial_len, exit_span), float(j) / 4.0)
			var a := base + wrap[i + first]
			return Vector3(p.x, p.y * sin(a), p.y * cos(a))), mat, wheel)
	return wheel


# The housing wall just outside the blades' shroud line.
static func _shroud(d_tip: float, d_eye: float, axial_len: float, exit_span: float, mat: Material, parent: Node3D) -> void:
	_mesh_node("shroud", _grid(BLADE_STEPS, 32, func(i: int, j: int) -> Vector3:
		var p := _shroud_at(float(i) / BLADE_STEPS, d_tip, d_eye, axial_len, exit_span) + Vector2(d_tip * 0.015, d_tip * 0.015)
		var a := TAU * float(j) / 32.0
		return Vector3(p.x, p.y * sin(a), p.y * cos(a))), mat, parent)


# Spiral housing (volute) around the X axis: the tube's cross-section area grows linearly with the angle, which is what an A/R is.
# Returns the housing with its outer duct. rho_max is the tube radius at the duct. A compressor's scroll (discharge = true) grows the way the
# wheel turns and blows upward at -Z; a turbine's shrinks that way and is fed from above at +Z.
static func make_volute(r_wheel: float, rho_max: float, x: float, mat: Material, discharge := false) -> Node3D:
	var vol := Node3D.new()
	vol.position = Vector3(x, 0.0, 0.0)
	var side := -1.0 if discharge else 1.0
	_mesh_node("scroll", _grid(VOLUTE_STEPS, 16, func(i: int, j: int) -> Vector3:
		var phi := TAU * float(i) / VOLUTE_STEPS
		var rho := maxf(rho_max * sqrt(phi / TAU), 0.0005)
		var a := TAU * float(j) / 16.0
		var radial := r_wheel + rho + rho * cos(a)
		return Vector3(rho * sin(a), radial * sin(phi), side * radial * cos(phi))), mat, vol)
	# the duct joins the end of the scroll tangentially
	var duct := _cylinder("outlet", rho_max, rho_max, rho_max * 3.0, Vector3.ZERO, mat, vol, true)
	duct.rotation_degrees = Vector3.ZERO
	duct.position = Vector3(0.0, rho_max * 1.5, side * (r_wheel + rho_max))
	return vol


# Turbocharger from the catalogue part file (or a dictionary with the same keys). Compressor on +X, turbine on -X.
static func make_turbo(part: Dictionary, blades := COMPRESSOR_BLADES) -> Node3D:
	var turbo := Node3D.new()
	turbo.name = "Turbo"
	var c_tip: float = float(part["compressor_exducer_mm"]) * MM
	var c_eye: float = float(part["compressor_inducer_mm"]) * MM
	var t_tip: float = float(part["turbine_inducer_mm"]) * MM # Garrett's "inducer" is the wheel's large (rim) diameter
	var t_exit: float = float(part["turbine_exducer_mm"]) * MM
	var steel := _material(Color(0.55, 0.57, 0.6), 0.85, 0.3)
	var cast_iron := _material(Color(0.2, 0.18, 0.17), 0.3, 0.7)
	var half_centre := 0.9 * c_tip * 0.5
	# centre housing and shaft
	_cylinder("centre_housing", c_tip * 0.28, c_tip * 0.28, half_centre * 2.0, Vector3.ZERO, cast_iron, turbo)
	_cylinder("shaft", c_tip * 0.07, c_tip * 0.07, half_centre * 2.4, Vector3.ZERO, steel, turbo)
	# compressor wheel (+X), housing translucent so the wheel shows
	var cw := make_wheel(c_tip, c_eye, blades, VISUAL_BACKSWEEP_DEG, c_tip * 0.42, c_tip * 0.07, steel)
	cw.name = "compressor_wheel"
	cw.position = Vector3(half_centre, 0.0, 0.0)
	turbo.add_child(cw)
	var c_glass := _material(Color(0.75, 0.78, 0.82), 0.7, 0.4, 0.35)
	var cv := make_volute(c_tip * 0.5 + c_tip * 0.03, c_tip * 0.2, half_centre + c_tip * 0.08, c_glass, true)
	cv.name = "compressor_housing"
	turbo.add_child(cv)
	# inlet snout: the housing wall around the inducer, so the blades do not stand out in the air
	_cylinder("compressor_inlet", c_eye * 0.54, c_eye * 0.54, c_tip * 0.35, Vector3(half_centre + c_tip * 0.6, 0.0, 0.0), c_glass, turbo, true)
	# turbine wheel (-X), mirrored
	var tw := make_wheel(t_tip, t_exit, TURBINE_BLADES, 0.0, t_tip * 0.35, t_tip * 0.1, steel)
	tw.name = "turbine_wheel"
	tw.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	tw.position = Vector3(-half_centre, 0.0, 0.0)
	turbo.add_child(tw)
	var tv := make_volute(t_tip * 0.5 + t_tip * 0.03, t_tip * 0.22, -half_centre - t_tip * 0.08, _material(Color(0.25, 0.22, 0.2), 0.3, 0.7, 0.4))
	tv.name = "turbine_housing"
	turbo.add_child(tv)
	# where the exhaust arrives (the end of the tangential inlet duct) and which way the gas leaves, in turbo space: a layout can attach to these
	var rho_t := t_tip * 0.22
	turbo.set_meta("turbine_inlet", tv.position + Vector3(0.0, 3.0 * rho_t, t_tip * 0.5 + t_tip * 0.03 + rho_t))
	turbo.set_meta("turbine_exit_dir", Vector3(-1.0, 0.0, 0.0))
	# where the compressed air leaves (the end of the compressor volute's outlet duct), in turbo space, and the way it leaves
	var rho_c := c_tip * 0.2
	turbo.set_meta("compressor_outlet", cv.position + Vector3(0.0, 3.0 * rho_c, -(c_tip * 0.5 + c_tip * 0.03 + rho_c)))
	turbo.set_meta("compressor_outlet_dir", Vector3(0.0, 1.0, 0.0))
	_cylinder("turbine_outlet", t_exit * 0.56, t_exit * 0.56, t_tip * 0.5, Vector3(-half_centre - t_tip * 0.3, 0.0, 0.0), _material(Color(0.25, 0.22, 0.2), 0.3, 0.7, 0.4), turbo, true)
	turbo.set_meta("turbine_outlet", Vector3(-half_centre - t_tip * 0.55, 0.0, 0.0))
	return turbo


# A charge cooler: a finned core between two end tanks, each with a stub for the pipe. Core size is a visual choice. The long axis is X; the
# stubs point along +X and -X, centred on the core. Returns the node; "inlet" and "outlet" metas give the stub ends in its own space.
static func make_intercooler(length: float, height: float, depth: float) -> Node3D:
	var c := Node3D.new()
	c.name = "Intercooler"
	var core := _material(Color(0.35, 0.37, 0.4), 0.7, 0.5)
	var tank := _material(Color(0.62, 0.64, 0.67), 0.8, 0.35)
	var body := MeshInstance3D.new()
	body.name = "core"
	var box := BoxMesh.new()
	box.size = Vector3(length, height, depth)
	body.mesh = box
	body.material_override = core
	c.add_child(body)
	# fins: thin plates across the core
	var fin_mesh := BoxMesh.new()
	fin_mesh.size = Vector3(length * 0.015, height * 1.04, depth * 1.04)
	for i in 14:
		var fin := MeshInstance3D.new()
		fin.name = "fin_%d" % i
		fin.mesh = fin_mesh
		fin.material_override = tank
		fin.position = Vector3(lerpf(-length * 0.46, length * 0.46, float(i) / 13.0), 0.0, 0.0)
		c.add_child(fin)
	for side in [-1.0, 1.0]:
		var t := MeshInstance3D.new()
		t.name = "tank_%s" % ("in" if side < 0.0 else "out")
		var tm := BoxMesh.new()
		tm.size = Vector3(length * 0.1, height * 1.1, depth * 1.1)
		t.mesh = tm
		t.material_override = tank
		t.position = Vector3(side * (length * 0.5 + length * 0.05), 0.0, 0.0)
		c.add_child(t)
		_cylinder("stub_%s" % ("in" if side < 0.0 else "out"), depth * 0.3, depth * 0.3, length * 0.12, Vector3(side * (length * 0.5 + length * 0.16), 0.0, 0.0), tank, c)
	c.set_meta("inlet", Vector3(-(length * 0.5 + length * 0.22), 0.0, 0.0))
	c.set_meta("outlet", Vector3(length * 0.5 + length * 0.22, 0.0, 0.0))
	return c


static func load_part(path := PART_FILE) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}


# The H2R's centrifugal blower: impeller and scroll, a planetary step-up behind it and the chain sprocket that drives it. duct_top is the height
# of the discharge duct's end above the shaft, chain_foot where the chain enters the crankcase below it. The meta "covers" lists the
# castings. Kawasaki does not say which planetary member is held: a held carrier is drawn, because then a crank turning forward, reversed once by
# the step gear, turns the impeller the way the photographed scroll is wound.
static func make_centrifugal_blower(d_impeller_mm: float, duct_top := 1.3, chain_foot := -1.2) -> Node3D:
	var b := Node3D.new()
	b.name = "CentrifugalBlower"
	var d := d_impeller_mm * MM
	var steel := _material(Color(0.6, 0.62, 0.65), 0.85, 0.3)
	var bright := _material(Color(0.82, 0.84, 0.87), 0.9, 0.22)
	var cast := _material(Color(0.5, 0.52, 0.55), 0.55, 0.5)
	var covers: Array[Node3D] = []
	var iw := make_wheel(d, BLOWER_EYE, BLOWER_BLADES, VISUAL_BACKSWEEP_DEG, d * 0.42, d * 0.07, bright, true)
	iw.name = "impeller"
	b.add_child(iw)
	_cylinder("impeller_shaft", 0.03, 0.03, -RING_X, Vector3(RING_X * 0.5, 0.0, 0.0), steel, iw)
	# housing: scroll, the wall over the blades, the inlet ring on the open side and a back plate
	var rho := d * 0.2
	var r_scroll := d * 0.53
	var housing := make_volute(r_scroll, rho, d * 0.05, cast, true)
	housing.name = "compressor_housing"
	b.add_child(housing)
	covers.append(housing.get_node("scroll"))
	var duct := housing.get_node("outlet") as MeshInstance3D
	(duct.mesh as CylinderMesh).top_radius = 0.24 # the duct widens to 48 mm at the chamber (photo, against the 69 mm wheel)
	(duct.mesh as CylinderMesh).height = duct_top
	duct.position.y = duct_top * 0.5
	covers.append(duct)
	for k in 2: # the two seal rings of the joint below the chamber
		_mesh_node("seal_%d" % k, _torus(0.235, 0.265), bright, housing).position = Vector3(0.0, duct_top - 0.42 + 0.1 * k, duct.position.z)
	_shroud(d, BLOWER_EYE, d * 0.42, d * 0.07, cast, b)
	covers.append(b.get_node("shroud"))
	covers.append(_cylinder("inlet_ring", BLOWER_EYE * 0.53, BLOWER_EYE * 0.53, 0.12, Vector3(d * 0.42 + 0.06, 0.0, 0.0), cast, b, true))
	_cylinder("back_plate", r_scroll + rho, r_scroll + rho, 0.03, Vector3(-0.05, 0.0, 0.0), cast, b)
	for k in 9: # housing screws, round the rim
		var a := TAU * (float(k) + 0.5) / 9.0
		_cylinder("screw_%d" % k, 0.035, 0.035, 0.08, Vector3(-0.01, (r_scroll + rho * 0.85) * sin(a), (r_scroll + rho * 0.85) * cos(a)), bright, b)
	# planetary: the ring is driven, the planets turn on fixed pins, the sun is on the impeller shaft
	var sun_r := RING_PITCH_R / PLANETARY
	var planet_r := (RING_PITCH_R - sun_r) * 0.5
	var tooth := sun_r * 2.0 / 10.0 # 10 / 35 / 80 teeth give the 8x; the real counts are not published
	_gear(iw, "sun", 10, tooth, RING_X, steel)
	(iw.get_node("sun") as Node3D).rotate_x(PI / 10.0) # half a tooth, so its teeth sit in the planets' gaps
	for k in 3: # three is the most that fit round the sun at this ratio
		var pin := Node3D.new()
		pin.name = "planet_%d" % k
		var a := TAU * float(k) / 3.0
		pin.position = Vector3(0.0, sin(a), cos(a)) * (sun_r + planet_r)
		b.add_child(pin)
		_gear(pin, "teeth", 35, tooth, RING_X, steel)
	_cylinder("carrier", sun_r + planet_r + 0.06, sun_r + planet_r + 0.06, 0.05, Vector3(RING_X + 0.18, 0.0, 0.0), cast, b)
	var drive := Node3D.new()
	drive.name = "drive_shaft"
	b.add_child(drive)
	_cylinder("ring_gear", 0.465, 0.465, 0.24, Vector3(RING_X, 0.0, 0.0), steel, drive, true)
	_cylinder("ring_bore", RING_PITCH_R, RING_PITCH_R, 0.24, Vector3(RING_X, 0.0, 0.0), steel, drive, true)
	_cylinder("ring_web", 0.465, 0.465, 0.03, Vector3(RING_X - 0.13, 0.0, 0.0), steel, drive)
	_cylinder("input_shaft", 0.09, 0.09, RING_X - 0.13 - SPROCKET_X + 0.14, Vector3((RING_X - 0.13 + SPROCKET_X - 0.14) * 0.5, 0.0, 0.0), steel, drive)
	EngineModel._timing_sprocket(drive, SPROCKET_R, 23, Vector3(SPROCKET_X, 0.0, 0.0), steel)
	for x in [-1.52, -1.76]:
		_cylinder("bearing", 0.21, 0.21, 0.1, Vector3(x, 0.0, 0.0), bright, b)
	# castings round the drive: gear case, bearing carrier, and the chain case standing on the crankcase
	covers.append(_cylinder("nose_case", 0.2, 0.36, 0.95, Vector3(-0.54, 0.0, 0.0), cast, b))
	covers.append(_cylinder("gear_case", 0.53, 0.53, 0.5, Vector3(RING_X, 0.0, 0.0), cast, b))
	covers.append(_cylinder("bearing_case", 0.27, 0.27, 0.36, Vector3(-1.66, 0.0, 0.0), cast, b))
	covers.append(_cylinder("chain_case_top", 0.4, 0.4, 0.3, Vector3(SPROCKET_X, 0.0, 0.0), cast, b))
	covers.append(_box("chain_case", Vector3(0.3, -chain_foot, 0.8), Vector3(SPROCKET_X, chain_foot * 0.5, 0.0), cast, b))
	covers.append(_box("gear_case_foot", Vector3(0.28, -chain_foot, 0.5), Vector3(RING_X, chain_foot * 0.5, 0.0), cast, b))
	# the chain: up from the crankcase, over the sprocket and back. Its lower sprocket is inside the case and is not drawn: no source places it.
	var links := MultiMeshInstance3D.new()
	links.name = "chain"
	links.multimesh = MultiMesh.new()
	links.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var link := BoxMesh.new()
	link.size = Vector3(0.1, 0.035, CHAIN_PITCH * 0.8)
	links.multimesh.mesh = link
	links.multimesh.instance_count = int((-2.0 * chain_foot + PI * SPROCKET_R) / CHAIN_PITCH)
	links.material_override = steel
	links.position.x = SPROCKET_X
	links.set_meta("foot", chain_foot)
	b.add_child(links)
	_pose_chain(links, 0.0)
	b.set_meta("covers", covers)
	b.set_meta("duct_end", Vector3(housing.position.x, duct_top, duct.position.z))
	return b


static func _gear(parent: Node3D, gear_name: String, teeth: int, tooth: float, x: float, mat: Material) -> void:
	var gear := CSGPolygon3D.new()
	gear.name = gear_name
	gear.polygon = GearboxModel.gear_outline(teeth, tooth)
	gear.depth = 0.2
	gear.material = mat
	gear.rotation.y = PI * 0.5
	gear.position.x = x - gear.depth * 0.5
	parent.add_child(gear)


static func _torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	return t


static func _box(node_name: String, size: Vector3, at: Vector3, mat: Material, parent: Node3D) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := _mesh_node(node_name, bm, mat, parent)
	mi.position = at
	return mi


# Lays the links along the chain's path, moved on by `travel` (scene units, wrapped to one pitch since the links are alike).
static func _pose_chain(links: MultiMeshInstance3D, travel: float) -> void:
	var straight := -float(links.get_meta("foot"))
	var arc := PI * SPROCKET_R
	for i in links.multimesh.instance_count:
		var s := (float(i) + fposmod(travel / CHAIN_PITCH, 1.0)) * CHAIN_PITCH
		var at := Vector3(0.0, s - straight, SPROCKET_R)
		var turn := -PI * 0.5
		if s > straight + arc:
			at = Vector3(0.0, straight + arc - s, -SPROCKET_R)
			turn = PI * 0.5
		elif s > straight:
			var a := (s - straight) / SPROCKET_R
			at = Vector3(0.0, sin(a), cos(a)) * SPROCKET_R
			turn = a - PI * 0.5
		links.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, -turn), at))


# A cast intake chamber with rounded edges, `width` across and CHAMBER_DEPTH times as deep as it is high, sized so the drawn mesh holds `litres` (1 scene unit cubed
# is 1 litre). Split flange and screws as on the H2R's. The meta "half" is its half height.
static func make_intake_chamber(width: float, litres: float) -> Node3D:
	var c := Node3D.new()
	c.name = "IntakeChamber"
	var alu := _material(Color(0.72, 0.74, 0.77), 0.6, 0.42)
	var bump := func(angle: float) -> float: # a superellipse coordinate: flat sides, rounded corners
		return signf(sin(angle)) * pow(absf(sin(angle)), 0.35)
	var unit := func(i: int, j: int) -> Vector3:
		var v := PI * float(i) / 24.0
		var u := TAU * float(j) / 48.0
		return Vector3(bump.call(v + PI * 0.5), bump.call(v) * bump.call(u), bump.call(v) * bump.call(u + PI * 0.5))
	var volume := 0.0
	for i in 24:
		for j in 48:
			var p: Array[Vector3] = [unit.call(i, j), unit.call(i + 1, j), unit.call(i + 1, j + 1), unit.call(i, j + 1)]
			volume += p[0].dot(p[1].cross(p[2]) + p[2].cross(p[3])) / 6.0
	var half := sqrt(litres / (absf(volume) * width * 0.5 * CHAMBER_DEPTH))
	var size := Vector3(width * 0.5, half, half * CHAMBER_DEPTH)
	_mesh_node("shell", _grid(24, 48, func(i: int, j: int) -> Vector3: return unit.call(i, j) * size), alu, c)
	_mesh_node("flange", _grid(24, 48, func(i: int, j: int) -> Vector3: return unit.call(i, j) * Vector3(size.x + 0.07, 0.03, size.z + 0.07)), alu, c).position.y = -half * 0.35
	for x in [-0.8, -0.4, 0.0, 0.4, 0.8]:
		for z in [-1.0, 1.0]:
			_cylinder("screw", 0.035, 0.035, 0.12, Vector3(x * size.x, -half * 0.35, z * (size.z + 0.03)), alu, c).rotation_degrees = Vector3.ZERO
	c.set_meta("half", half)
	return c


# Blow-off / bypass valve: body with an inlet port below and an outlet to the side, a piston, a spring and a vacuum cap on top.
# Axis is +Y. Sizes are visual; port_mm is the inlet diameter.
static func make_blow_off_valve(port_mm: float) -> Node3D:
	var v := Node3D.new()
	v.name = "BlowOffValve"
	var r := port_mm * MM * 0.5
	var body := _material(Color(0.75, 0.2, 0.15), 0.5, 0.4)
	var metal := _material(Color(0.7, 0.72, 0.75), 0.9, 0.3)
	var inlet := _cylinder("inlet", r, r, r * 1.4, Vector3(0.0, -r * 1.2, 0.0), body, v)
	inlet.rotation_degrees = Vector3.ZERO
	var chamber := _cylinder("chamber", r * 1.5, r * 1.5, r * 1.6, Vector3(0.0, r * 0.4, 0.0), body, v)
	chamber.rotation_degrees = Vector3.ZERO
	_cylinder("outlet", r * 0.8, r * 0.8, r * 1.6, Vector3(r * 1.6, 0.0, 0.0), body, v)
	var piston := _cylinder("piston", r * 1.2, r * 1.2, r * 0.3, Vector3(0.0, r * 0.2, 0.0), metal, v)
	piston.rotation_degrees = Vector3.ZERO
	# spring: a helix of tube from the piston up to the cap
	var turns := 6.0
	var spring := _grid(48, 6, func(i: int, j: int) -> Vector3:
		var t := float(i) / 48.0
		var a := TAU * turns * t
		var ring := TAU * float(j) / 6.0
		var rc := r * 0.8 + r * 0.05 * cos(ring)
		return Vector3(rc * cos(a), r * 0.4 + r * 0.9 * t + r * 0.05 * sin(ring), rc * sin(a)))
	_mesh_node("spring", spring, metal, v)
	var cap := _cylinder("cap", r * 1.5, r * 1.5, r * 0.3, Vector3(0.0, r * 1.45, 0.0), body, v)
	cap.rotation_degrees = Vector3.ZERO
	var nipple := _cylinder("vacuum_nipple", r * 0.2, r * 0.2, r * 0.6, Vector3(0.0, r * 1.9, 0.0), metal, v)
	nipple.rotation_degrees = Vector3.ZERO
	return v


# Roots / screw rotor pair in a case: `lobes` lobes each, helical twist `twist_deg` over the length (a patent cites 360 / (2 n)
# degrees end to end for a Roots blower). The lobe profile r = r0 (1 + 0.3 cos(n theta)) is a stylised outline after the Roots drawing.
static func make_roots_rotors(lobes: int, length_mm: float, rotor_radius_mm: float, twist_deg: float) -> Node3D:
	var root := Node3D.new()
	root.name = "RootsRotors"
	var rotor_length := length_mm * MM
	var r0 := rotor_radius_mm * MM * 0.8
	var alu := _material(Color(0.72, 0.74, 0.78), 0.8, 0.35)
	var spacing := r0 * 2.1
	for rotor in 2:
		var hand := 1.0 if rotor == 0 else -1.0
		var phase := 0.0 if rotor == 0 else PI / float(lobes)
		var mesh := _grid(24, 72, func(i: int, j: int) -> Vector3:
			var x := rotor_length * float(i) / 24.0
			var a := TAU * float(j) / 72.0
			var r := r0 * (1.0 + 0.3 * cos(float(lobes) * a))
			var turn := hand * deg_to_rad(twist_deg) * float(i) / 24.0 + phase
			return Vector3(x, r * sin(a + turn), r * cos(a + turn)))
		var mi := _mesh_node("rotor_%d" % rotor, mesh, alu, root)
		mi.position = Vector3(0.0, 0.0, (spacing * 0.5) * (-1.0 if rotor == 0 else 1.0))
	var case_mat := _material(Color(0.3, 0.32, 0.36), 0.5, 0.5, 0.3)
	var case := MeshInstance3D.new()
	case.name = "case"
	var box := BoxMesh.new()
	box.size = Vector3(rotor_length * 1.05, r0 * 2.6, spacing + r0 * 2.6)
	case.mesh = box
	case.material_override = case_mat
	case.position = Vector3(rotor_length * 0.5, 0.0, 0.0)
	root.add_child(case)
	return root


# Spin a part's rotating children (wheels, impeller, rotors) for rpm over dt seconds, about X. Visual only.
static func spin(part: Node3D, rpm: float, dt: float) -> void:
	var step := rpm * TAU / 60.0 * dt
	for n in ["compressor_wheel", "turbine_wheel", "impeller"]:
		var w := part.get_node_or_null(n) as Node3D
		if w != null:
			w.rotate_object_local(Vector3.RIGHT, step * (-1.0 if n == "turbine_wheel" else 1.0))
	var drive := part.get_node_or_null("drive_shaft") as Node3D
	if drive != null: # the blower's gear train: carrier held, so the ring runs backward at 1/8 and the planets follow it
		var ring_step := -step / PLANETARY
		drive.rotate_object_local(Vector3.RIGHT, ring_step)
		for k in 3:
			(part.get_node("planet_%d" % k) as Node3D).rotate_object_local(Vector3.RIGHT, ring_step * 80.0 / 35.0)
		var travel := float(part.get_meta("chain_travel", 0.0)) - ring_step * SPROCKET_R
		part.set_meta("chain_travel", fposmod(travel, CHAIN_PITCH))
		_pose_chain(part.get_node("chain") as MultiMeshInstance3D, travel)
	var r0 := part.get_node_or_null("rotor_0") as Node3D
	var r1 := part.get_node_or_null("rotor_1") as Node3D
	if r0 != null and r1 != null:
		r0.rotate_object_local(Vector3.RIGHT, step)
		r1.rotate_object_local(Vector3.RIGHT, -step)
