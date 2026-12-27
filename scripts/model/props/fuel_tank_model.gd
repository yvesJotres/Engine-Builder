class_name FuelTankModel
extends Node3D

# Tank above the engine. Its shape and bounding dimensions are visual estimates, not a measured internal volume.

# 12 L, width x height x length in scene units: a 12 L cafe-racer tank listed at 279 x 216 x 527 mm. No OEM sportbike tank
# measurement was found (docs/frame_references.md).
const BASE_SIZE := Vector3(2.8, 2.15, 5.3)

# The 2015 YZF-R1M's tank and airbox cover as one shell, rear to front: mm ahead of the swingarm pivot, half width, top and bottom
# above the pivot. Outline off the 2020 R1M's top view, heights off the 2015 R1M's left side (docs/frame_references.md).
const R1M := [[-106, 90, 412, 372], [-77, 110, 429, 371], [-27, 118, 484, 380], [33, 137, 535, 388], [93, 166, 560, 384], [153, 198, 562, 376],
	[213, 218, 556, 366], [263, 227, 547, 370], [333, 207, 535, 403], [398, 188, 522, 433], [453, 130, 510, 451], [479, 55, 474, 455]]
const R1M_CAP := [203, 57] # ahead of the pivot, radius

var size := BASE_SIZE * pow(FuelTank.TANK_LITRES / 12.0, 1.0 / 3.0)

var _level: MeshInstance3D
var _underside: Array = [] # [z, bottom] of the shaped tank
var _pump: Node3D
var _gauge: MeshInstance3D
var _gauge_x := 0.0
var _gauge_scale := 1.0
var _level_mesh: CylinderMesh
var _level_material: StandardMaterial3D
var _bottom := 0.0
var _size_factor := 1.0
var _authored_shell: Node3D
var _shell_scene: PackedScene


func _ready() -> void:
	_bottom = -size.y * 0.2
	var shell := MeshInstance3D.new()
	shell.name = "TankShell"
	shell.mesh = _tank_mesh()
	var paint := _mat(Color(0.52, 0.1, 0.11), 0.36, false)
	paint.metallic = 0.15
	preload("res://scripts/model/wear.gd").apply(paint, "paint")
	shell.material_override = paint
	add_child(shell)

	var cap := MeshInstance3D.new()
	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = size.x * 0.16
	cap_mesh.bottom_radius = size.x * 0.16
	cap_mesh.height = 0.05
	cap.mesh = cap_mesh
	cap.material_override = _mat(Color(0.24, 0.25, 0.27), 0.35, false)
	cap.position = Vector3(0.0, size.y * 0.42, size.z * 0.06)
	add_child(cap)
	cap.name = "FillerCap"
	for i in 6:
		var bolt := MeshInstance3D.new()
		bolt.name = "CapBolt%d" % i
		var bolt_mesh := CylinderMesh.new()
		bolt_mesh.top_radius = 0.018
		bolt_mesh.bottom_radius = 0.018
		bolt_mesh.height = 0.012
		bolt_mesh.radial_segments = 8
		bolt.mesh = bolt_mesh
		bolt.material_override = _mat(Color(0.65, 0.65, 0.67), 0.4, false)
		var a := TAU * i / 6.0
		bolt.position = cap.position + Vector3(cos(a) * size.x * 0.12, 0.032, sin(a) * size.x * 0.12)
		add_child(bolt)
	var outlet := MeshInstance3D.new()
	outlet.name = "TankOutlet"
	var fitting := CylinderMesh.new()
	fitting.top_radius = 0.095
	fitting.bottom_radius = 0.065
	fitting.height = 0.14
	outlet.mesh = fitting
	outlet.material_override = _mat(Color(0.36, 0.37, 0.39), 0.4, false)
	outlet.position = Vector3(0, -size.y * 0.46, -size.z * 0.12)
	add_child(outlet)

	var gauge := MeshInstance3D.new()
	var gauge_mesh := CylinderMesh.new()
	gauge_mesh.top_radius = 0.035
	gauge_mesh.bottom_radius = 0.035
	gauge_mesh.height = size.y * 0.3
	gauge.mesh = gauge_mesh
	gauge.material_override = _mat(Color(0.09, 0.1, 0.11), 0.5, false)
	gauge.position = Vector3(-size.x * 0.45, -size.y * 0.05, -size.z * 0.2)
	add_child(gauge)
	_gauge = gauge
	_gauge_x = -size.x * 0.45
	_level_mesh = CylinderMesh.new()
	_level_mesh.top_radius = 0.02
	_level_mesh.bottom_radius = 0.02
	_level = MeshInstance3D.new()
	_level.mesh = _level_mesh
	_level_material = _mat(Color(0.2, 0.4, 0.9), 0.3, false)
	_level.material_override = _level_material
	add_child(_level)


