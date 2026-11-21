class_name BoostHardware
extends RefCounted

# Procedural 3D parts for forced induction: a turbocharger, a centrifugal blower, a blow-off valve and Roots/screw rotors. All are
# original shapes built from numbers, checked by eye against the reference images in docs/reference_images (licences in LICENSES.md):
# a sectioned Garrett turbocharger and a NASA sectioned turbocharger (wheel shapes, volutes, centre housing), a Roots lobe drawing.
#
# What is sourced and what is only looks:
#  - Wheel diameters come from the caller; for the turbo, from assets/turbo_parts/garrett_gtx3076r_gen2.json (retailer listings of
#    Garrett's table, a catalogue part, not any car's turbo).
#  - Everything else (blade counts, blade height, backsweep, volute and housing proportions, spring, port sizes) is a VISUAL estimate. It
#    carries no physics: the simulator's compressor_* spec fields are the physical inputs and are not read from these meshes.
#  - The shaft axis is +X. Units are scene units (1 unit = 100 mm).

const MM := Units.MM_TO_SCENE
const PART_FILE := "res://assets/turbo_parts/garrett_gtx3076r_gen2.json"

# visual-only proportions (estimates, see above)
const COMPRESSOR_BLADES := 6
const TURBINE_BLADES := 9
const BLOWER_BLADES := 12 # Kawasaki: 6 at the tip widening to 12 at the base; shown as 12
const VISUAL_BACKSWEEP_DEG := 30.0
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


static func _cylinder(node_name: String, r_top: float, r_bottom: float, length: float, at: Vector3, mat: Material, parent: Node3D) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bottom
	cm.height = length
	cm.radial_segments = 32
	var mi := _mesh_node(node_name, cm, mat, parent)
	mi.rotation_degrees = Vector3(0.0, 0.0, -90.0) # the cylinder's +Y becomes +X
	mi.position = at
	return mi


# Impeller or turbine wheel on the X axis: a hub of revolution plus n blades. The blade is a constant-angle spiral, so the wrap
# angle is tan(beta) ln(r / r_eye); beta = 0 is a radial blade. radial_in = true is a turbine (flow enters at the rim, leaves along the axis).
static func make_wheel(d_tip: float, d_eye: float, blades: int, beta_deg: float, axial_len: float, exit_span: float, radial_in: bool, mat: Material) -> Node3D:
	var wheel := Node3D.new()
	var r2 := d_tip * 0.5
	var r_eye := d_eye * 0.5
	var tan_b := tan(deg_to_rad(beta_deg))
	var dir := -1.0 if radial_in else 1.0 # sign of the axial direction along the flow path
	# hub contour: axial position x(t) falls from axial_len at the eye to 0 at the rim, in a quarter-curve
	var hub := func(t: float) -> Vector2:
		return Vector2(axial_len * pow(1.0 - t, 2.0), lerpf(r_eye * 0.25, r2, t)) # (x, r)
	_mesh_node("hub", _grid(BLADE_STEPS, 24, func(i: int, j: int) -> Vector3:
		var p: Vector2 = hub.call(float(i) / BLADE_STEPS)
		var a := TAU * float(j) / 24.0
		return Vector3(p.x, p.y * sin(a), p.y * cos(a))), mat, wheel)
	for k in blades:
		var base := TAU * float(k) / blades
		_mesh_node("blade_%d" % k, _grid(BLADE_STEPS, 4, func(i: int, j: int) -> Vector3:
			var t := float(i) / BLADE_STEPS
			var p: Vector2 = hub.call(t)
			var r_hub: float = p.y
			var r_shroud := lerpf(r_eye, r2, t) # the blade's outer edge follows the housing wall, from the eye to the rim
			var r := lerpf(r_hub, maxf(r_shroud, r_hub), float(j) / 4.0)
			var a := base + dir * tan_b * log(maxf(r, r_eye * 0.25) / (r_eye * 0.25))
			var x: float = p.x + lerpf(r_eye * 0.7, exit_span, t) * float(j) / 4.0
			return Vector3(x, r * sin(a), r * cos(a))), mat, wheel)
	return wheel


# Spiral housing (volute) around the X axis: the tube's cross-section area grows linearly with the angle, which is what an A/R is.
# Returns the housing with its outlet duct. rho_max is the tube radius at the exit.
static func make_volute(r_wheel: float, rho_max: float, x: float, mat: Material) -> Node3D:
	var vol := Node3D.new()
	vol.position = Vector3(x, 0.0, 0.0)
	var centre := func(phi: float) -> float:
		return r_wheel + rho_max * sqrt(phi / TAU) * 1.0
	_mesh_node("scroll", _grid(VOLUTE_STEPS, 16, func(i: int, j: int) -> Vector3:
		var phi := TAU * float(i) / VOLUTE_STEPS
		var rho := maxf(rho_max * sqrt(phi / TAU), 0.0005)
		var a := TAU * float(j) / 16.0
		var rc: float = centre.call(phi) + rho * 0.0
		var radial := rc + rho * cos(a)
		return Vector3(rho * sin(a), radial * sin(phi), radial * cos(phi))), mat, vol)
	# outlet duct: leaves tangentially from the end of the scroll
	var rc_end: float = centre.call(TAU)
	var duct := _cylinder("outlet", rho_max, rho_max, rho_max * 3.0, Vector3.ZERO, mat, vol)
	duct.rotation_degrees = Vector3(0.0, 0.0, 0.0)
	duct.position = Vector3(0.0, rho_max * 1.5, rc_end)
	return vol


# Turbocharger from the catalogue part file (or a dictionary with the same keys). Compressor on +X, turbine on -X.
static func make_turbo(part: Dictionary, visual_backsweep_deg := VISUAL_BACKSWEEP_DEG) -> Node3D:
	var turbo := Node3D.new()
	turbo.name = "Turbo"
	var c_tip: float = float(part["compressor_exducer_mm"]) * MM
	var c_eye: float = float(part["compressor_inducer_mm"]) * MM
	var t_tip: float = float(part["turbine_inducer_mm"]) * MM # Garrett's "inducer" is the wheel's large (rim) diameter
	var t_exit: float = float(part["turbine_exducer_mm"]) * MM
	var steel := _material(Color(0.55, 0.57, 0.6), 0.85, 0.3)
	var cast_iron := _material(Color(0.2, 0.18, 0.17), 0.3, 0.7)
	var alu := _material(Color(0.7, 0.72, 0.75), 0.8, 0.4)
	var half_centre := 0.9 * c_tip * 0.5
	# centre housing and shaft
	_cylinder("centre_housing", c_tip * 0.28, c_tip * 0.28, half_centre * 2.0, Vector3.ZERO, cast_iron, turbo)
	_cylinder("shaft", c_tip * 0.07, c_tip * 0.07, half_centre * 2.4, Vector3.ZERO, steel, turbo)
	# compressor wheel (+X), housing translucent so the wheel shows
	var cw := make_wheel(c_tip, c_eye, COMPRESSOR_BLADES, visual_backsweep_deg, c_tip * 0.42, c_tip * 0.07, false, steel)
	cw.name = "compressor_wheel"
	cw.position = Vector3(half_centre, 0.0, 0.0)
	turbo.add_child(cw)
	var cv := make_volute(c_tip * 0.5 + c_tip * 0.03, c_tip * 0.2, half_centre + c_tip * 0.08, _material(Color(0.75, 0.78, 0.82), 0.7, 0.4, 0.35))
	cv.name = "compressor_housing"
	turbo.add_child(cv)
	# inlet snout: the housing wall around the inducer, so the blades do not stand out in the air
	_cylinder("compressor_inlet", c_eye * 0.54, c_eye * 0.54, c_tip * 0.5, Vector3(half_centre + c_tip * 0.3, 0.0, 0.0), _material(Color(0.75, 0.78, 0.82), 0.7, 0.4, 0.35), turbo)
	# turbine wheel (-X), mirrored
	var tw := make_wheel(t_tip, t_exit, TURBINE_BLADES, 0.0, t_tip * 0.35, t_tip * 0.1, true, steel)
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
	turbo.set_meta("compressor_outlet", cv.position + Vector3(0.0, 3.0 * rho_c, c_tip * 0.5 + c_tip * 0.03 + rho_c))
	turbo.set_meta("compressor_outlet_dir", Vector3(0.0, 1.0, 0.0))
	_cylinder("turbine_outlet", t_exit * 0.56, t_exit * 0.56, t_tip * 0.5, Vector3(-half_centre - t_tip * 0.3, 0.0, 0.0), _material(Color(0.25, 0.22, 0.2), 0.3, 0.7, 0.4), turbo)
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


# Centrifugal blower (the Kawasaki H2R kind): an impeller in a volute, with a drive case behind it. Diameter from the caller.
static func make_centrifugal_blower(d_impeller_mm: float) -> Node3D:
	var b := Node3D.new()
	b.name = "CentrifugalBlower"
	var d := d_impeller_mm * MM
	var steel := _material(Color(0.6, 0.62, 0.65), 0.85, 0.3)
	var iw := make_wheel(d, d * 0.55, BLOWER_BLADES, VISUAL_BACKSWEEP_DEG, d * 0.4, d * 0.07, false, steel)
	iw.name = "impeller"
	b.add_child(iw)
	b.add_child(make_volute(d * 0.5 + d * 0.03, d * 0.2, d * 0.05, _material(Color(0.75, 0.78, 0.82), 0.7, 0.4, 0.35)))
	_cylinder("drive_case", d * 0.45, d * 0.45, d * 0.5, Vector3(-d * 0.3, 0.0, 0.0), _material(Color(0.3, 0.3, 0.33), 0.6, 0.5), b)
	return b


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
	var outlet := _cylinder("outlet", r * 0.8, r * 0.8, r * 1.6, Vector3(r * 1.6, 0.0, 0.0), body, v)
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
	var len := length_mm * MM
	var r0 := rotor_radius_mm * MM * 0.8
	var alu := _material(Color(0.72, 0.74, 0.78), 0.8, 0.35)
	var spacing := r0 * 2.1
	for rotor in 2:
		var hand := 1.0 if rotor == 0 else -1.0
		var phase := 0.0 if rotor == 0 else PI / float(lobes)
		var mesh := _grid(24, 72, func(i: int, j: int) -> Vector3:
			var x := len * float(i) / 24.0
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
	box.size = Vector3(len * 1.05, r0 * 2.6, spacing + r0 * 2.6)
	case.mesh = box
	case.material_override = case_mat
	case.position = Vector3(len * 0.5, 0.0, 0.0)
	root.add_child(case)
	return root


# Spin a part's rotating children (wheels, impeller, rotors) for rpm over dt seconds, about X. Visual only.
static func spin(part: Node3D, rpm: float, dt: float) -> void:
	var step := rpm * TAU / 60.0 * dt
	for n in ["compressor_wheel", "turbine_wheel", "impeller"]:
		var w := part.get_node_or_null(n) as Node3D
		if w != null:
			w.rotate_object_local(Vector3.RIGHT, step * (-1.0 if n == "turbine_wheel" else 1.0))
	var r0 := part.get_node_or_null("rotor_0") as Node3D
	var r1 := part.get_node_or_null("rotor_1") as Node3D
	if r0 != null and r1 != null:
		r0.rotate_object_local(Vector3.RIGHT, step)
		r1.rotate_object_local(Vector3.RIGHT, -step)