# The replacement contains the shell only. Filler, outlet and fuel gauge remain
# on their existing anchors. Passing null restores the procedural shell.
func set_shell_scene(scene: PackedScene) -> bool:
	if scene == _shell_scene and (scene == null or is_instance_valid(_authored_shell)):
		return scene != null
	if is_instance_valid(_authored_shell):
		# Detach immediately, but let the renderer finish the current frame
		# before releasing the imported surface materials.
		remove_child(_authored_shell)
		_authored_shell.queue_free()
	_authored_shell = null
	_shell_scene = null
	var shell := get_node_or_null("TankShell") as Node3D
	if shell == null:
		return false
	shell.visible = true
	if scene == null:
		return false
	var instance := scene.instantiate()
	if not instance is Node3D:
		instance.free()
		push_warning("Tank shell scene must have a Node3D root")
		return false
	_authored_shell = instance as Node3D
	_authored_shell.name = "AuthoredTankShell"
	add_child(_authored_shell)
	_shell_scene = scene
	shell.visible = false
	return true


func _tank_mesh() -> ArrayMesh:
	var sections := [Vector3(-0.5, 0.12, 0.38), Vector3(-0.38, 0.65, 0.72), Vector3(-0.12, 0.95, 0.92), Vector3(0.12, 1.0, 0.85), Vector3(0.34, 0.72, 0.68), Vector3(0.5, 0.16, 0.35)]
	var rings: Array[PackedVector3Array] = []
	for section in sections:
		var ring := PackedVector3Array()
		for vertex in 16:
			var angle := TAU * vertex / 16.0
			ring.append(Vector3(cos(angle) * size.x * 0.5 * section.y, sin(angle) * size.y * 0.5 * section.z, section.x * size.z))
		rings.append(ring)
	return _loft(rings)


func _loft(rings: Array[PackedVector3Array]) -> ArrayMesh:
	var sides := rings[0].size()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for section_index in rings.size() - 1:
		for vertex in sides:
			var next := (vertex + 1) % sides
			for point in [rings[section_index][vertex], rings[section_index + 1][vertex], rings[section_index][next], rings[section_index][next], rings[section_index + 1][vertex], rings[section_index + 1][next]]:
				surface.add_vertex(point)
	var rear := Vector3.ZERO
	var front := Vector3.ZERO
	for vertex in sides:
		rear += rings[0][vertex] / sides
		front += rings[-1][vertex] / sides
	for vertex in sides:
		var next := (vertex + 1) % sides
		for point in [rear, rings[0][vertex], rings[0][next], front, rings[-1][next], rings[-1][vertex]]:
			surface.add_vertex(point)
	surface.generate_normals()
	return surface.commit()


# ZX-25R tank: flat topped hump, knee recess behind, arched underneath over the air cleaner and ECU, pump in its floor.
# keep_out is their box in the tank's parent space; empty restores the plain tank. Call after place(). Proportions are
# read off photos and the OEM Fuel Tank diagram (docs/fuel_system_references.md), not measured.
func fit_zx25r(keep_out: AABB, reference_profile := false) -> void:
	var shell := get_node("TankShell") as MeshInstance3D
	var outlet := get_node("TankOutlet") as Node3D
	if is_instance_valid(_pump):
		_pump.free()
	_underside = []
	var cap_y := size.y * 0.42
	var cap_z := size.z * 0.06
	var cap_ring := 9
	if keep_out.size == Vector3.ZERO:
		shell.mesh = _tank_mesh()
		outlet.visible = true
		outlet.position = Vector3(0, -size.y * 0.46, -size.z * 0.12)
		_gauge_x = -size.x * 0.45
		_gauge_scale = 1.0
		_bottom = -size.y * 0.2
	else:
		var k := _size_factor
		var box := AABB((keep_out.position - position) / k, keep_out.size / k)
		# z, half width, top, bottom, all as shares of the tank's size, rear to front
		var sections := [[-0.5, 0.30, 0.08, -0.32], [-0.36, 0.62, 0.24, -0.46], [-0.17, 0.64, 0.40, -0.46], [0.06, 0.95, 0.52, -0.42], [0.28, 1.0, 0.46, -0.30], [0.5, 0.45, 0.18, -0.10]]
		if reference_profile:
			# Crown heights are read from the 2020 KRT side profile. Shoulder widths
			# are estimates. The lower shell and fuel hardware still clear the intake.
			var crown_mm := [785.0, 879.0, 976.0, 966.0, 929.0, 865.0]
			var width := [0.73, 0.93, 1.21, 1.37, 1.18, 0.57]
			for i in sections.size():
				sections[i][1] = width[i]
				sections[i][2] = (Ground.Y + crown_mm[i] * Units.MM_TO_SCENE - position.y) / (k * size.y)
			cap_ring = 6
			cap_z = size.z * sections[2][0]
		var rings: Array[PackedVector3Array] = []
		var smooth: Array = [] # three rings a bay, curved through the sections
		for i in sections.size() - 1:
			for j in 3:
				var row: Array = []
				for c in 4:
					row.append(cubic_interpolate(sections[i][c], sections[i + 1][c], sections[maxi(i - 1, 0)][c], sections[mini(i + 2, sections.size() - 1)][c], j / 3.0))
				smooth.append(row)
		smooth.append(sections[-1])
		sections = smooth
		for i in sections.size():
			var s: Array = sections[i]
			var z: float = s[0] * size.z
			var bottom: float = s[3] * size.y
			# a section also clears what lies under the next half bay either side, since the skin is straight between them
			var back: float = (sections[maxi(i - 1, 0)][0] * size.z + z) * 0.5
			var front: float = (sections[mini(i + 1, sections.size() - 1)][0] * size.z + z) * 0.5
			if front >= box.position.z - 0.25 and back <= box.end.z + 0.25:
				bottom = maxf(bottom, box.end.y + 0.36) # room for the pump flange and nipple
			var top: float = maxf(s[2] * size.y, bottom + 0.3)
			_underside.append([z, bottom])
			var ring := PackedVector3Array()
			for vertex in 24:
				var a := TAU * vertex / 24.0
				ring.append(Vector3(signf(cos(a)) * pow(absf(cos(a)), 0.7) * size.x * 0.5 * s[1],
					(top + bottom) * 0.5 + signf(sin(a)) * pow(absf(sin(a)), 0.7) * (top - bottom) * 0.5, z))
			rings.append(ring)
		shell.mesh = _loft(rings)
		cap_y = maxf(sections[cap_ring][2] * size.y, _underside[cap_ring][1] + 0.3) + 0.01
		outlet.visible = false
		_gauge_x = -size.x * 0.33 # against the knee recess, where the tank is shallow
		_gauge_scale = 0.5
		_build_pump()
		outlet.position = _pump.position + Vector3(0, 0.3, 0) # unused here: parked inside the tank
		_bottom = _underside[6][1] + 0.05 # the gauge stays above the raised floor
	_gauge.scale.y = _gauge_scale
	_gauge.position = Vector3(_gauge_x, _bottom + size.y * 0.15 * _gauge_scale, -size.z * 0.2)
	_move_cap(Vector3(0, cap_y, cap_z), 1.0, 0.0)


# The filler cap with its bolts.
func _move_cap(to: Vector3, across: float, tilt: float) -> void:
	var turn := Basis(Vector3.RIGHT, tilt)
	for i in 6:
		var bolt := get_node("CapBolt%d" % i) as Node3D
		var a := TAU * i / 6.0
		bolt.transform = Transform3D(turn, to + turn * Vector3(cos(a) * size.x * 0.12, 0.032, sin(a) * size.x * 0.12))
	(get_node("FillerCap") as Node3D).transform = Transform3D(turn * Basis.from_scale(Vector3(across, 1.0, across)), to)


# The R1M's traced shell. pivot: the swingarm pivot in the tank's parent space. Call after fit_zx25r().
func fit_r1m(pivot: Vector3) -> void:
	var from := (pivot - position) / _size_factor
	var mm := Units.MM_TO_SCENE / _size_factor
	var rings: Array[PackedVector3Array] = []
	_underside = []
	for i in R1M.size() - 1:
		for j in 3 if i < R1M.size() - 2 else 4:
			var s: Array = []
			for c in 4:
				s.append(cubic_interpolate(R1M[i][c], R1M[i + 1][c], R1M[maxi(i - 1, 0)][c], R1M[mini(i + 2, R1M.size() - 1)][c], j / 3.0) * mm)
			var ring := PackedVector3Array()
			var waist := lerpf(s[3], s[2], 0.4) # widest below the middle: the knees grip under a rounded shoulder
			for vertex in 32:
				var a := TAU * vertex / 32.0
				var up := sin(a)
				ring.append(from + Vector3(signf(cos(a)) * pow(absf(cos(a)), 0.75) * s[1],
					waist + (pow(up, 0.85) * (s[2] - waist) if up > 0.0 else -pow(-up, 0.6) * (waist - s[3])), s[0]))
			rings.append(ring)
			_underside.append([from.z + s[0], from.y + s[3]])
	(get_node("TankShell") as MeshInstance3D).mesh = _loft(rings)
	_move_cap(Vector3(0, from.y + 557.0 * mm, from.z + R1M_CAP[0] * mm), R1M_CAP[1] * mm / (size.x * 0.16), atan(0.136)) # the slope of R1M's top there
	if is_instance_valid(_pump):
		_pump.position = Vector3(0, _underside[15][1], _underside[15][0])
	# the sight gauge stands on the right flank
	_gauge_x = -R1M[4][1] * mm
	_bottom = from.y + 420.0 * mm
	_gauge.position = Vector3(_gauge_x, _bottom + size.y * 0.15 * _gauge_scale, from.z + R1M[4][0] * mm)


# The pump module's flange bolted into the floor at the rear, with the hose nipple under it.
func _build_pump() -> void:
	_pump = Node3D.new()
	_pump.name = "FuelPump"
	_pump.position = Vector3(0, _underside[6][1], _underside[6][0])
	add_child(_pump)
	var metal := _mat(Color(0.62, 0.63, 0.66), 0.35, false)
	var parts := [["Flange", size.x * 0.17, 0.05, Vector3(0, -0.02, 0)], ["Motor", 0.19, 0.55, Vector3(0, 0.29, 0)], ["Nipple", 0.045, 0.14, Vector3(0, -0.11, 0.1)]]
	for i in 6:
		parts.append(["Bolt%d" % i, 0.025, 0.03, Vector3(cos(TAU * i / 6.0) * size.x * 0.14, -0.055, sin(TAU * i / 6.0) * size.x * 0.14)])
	for p in parts:
		var mesh := CylinderMesh.new()
		mesh.top_radius = p[1]
		mesh.bottom_radius = p[1]
		mesh.height = p[2]
		var part := MeshInstance3D.new()
		part.name = p[0]
		part.mesh = mesh
		if p[0] == "Flange": # a flat disc: the clip check would read a CylinderMesh as a ball of its radius
			var disc := ArrayMesh.new()
			disc.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.get_mesh_arrays())
			part.mesh = disc
		part.material_override = metal
		part.position = p[3]
		_pump.add_child(part)


# Where the feed hose starts: the pump's nipple, or the plain tank's outlet.
func feed_position() -> Vector3:
	if not is_instance_valid(_pump):
		return outlet_position()
	return position + (_pump.position + Vector3(0, -0.18, 0.1)) * _size_factor


# Puts the tank over centre_z with its underside at bottom_y.
func set_capacity(litres: float) -> void:
	_size_factor = pow(maxf(litres, 0.1) / 12.0, 1.0 / 3.0)
	scale = Vector3.ONE * _size_factor


func place(bottom_y: float, centre_z: float, back_mm := 0.0) -> void:
	position = Vector3(0.0, bottom_y + size.y * 0.46 * _size_factor, minf(centre_z, 0.0) - back_mm * Units.MM_TO_SCENE) # never ahead of the crank: the steering head is there


func outlet_position() -> Vector3:
	return position + Vector3(0.0, (-size.y * 0.46 - 0.07) * _size_factor, -size.z * 0.12 * _size_factor)

# fraction: 0 to 1 of the tank full. colour: fuel colour, petrol blue or E85 green.

func update(fraction: float, colour: Color) -> void:
	var h := maxf(clampf(fraction, 0.0, 1.0), 0.001) * size.y * 0.3 * _gauge_scale
	_level_mesh.height = h
	_level.position = Vector3(_gauge_x - 0.025, _bottom + h * 0.5, _gauge.position.z)
	_level_material.albedo_color = Color(0.45, 0.38, 0.22).lerp(colour, 0.15)


static func _mat(c: Color, rough: float, transparent: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if transparent:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m
