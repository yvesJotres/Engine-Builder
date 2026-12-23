class_name Exhaust
extends Node3D

# Draws an ExhaustLayout: header pipes, collector, catalytic converter, mid pipe, muffler and tailpipe.

const SEGMENTS := 20 # sides around each tube
const WALL := 0.012
const SOOT := Color(0.015, 0.015, 0.017) # the inside of an exhaust is black; without it a bore reads as a face # scene units, 1.2 mm: the wall of the steel tube, so an open pipe end shows a rim and a bore
# What each part is made of, for the heat glow: the header and collector are plain steel, the catalyst and canister are
# stainless, the chrome tail trim needs more heat before it shows anything. ExhaustHeat has the thresholds.
const PART_MATERIAL := {"primary": "steel", "secondary": "steel", "collector": "steel", "catalyst": "stainless",
	"mid": "steel", "muffler": "stainless", "tail": "chrome"}
# How much of the port gas temperature survives to each part: the gas cools as it goes down the system.
const HEAT_ALONG := {"primary": 1.0, "secondary": 1.0, "collector": 0.92, "catalyst": 0.8, "mid": 0.72,
	"muffler": 0.55, "tail": 0.45}
const GLOW_BOOST := 2.5 # emission multiplier on top of the colour, for a glow that reads at camera distance

var _heat: Array[ExhaustHeat] = [] # one wall temperature per drawn part
var _heat_mats: Array[StandardMaterial3D] = [] # that part's own material, so each pipe glows on its own
var _heat_parts: Array[String] = []


func build(layout: ExhaustLayout, muffler_scene: PackedScene = null) -> void:
	for c in get_children():
		c.queue_free()
	_heat.clear()
	_heat_mats.clear()
	_heat_parts.clear()
	var header := _metal(Materials.colour_of("header"), 0.4, 0.3)
	var cat := _metal(Materials.colour_of("catalyst"), 0.6, 0.2)
	var muffler := _metal(Materials.colour_of("canister"), 0.4, 0.3)
	var chrome := _metal(Materials.colour_of("chrome"), 0.25, 0.4)
	var clamp_mat := _metal(Materials.colour_of("clamp"), 0.45, 0.3)
	if layout.black:
		header = _metal(Materials.colour_of("black"), 0.5, 0.2)
		muffler = header
		chrome = header
		clamp_mat = header
	elif not layout.cover_pipes.is_empty():
		# bare stainless, straw-coloured by the heat, as in the photos of the real system
		header = _metal(Color(0.68, 0.59, 0.48), 0.35, 0.5)
		cat = _metal(Color(0.60, 0.53, 0.45), 0.4, 0.5)
		muffler = _metal(Color(0.47, 0.43, 0.39), 0.5, 0.4)
	var outlet_rings := {}
	var low_chamber := false
	var welded := false
	if layout.balance_pipe.size() >= 2:
		# The physical crossover is shown between runners. The gas solver
		# currently supports merges only, so it has no cross-flow junction.
		var balance := MeshInstance3D.new()
		balance.name = "HeaderBalancePipe"
		var sizes := PackedFloat32Array()
		sizes.resize(layout.balance_pipe.size())
		sizes.fill(layout.pipes[0].radii[0] * 0.55)
		balance.mesh = _tube(layout.balance_pipe, sizes, false, WALL)
		balance.material_override = header
		add_child(balance)
	for pipe in layout.pipes:
		var mat: Material = header
		match pipe.kind:
			"catalyst":
				mat = muffler if pipe.style == "in_can" else cat
			"muffler":
				mat = muffler
			"tail":
				mat = chrome
		# each part gets its own copy of the metal, because the glow is per part: a header at 700 C and a tail at 300 C
		# cannot share one material
		if mat is StandardMaterial3D:
			mat = (mat as StandardMaterial3D).duplicate()
		_heat.append(ExhaustHeat.new(PART_MATERIAL.get(pipe.kind, "steel")))
		_heat_mats.append(mat)
		_heat_parts.append(pipe.kind)
		if pipe.socket_radius > 0.0:
			welded = true
			_add_pipe_mesh(pipe, _pressed_collector(pipe, false), mat)
			_add_pipe_mesh(pipe, _pressed_collector(pipe, true), _bore_material(), "_Bore")
			var out_axis := pipe.pts[0].direction_to(pipe.pts[-1])
			_weld(pipe.pts[-1], pipe.radii[-1], clamp_mat, "CollectorWeld", out_axis)
			for index in pipe.feeders:
				_weld(layout.pipes[index].pts[-1], pipe.socket_radius, clamp_mat, "SocketWeld%d" % index, out_axis)
			continue
		if not pipe.box.is_empty():
			_add_pipe_mesh(pipe, _box_shell(pipe, 0.0, 0.0, 1.0, pipe == layout.pipes[-2]), mat)
			for i in range(1, pipe.pts.size() - 1):
				_box_seam(pipe, i, clamp_mat)
			continue
		var used_asset := false
		if pipe.kind == "muffler" and pipe.oval == 1.0 and muffler_scene != null:
			var authored := muffler_scene.instantiate()
			if authored is Node3D:
				authored.name = "AuthoredMuffler"
				authored.position = pipe.pts[0]
				authored.quaternion = Quaternion(Vector3.UP, (pipe.pts[-1] - pipe.pts[0]).normalized())
				add_child(authored)
				used_asset = true
			else:
				authored.free()
				push_warning("Muffler scene must have a Node3D root")
		if not used_asset:
			var shell := _tube(pipe.pts, pipe.outer_radii(), pipe.kind == "muffler", WALL, false, pipe.oval)
			_add_pipe_mesh(pipe, shell, mat)
			if pipe.kind in ["primary", "secondary", "collector", "chamber", "catalyst"]:
				# The first rings of the shell are the actual outer wall vertices.
				var skin: PackedVector3Array = shell.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				var end := pipe.pts.size() * SEGMENTS
				outlet_rings[pipe] = skin.slice(end - SEGMENTS, end)
				for index in pipe.feeders:
					var inlet: ExhaustLayout.Pipe = layout.pipes[index]
					if outlet_rings.has(inlet) and inlet.pts[-1].is_equal_approx(pipe.pts[0]):
						_join_rims(inlet, pipe, outlet_rings[inlet], skin.slice(0, SEGMENTS), mat)
			if WALL > 0.0:
				# the bore as its own unshaded mesh: vertex colours still catch the sun in a bright scene, and a bore
				# that lights up reads as a plate across the pipe
				_add_pipe_mesh(pipe, _tube(pipe.pts, pipe.outer_radii(), false, WALL, true, pipe.oval), _bore_material(), "_Bore")
		if pipe.oval != 1.0:
			low_chamber = true
			if layout.pipes[pipe.feeders[0]].kind == "catalyst":
				_weld(pipe.pts[0], pipe.radii[0], clamp_mat, "ChamberWeld")
			# Welded underbody shell, with a split seam around its waist.
			var seam := MeshInstance3D.new()
			seam.name = "ChamberSeam"
			var centre := pipe.pts[0].lerp(pipe.pts[-1], 0.5)
			var ring := TorusMesh.new()
			ring.inner_radius = pipe.outer_radii()[2] - 0.012
			ring.outer_radius = pipe.outer_radii()[2] + 0.024
			ring.rings = SEGMENTS
			ring.ring_segments = 6
			seam.mesh = ring
			seam.position = centre
			seam.rotation.x = PI * 0.5
			seam.scale = Vector3(pipe.oval, 1.0, 1.0 / pipe.oval)
			seam.material_override = mat
			add_child(seam)
			continue
		if pipe.kind == "tail" and low_chamber:
			# The short outlet carries a second concentric lip over the core.
			var lip := MeshInstance3D.new()
			lip.name = "OutletShroud"
			var end := pipe.pts[-1]
			var axis := pipe.pts[-2].direction_to(end)
			var r := pipe.radii[-1]
			lip.mesh = _tube(PackedVector3Array([end - axis * 0.42, end - axis * 0.32, end, end + axis * 0.035]),
				PackedFloat32Array([r, r * 1.32, r * 1.34, r * 1.27]), false, WALL * 1.6)
			lip.material_override = chrome
			add_child(lip)
		# the hardware the assembly is bolted together with
		if pipe.cyl >= 0 and pipe.kind in ["primary", "chamber"] and pipe.pts.size() >= 2:
			var out_dir: Vector3 = (pipe.pts[1] - pipe.pts[0]).normalized()
			_flange(pipe.pts[0], out_dir, pipe.radii[0], "Flange_%d" % (pipe.cyl + 1), header, clamp_mat)
		if pipe.kind in ["collector", "muffler"] and pipe.pts.size() >= 2:
			var joint_axis: Vector3 = (pipe.pts[1] - pipe.pts[0]).normalized()
			var joint_tangent := joint_axis.cross(Vector3.UP).normalized()
			if joint_tangent.length() < 0.1:
				joint_tangent = joint_axis.cross(Vector3.RIGHT).normalized()
			for s in 2:
				var joint_side := 1.0 if s == 0 else -1.0
				_spring(pipe.pts[0] + joint_tangent * joint_side * pipe.radii[0] * 1.3, joint_axis,
					pipe.radii[0] * 0.22, "%sSpring%d" % [pipe.kind.capitalize(), s], clamp_mat)
		# band clamps where one part meets the next, and two straps round the canister
		if pipe.kind in ["catalyst", "mid", "muffler"] and not (welded and pipe.kind == "catalyst"):
			_clamp(pipe.pts[0], pipe.pts[1], pipe.radii[0], clamp_mat, 0.1,
				"%sClamp" % str(pipe.kind).capitalize())
		if pipe.kind == "muffler" and pipe.style not in ExhaustLayout.CANLESS:
			var axis: Vector3 = (pipe.pts[-1] - pipe.pts[0]).normalized()
			if layout.black: # the Sportster's cans hang from behind; what shows is a plain tube with a closed end
				_disc(pipe.pts[-1] - axis * 0.01, -axis, pipe.outer_radii()[-1], layout.pipes[-1].radii[0], muffler, "MufflerEndPlate")
				continue
			var straps := [0.3, 0.72]
			for i in straps.size():
				var s: float = straps[i]
				_clamp(pipe.pts[0].lerp(pipe.pts[-1], s), pipe.pts[0].lerp(pipe.pts[-1], s) + axis, pipe.outer_radii()[2] * 1.04,
					clamp_mat, 0.14, "MufflerStrap%d" % i)
			# the hanger: a stay from the top of the canister up to a bracket on the frame, with a rubber bobbin so the
			# exhaust can move without cracking. The anchor is ESTIMATE - inboard and above the canister, where a
			# subframe rail runs; the exhaust node has no reference to the frame to hang it off properly.
			# the canister climbs, so the radius at the hanger's station is interpolated, not taken from one end
			# the canister path is what the strap has to sit on, so the station is taken on the path itself, not on the
			# straight line between its ends
			var station := 0.55
			var seg := mini(int(station * float(pipe.pts.size() - 1)), pipe.pts.size() - 1)
			var local_r: float = pipe.outer_radii()[mini(seg, pipe.radii.size() - 1)]
			var middle: Vector3 = pipe.pts[seg]
			var top: Vector3 = middle + Vector3(0.0, local_r, 0.0)
			var upward := Vector3(0.0, 0.45, 0.0)
			var hanger := Node3D.new()
			hanger.name = "MufflerHanger"
			hanger.position = top
			add_child(hanger)
			var stay := MeshInstance3D.new()
			stay.name = "Stay"
			var rod := CylinderMesh.new()
			rod.top_radius = 0.035
			rod.bottom_radius = 0.035
			rod.height = upward.length()
			rod.radial_segments = 8
			stay.mesh = rod
			stay.material_override = clamp_mat
			stay.position = upward * 0.5
			stay.quaternion = Quaternion(Vector3.UP, upward.normalized())
			hanger.add_child(stay)
			var bobbin := MeshInstance3D.new()
			bobbin.name = "Bobbin"
			var rubber := CylinderMesh.new()
			rubber.top_radius = 0.075
			rubber.bottom_radius = 0.075
			rubber.height = 0.10
			rubber.radial_segments = 12
			bobbin.mesh = rubber
			bobbin.material_override = _metal(Color(0.12, 0.12, 0.13), 0.9, 0.0)
			bobbin.position = upward
			bobbin.quaternion = Quaternion(Vector3.UP, upward.normalized())
			hanger.add_child(bobbin)

	# the lambda sensor: a boss welded into the collector with the sensor threaded into it and a wire leaving along the
	# pipe. The physics already reads lambda; this is the part that measures it.
	for pipe in layout.pipes:
		if pipe.kind == "collector" and pipe.pts.size() >= 2:
			var n_axis: Vector3 = (pipe.pts[1] - pipe.pts[0]).normalized()
			var n_out := n_axis.cross(Vector3.RIGHT).normalized()
			if n_out.length() < 0.1:
				n_out = n_axis.cross(Vector3.UP).normalized()
			var boss := Node3D.new()
			boss.name = "LambdaBoss"
			if welded:
				n_out = Vector3.LEFT
			var station := pipe.pts[0].lerp(pipe.pts[1], 0.55) if welded else pipe.pts[1]
			boss.position = station + n_out * pipe.radii[1] * 0.9
			boss.quaternion = Quaternion(Vector3.UP, n_out)
			add_child(boss)
			var collar := MeshInstance3D.new()
			collar.name = "Collar"
			var collar_mesh := CylinderMesh.new()
			collar_mesh.top_radius = 0.07
			collar_mesh.bottom_radius = 0.07
			collar_mesh.height = 0.12
			collar_mesh.radial_segments = 6
			collar.mesh = collar_mesh
			collar.material_override = clamp_mat
			boss.add_child(collar)
			var sensor := MeshInstance3D.new()
			sensor.name = "Sensor"
			var sensor_mesh := CylinderMesh.new()
			sensor_mesh.top_radius = 0.045
			sensor_mesh.bottom_radius = 0.045
			sensor_mesh.height = 0.30
			sensor_mesh.radial_segments = 10
			sensor.mesh = sensor_mesh
			sensor.material_override = cat
			sensor.position = Vector3(0.0, 0.16, 0.0)
			boss.add_child(sensor)
			var wire := MeshInstance3D.new()
			wire.name = "Wire"
			wire.mesh = _tube(PackedVector3Array([
				boss.position + n_out * 0.30,
				boss.position + n_out * 0.36 + n_axis * 0.25,
				boss.position + n_out * 0.20 + n_axis * 0.55]), PackedFloat32Array([0.014, 0.014, 0.014]), false)
			wire.material_override = clamp_mat
			add_child(wire)
			break

	# a muffler is a chambered can, not a straight-through tube, and a catalyst is packed with matrix: both stop the eye
	# at a dark surface instead of letting it run out of the far end of the exhaust
	for pipe in layout.pipes:
		if pipe.kind == "muffler" and pipe.style not in ExhaustLayout.CANLESS and pipe.pts.size() >= 2 and pipe.box.is_empty():
			var baffle_at: Vector3 = pipe.pts[0].lerp(pipe.pts[-1], 0.45)
			var baffle_axis: Vector3 = (pipe.pts[-1] - pipe.pts[0]).normalized()
			_disc(baffle_at, baffle_axis, pipe.outer_radii()[2] * 0.94 / pipe.oval, 0.10, _metal(SOOT, 0.9, 0.0), "MufflerBaffle")
			# the perforated core the outlet feeds into: without it the eye runs the length of the canister and out of
			# the far end of the exhaust, so the bore shows the sky instead of a dark cavity
			var core_end: Vector3 = pipe.pts[-1]
			var core_back: Vector3 = core_end - baffle_axis * minf(1.4, pipe.pts[0].distance_to(core_end) * 0.7)
			var core := MeshInstance3D.new()
			core.name = "MufflerCore"
			core.mesh = _tube(PackedVector3Array([core_back, core_end]), PackedFloat32Array([0.26, 0.26]), false, WALL)
			core.material_override = _metal(SOOT, 0.95, 0.0)
			add_child(core)
		if pipe.kind == "catalyst" and pipe.style != "in_can" and pipe.pts.size() >= 2:
			var matrix_at: Vector3 = pipe.pts[0].lerp(pipe.pts[-1], 0.5)
			var matrix_axis: Vector3 = (pipe.pts[-1] - pipe.pts[0]).normalized()
			_disc(matrix_at, matrix_axis, pipe.radii[1] * 0.97, 0.0, _metal(SOOT, 0.95, 0.0), "CatalystMatrix")

	# the catalyst gets a shield, as every real one does
	for pipe in layout.pipes:
		if pipe.kind == "catalyst" and pipe.style != "in_can" and pipe.pts.size() >= 2 and layout.cover_pipes.is_empty():
			# the shield covers the whole body, so it is swept from the first point to the last, not along one segment
			_shield(PackedVector3Array([pipe.pts[0], pipe.pts[-1]]), pipe.radii[0], 0.06, muffler, "CatalystShield")
			break
	if not layout.cover_pipes.is_empty():
		_add_box_fittings(layout, clamp_mat)


# Feeds the heat glow from the simulation's exhaust temperature, once per frame. Only a wall past its material's
# threshold glows, and it takes seconds of hot running to get there: a cold pipe draws nothing.
func update_heat(gas_c: float, delta: float) -> void:
	for i in _heat.size():
		var along: float = HEAT_ALONG.get(_heat_parts[i], 1.0)
		_heat[i].step(gas_c * along, delta)
		var g: Dictionary = _heat[i].glow()
		var strength := float(g.strength)
		var mat := _heat_mats[i]
		if mat == null:
			continue
		mat.emission_enabled = strength > 0.0
		if strength > 0.0:
			mat.emission = g.colour
			mat.emission_energy_multiplier = 1.0 + GLOW_BOOST * pow(strength, 1.6)


# What a test (or a HUD) can ask: the wall temperature of part i, and whether it is glowing.
func part_wall_c(i: int) -> float:
	return _heat[i].wall_c if i >= 0 and i < _heat.size() else 0.0


func part_glow(i: int) -> float:
	return float(_heat[i].glow().strength) if i >= 0 and i < _heat.size() else 0.0


func part_count() -> int:
	return _heat.size()


func _weld(at: Vector3, radius: float, steel: Material, label: String, axis := Vector3.FORWARD) -> void:
	var bead := TorusMesh.new()
	bead.inner_radius = radius - WALL * 0.65
	bead.outer_radius = radius + WALL * 1.25
	bead.rings = SEGMENTS * 2
	bead.ring_segments = 8
	var seam := MeshInstance3D.new()
	seam.name = label
	seam.mesh = bead
	seam.material_override = steel
	seam.position = at
	seam.quaternion = Quaternion(Vector3.UP, axis)
	add_child(seam)


# The skin of a box silencer, or of a plate standing off it: from_turn..to_turn is the part of the way round it covers, 0 at the
# left side and counted over the top. taper shrinks that part to a point at the front end.
static func _box_shell(pipe: ExhaustLayout.Pipe, off: float, from_turn := 0.0, to_turn := 1.0, capped := false, taper := false) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 96
	var previous := PackedVector3Array()
	for i in pipe.pts.size():
		var outline := ExhaustLayout.box_ring(pipe.box[i] + Vector2(off, off), steps)
		var grow := smoothstep(0.0, 1.0, minf(1.0, float(i) / 3.0)) if taper else 1.0
		var mid := (from_turn + to_turn) * 0.5
		var ring := PackedVector3Array()
		for k in steps + 1:
			var at := (mid + (lerpf(from_turn, to_turn, float(k) / steps) - mid) * grow) * steps
			var a := outline[posmod(floori(at), steps)]
			var b := outline[posmod(floori(at) + 1, steps)]
			var q := a.lerp(b, at - floorf(at))
			ring.append(pipe.pts[i] + Vector3(q.x, q.y, 0.0))
		if i > 0:
			for k in steps:
				for v in [previous[k], previous[k + 1], ring[k], ring[k], previous[k + 1], ring[k + 1]]:
					surface.add_vertex(v)
		previous = ring
	if capped:
		for k in steps:
			for v in [previous[k], previous[k + 1], pipe.pts[-1]]:
				surface.add_vertex(v)
	surface.index()
	surface.generate_normals()
	return surface.commit()


func _box_seam(pipe: ExhaustLayout.Pipe, index: int, steel: Material) -> void:
	var path := PackedVector3Array()
	for q in ExhaustLayout.box_ring(pipe.box[index]):
		path.append(pipe.pts[index] + Vector3(q.x, q.y, 0.0))
	path.append(path[0])
	_add_tube(path, 0.022, steel, "BoxSeam_%s%d" % [pipe.name.replace(" ", ""), index])


func _add_tube(path: PackedVector3Array, radius: float, mat: Material, label: String) -> void:
	var sizes := PackedFloat32Array()
	sizes.resize(path.size())
	sizes.fill(radius)
	_add_mesh(_tube(path, sizes, false), mat, label)


func _add_mesh(mesh: Mesh, mat: Material, label: String, at := Vector3.ZERO, up := Vector3.UP) -> void:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = mat
	node.position = at
	node.quaternion = Quaternion(Vector3.UP, up)
	add_child(node)


static func _drum(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 24
	return mesh


# What a stock Panigale V4 hangs on its box silencer: the polished shield down the right side, the slotted cover over the rear
# headers, the mesh in the outlet, and the exhaust valve's pulley with two cables to its motor. Placed by eye from photos.
func _add_box_fittings(layout: ExhaustLayout, steel: Material) -> void:
	var fore: ExhaustLayout.Pipe = layout.pipes[-3]
	var body: ExhaustLayout.Pipe = layout.pipes[-2]
	var tail: ExhaustLayout.Pipe = layout.pipes[-1]
	var plastic := _metal(Materials.colour_of("black"), 0.7, 0.0)
	var polished := _metal(Color(0.86, 0.86, 0.88), 0.35, 0.4)
	polished.cull_mode = BaseMaterial3D.CULL_DISABLED
	# one sheet over both lengths of the shell, from the bottom edge up the right side
	var skin := ExhaustLayout.Pipe.new()
	for i in range(1, fore.pts.size()):
		skin.pts.append(fore.pts[i])
		skin.box.append(fore.box[i])
	skin.pts.append_array(body.pts.slice(1))
	skin.box.append_array(body.box.slice(1))
	_add_mesh(_box_shell(skin, 0.045, 0.475, 0.74, false, true), polished, "SilencerShield")

	var flow := tail.pts[0].direction_to(tail.pts[-1])
	var across := flow.cross(Vector3.UP).normalized()
	var r := tail.radii[-1] - WALL
	for k in range(-3, 4):
		var off := k * r * 0.25
		var half := sqrt(r * r - off * off)
		for way in [[across, Vector3.UP], [Vector3.UP, across]]:
			var c: Vector3 = tail.pts[-1] - flow * 0.04 + (way[1] as Vector3) * off
			_add_tube(PackedVector3Array([c - way[0] * half, c + way[0] * half]), 0.012, steel,
					"OutletMesh%s%d" % ["H" if way[0] == across else "V", k + 3])

	for index in layout.cover_pipes:
		_add_mesh(_slotted_cover(layout.pipes[index]), plastic, "HeaderCover%d" % layout.pipes[index].cyl)

	var hub := Vector3(-fore.box[3].x - 0.08, fore.pts[3].y + fore.box[3].y * 0.45, fore.pts[3].z)
	_add_mesh(_drum(0.07, 0.24), steel, "ValveShaft", hub, Vector3.LEFT)
	_add_mesh(_drum(0.16, 0.05), steel, "ValvePulley", hub + Vector3.LEFT * 0.09, Vector3.LEFT)
	_add_mesh(_drum(0.19, 0.012), steel, "ValvePulleyRim", hub + Vector3.LEFT * 0.12, Vector3.LEFT)
	var motor := layout.valve_servo
	var case := BoxMesh.new()
	case.size = Vector3(0.34, 0.20, 0.26)
	_add_mesh(case, plastic, "ValveMotor", motor)
	var housing := ArrayMesh.new() # flat ends: ClipCheck would read the short drum as a longer capsule
	housing.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _drum(0.10, 0.16).get_mesh_arrays())
	_add_mesh(housing, plastic, "ValveMotorHousing", motor + Vector3(0.08, 0.16, 0.0))
	_add_mesh(_drum(0.08, 0.04), steel, "ValveMotorPulley", motor + Vector3(-0.10, 0.12, 0.0))
	var stay := BoxMesh.new()
	stay.size = Vector3(0.05, motor.y - (fore.pts[-1].y + fore.box[-1].y), 0.18)
	_add_mesh(stay, steel, "ValveMotorStay", motor - Vector3(0.0, stay.size.y * 0.5 + 0.05, 0.0))
	var red := _metal(Color(0.62, 0.07, 0.06), 0.6, 0.0)
	for side in [-1.0, 1.0]:
		var start: Vector3 = hub + Vector3(-0.09, side * 0.16, 0.0)
		var end := motor + Vector3(-0.10 + side * 0.08, 0.12, 0.0)
		var path := PackedVector3Array()
		for k in 25:
			path.append(start.bezier_interpolate(start + Vector3(-0.05, 0.05, -0.55), end + Vector3(-0.42, 0.02, 0.05), end, k / 24.0))
		var label := "Upper" if side > 0.0 else "Lower"
		_add_tube(path, 0.012, steel, "ValveCable" + label)
		_add_tube(path.slice(5, 14), 0.028, red, "ValveCableSleeve" + label)


# A pressed cover standing 8 mm off a rear header where it arches over, open in slots along its middle.
static func _slotted_cover(pipe: ExhaustLayout.Pipe) -> ArrayMesh:
	var path := PackedVector3Array()
	var top := -INF
	for p in pipe.pts:
		top = maxf(top, p.y)
	var length := pipe.length_m() * Units.M_TO_SCENE
	var run := 0.0
	for i in range(1, pipe.pts.size()):
		var a := pipe.pts[i - 1]
		var b := pipe.pts[i]
		var count := maxi(1, ceili(a.distance_to(b) / 0.05))
		for k in count:
			var at := run + a.distance_to(b) * k / count
			if at > length * 0.36 and at < length * 0.80:
				path.append(a.lerp(b, float(k) / count))
		run += a.distance_to(b)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across := 16
	var r := pipe.radii[0] + 0.08
	for wall in [0.0, 0.02]:
		var previous := PackedVector3Array()
		for i in path.size():
			var t := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
			var out := (Vector3.LEFT - t * t.dot(Vector3.LEFT)).normalized()
			var side := t.cross(out)
			var ring := PackedVector3Array()
			for k in across + 1:
				var a := lerpf(-1.35, 1.35, float(k) / across)
				ring.append(path[i] + (out * cos(a) + side * sin(a)) * (r + wall))
			if i > 0:
				for k in across:
					if i % 4 == 3 and k >= 4 and k < 12 and i > 3 and i < path.size() - 3:
						continue # a slot
					for v in [previous[k], ring[k], previous[k + 1], ring[k], ring[k + 1], previous[k + 1]]:
						surface.add_vertex(v)
			previous = ring
	surface.index()
	surface.generate_normals()
	return surface.commit()


# Each inlet ring opens into one half of the common outlet. The two
# contoured halves share longitudinal edges above and below the throat.
static func _pressed_collector(pipe: ExhaustLayout.Pipe, inside: bool) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wall := WALL if inside else 0.0
	var r := pipe.socket_radius - wall
	var outlet := pipe.radii[-1] - wall
	var turn := Quaternion(Vector3.FORWARD, pipe.pts[0].direction_to(pipe.pts[-1]))
	for side in [-1.0, 1.0]:
		var previous := PackedVector3Array()
		for j in 13:
			var t := j / 12.0
			var centre := pipe.pts[0].lerp(pipe.pts[-1], t)
			var ring := PackedVector3Array()
			for i in SEGMENTS + 1:
				var angle := PI * i / SEGMENTS
				var inlet := Vector3(side * (r - r * cos(2.0 * angle)), r * sin(2.0 * angle), 0.0)
				# Keep both bore centres aligned with the tubes, then close the divider.
				inlet.x += side * wall * (1.0 - smoothstep(0.0, 0.25, t))
				var end := Vector3(side * sin(angle), cos(angle), 0.0) * outlet
				var offset := inlet.lerp(end, smoothstep(0.0, 0.86, t))
				offset.y = lerpf(inlet.y, end.y, smoothstep(0.0, 0.53, t))
				ring.append(centre + turn * offset)
			if inside and j > 0 and j <= 3:
				for point in [previous[0], previous[-1], ring[0], previous[-1], ring[-1], ring[0]]:
					surface.add_vertex(point)
			if j > 0:
				for i in SEGMENTS:
					var quad := [previous[i], previous[i + 1], ring[i], ring[i + 1]]
					for k in ([0, 1, 2, 1, 3, 2] if (side > 0.0) == inside else [0, 2, 1, 1, 2, 3]):
						surface.add_vertex(quad[k])
			previous = ring
	surface.index()
	surface.generate_normals()
	return surface.commit()


# At a bend the two end rings share a centre but lie in different planes.
# Rotate the incoming ring onto the outlet to match vertex order, then sweep
# across the angle. Leave the centre open and keep both gas paths unchanged.
func _join_rims(inlet: ExhaustLayout.Pipe, outlet: ExhaustLayout.Pipe,
		from: PackedVector3Array, to: PackedVector3Array, mat: Material) -> void:
	var centre := outlet.pts[0]
	var incoming := inlet.pts[-2].direction_to(centre)
	var outgoing := centre.direction_to(outlet.pts[1])
	var angle := incoming.angle_to(outgoing)
	if angle < 0.001 and is_equal_approx(inlet.radii[-1], outlet.radii[0]):
		return
	var target := centre + Quaternion(incoming, outgoing) * (from[0] - centre)
	var offset := 0
	for k in SEGMENTS:
		if to[k].distance_squared_to(target) < to[offset].distance_squared_to(target):
			offset = k
	var steps := maxi(1, ceili(angle / (TAU / SEGMENTS)))
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var indices := PackedInt32Array()
	for row in steps + 1:
		for k in SEGMENTS:
			var a := from[k] - centre
			var b := to[(k + offset) % SEGMENTS] - centre
			var radial := a.slerp(b, float(row) / steps)
			verts.append(centre + radial)
			normals.append(radial.normalized())
			colours.append(Color.WHITE)
			if row > 0:
				var u := (row - 1) * SEGMENTS + k
				var v := (row - 1) * SEGMENTS + (k + 1) % SEGMENTS
				indices.append_array([u, v, u + SEGMENTS, v, v + SEGMENTS, u + SEGMENTS])
	var fitting := MeshInstance3D.new()
	fitting.name = "Joint_" + inlet.name.replace(" ", "")
	fitting.mesh = _commit(verts, normals, indices, colours)
	fitting.material_override = mat
	add_child(fitting)


# Pipes used to be added unnamed, so the tree and every report showed @MeshInstance3D@16. A pipe is addressed by its name.
func _add_pipe_mesh(pipe: ExhaustLayout.Pipe, mesh: Mesh, mat: Material, suffix := "") -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Pipe_%s%s" % [str(pipe.name).replace(" ", ""), suffix]
	mi.mesh = mesh
	mi.material_override = mat
	add_child(mi)


# The flange a header bolts to the head with, with its crush gasket and two studs. A real one is an 8-10 mm steel plate
# the tube is welded through, and the pipe's own radius sets its size: ESTIMATE the plate at 1.9x the tube radius.
#   port  the exhaust port, i.e. pipe.pts[0]
#   dir   the direction the pipe leaves the port in
func _flange(port: Vector3, dir: Vector3, radius: float, plate_name: String, steel: Material, dark: Material) -> void:
	var node := Node3D.new()
	node.name = plate_name
	# seated on the port face, not straddling it: a flat plate centred on a round head has half of itself in the casting
	var gasket_thickness := 0.025
	node.position = port + dir * gasket_thickness
	add_child(node)
	# A washer, not a disc. A solid plate across the port caps the pipe, and the header then reads as a blank rod: the
	# bore has to be the pipe's own, so the eye goes through the flange and down the primary.
	var plate := _tube(PackedVector3Array([Vector3.ZERO, dir * 0.10]),
		PackedFloat32Array([radius * 1.25, radius * 1.25]), false, radius * 0.27)
	var body := MeshInstance3D.new()
	body.name = "Plate"
	body.mesh = plate
	body.material_override = steel
	node.add_child(body)
	# the crush gasket, a ring of copper between plate and head
	var gasket := MeshInstance3D.new()
	gasket.name = "Gasket"
	var ring := TorusMesh.new()
	ring.inner_radius = radius + 0.002
	ring.outer_radius = ring.inner_radius + gasket_thickness
	ring.rings = SEGMENTS
	ring.ring_segments = 8
	gasket.mesh = ring
	gasket.material_override = _metal(Color(0.72, 0.45, 0.25), 0.5, 0.6)
	gasket.quaternion = Quaternion(Vector3.UP, dir)
	gasket.position = -dir * (gasket_thickness * 0.5)
	node.add_child(gasket)
	# two studs either side of the tube, each with its nut
	var tangent := dir.cross(Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT).normalized()
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var offset := tangent * side * (radius + 0.075)
		# Each lug overlaps the plate and leaves a through-hole for its stud.
		var lug := MeshInstance3D.new()
		lug.name = "Lug%d" % i
		lug.mesh = _tube(PackedVector3Array([offset, offset + dir * 0.10]),
			PackedFloat32Array([0.072, 0.072]), false, 0.035)
		lug.material_override = steel
		node.add_child(lug)
		var stud := MeshInstance3D.new()
		stud.name = "Stud%d" % i
		var rod := CylinderMesh.new()
		rod.top_radius = 0.035
		rod.bottom_radius = 0.035
		rod.height = 0.26
		rod.radial_segments = 8
		stud.mesh = rod
		stud.material_override = steel
		stud.position = offset + dir * 0.06
		stud.quaternion = Quaternion(Vector3.UP, dir)
		node.add_child(stud)
		var nut := MeshInstance3D.new()
		nut.name = "Nut"
		var hex := CylinderMesh.new()
		hex.top_radius = 0.055
		hex.bottom_radius = 0.055
		hex.height = 0.07
		hex.radial_segments = 6 # a hex nut, not a round one
		nut.mesh = hex
		nut.material_override = dark
		nut.position = Vector3.UP * 0.075
		stud.add_child(nut)


# A tension spring across a slip joint, hooked to a lug on each pipe. The helix is swept with _tube so the coils read as
# round wire from any angle.
func _spring(at: Vector3, axis: Vector3, radius: float, spring_name: String, steel: Material, coils := 6) -> void:
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	var flat := axis.cross(Vector3.UP).normalized()
	if flat.length() < 0.1:
		flat = axis.cross(Vector3.RIGHT).normalized()
	var up := axis.cross(flat).normalized()
	var steps := coils * 12
	for i in steps:
		var t := float(i) / float(steps - 1)
		var a := coils * TAU * t
		pts.append(at + axis * (t * 0.22) + flat * cos(a) * radius + up * sin(a) * radius)
		radii.append(0.012) # 12 mm of wire
	var node := MeshInstance3D.new()
	node.name = spring_name
	node.mesh = _tube(pts, radii, false)
	node.material_override = steel
	add_child(node)


# A half-cylindrical heat shield over a pipe, standing `stand_off` clear of it so air can pass behind.
func _shield(pts: PackedVector3Array, radius: float, stand_off: float, steel: Material, shield_name: String) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var axis := (pts[1] - pts[0]).normalized()
	var up := Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var side := axis.cross(up).normalized()
	var out := side.cross(axis).normalized()
	var r := radius + stand_off
	var steps := 12
	for i in steps:
		var a0 := lerpf(-PI * 0.45, PI * 0.45, float(i) / float(steps))
		var a1 := lerpf(-PI * 0.45, PI * 0.45, float(i + 1) / float(steps))
		var n0 := (out * cos(a0) + side * sin(a0)).normalized()
		var n1 := (out * cos(a1) + side * sin(a1)).normalized()
		var p := pts[0] + n0 * r
		var q := pts[1] + n0 * r
		var s := pts[0] + n1 * r
		var t := pts[1] + n1 * r
		for item in [[p, n0], [q, n0], [s, n1], [s, n1], [q, n0], [t, n1]]:
			surface.set_normal(item[1])
			surface.add_vertex(item[0])
	var node := MeshInstance3D.new()
	node.name = shield_name
	node.mesh = surface.commit()
	node.material_override = steel
	add_child(node)


# A flat ring across a pipe's bore: the baffle inside a muffler, the matrix across a catalyst. Without one the pipe is a
# see-through tube - you can look down the tailpipe and out through the header ports - which reads as hollow in the wrong
# way: bright background where a dark cavity should be.
func _disc(at: Vector3, axis: Vector3, outer_r: float, inner_r: float, mat: Material, disc_name: String) -> void:
	var up := Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var side := axis.cross(up).normalized()
	var up2 := side.cross(axis).normalized()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var colours := PackedColorArray()
	for k in SEGMENTS + 1:
		var ang := TAU * float(k % SEGMENTS) / SEGMENTS
		var out := side * cos(ang) + up2 * sin(ang)
		verts.append(at + out * outer_r)
		normals.append(-axis)
		colours.append(SOOT)
		verts.append(at + out * inner_r)
		normals.append(-axis)
		colours.append(SOOT)
	for k in SEGMENTS:
		var a := k * 2
		var b := a + 1
		var c := a + 2
		var d := a + 3
		indices.append_array([a, b, c, b, d, c])
	var node := MeshInstance3D.new()
	node.name = disc_name
	node.mesh = _commit(verts, normals, indices, colours)
	node.material_override = mat
	add_child(node)


# A short ring around a pipe at `at`, along the direction from `at` toward `toward`.
func _clamp(at: Vector3, toward: Vector3, radius: float, mat: Material, width := 0.1, clamp_name := "Clamp") -> void:
	var dir := (toward - at).normalized()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 1.12
	mesh.bottom_radius = radius * 1.12
	mesh.height = width
	mesh.radial_segments = SEGMENTS
	var mi := MeshInstance3D.new()
	mi.name = clamp_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at + dir * width * 0.5
	mi.quaternion = Quaternion(Vector3.UP, dir)
	add_child(mi)


# Sweeps a circle along the path with the given radius at each point, with flat caps when asked. An uncapped tube is
# hollow: the last segment gets an inner liner a wall thick and the mouth gets a rim, so the outlet reads as pipe, not
# as a paper edge.
static func _tube(pts: PackedVector3Array, radii: PackedFloat32Array, _capped: bool, wall := 0.0,
		liner_only := false, oval := 1.0) -> ArrayMesh:
	# A pipe is a shell, not a surface: an outer skin, an inner skin offset by `wall` running its whole length, and a rim
	# annulus at every open end. Without the inner skin you can see through the pipe's own wall from the mouth, which is
	# what made these read as a drawn plan rather than tube.
	var n := pts.size()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var colours := PackedColorArray()
	var normal := Vector3.ZERO
	var frames: Array[Basis] = []
	for i in n:
		var a := pts[maxi(i - 1, 0)]
		var b := pts[mini(i + 1, n - 1)]
		var t := (b - a).normalized()
		if i == 0:
			normal = t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
		else:
			normal = (normal - t * normal.dot(t)).normalized() # carried along the path without twisting
		var stretch := oval if i > 0 and i < n - 1 else 1.0
		frames.append(Basis(normal * stretch, t.cross(normal) / stretch, t))
	var inner_r := PackedFloat32Array()
	inner_r.resize(n)
	for i in n:
		inner_r[i] = maxf(radii[i] - wall, radii[i] * 0.35) # a wall never eats the bore

	# ---- outer skin ----
	if liner_only:
		# the bore gets its own mesh so it can be unshaded near-black: vertex colours alone still pick up the sun and
		# read as a lit face in a bright scene
		var bore_start := verts.size()
		for i in n:
			var f := frames[i]
			for k in SEGMENTS:
				var ang := TAU * k / SEGMENTS
				var out := f.x * cos(ang) + f.y * sin(ang)
				verts.append(pts[i] + out * inner_r[i])
				normals.append(-_oval_normal(f, ang) if oval != 1.0 else -out)
				colours.append(SOOT)
		for i in n - 1:
			for k in SEGMENTS:
				var k2 := (k + 1) % SEGMENTS
				var a := bore_start + i * SEGMENTS + k
				var b := bore_start + i * SEGMENTS + k2
				var c := bore_start + (i + 1) * SEGMENTS + k
				var d := bore_start + (i + 1) * SEGMENTS + k2
				indices.append_array([a, c, b, b, c, d])
		return _commit(verts, normals, indices, colours)
	for i in n:
		var f := frames[i]
		for k in SEGMENTS:
			var ang := TAU * k / SEGMENTS
			var out := f.x * cos(ang) + f.y * sin(ang)
			verts.append(pts[i] + out * radii[i])
			normals.append(_oval_normal(f, ang) if oval != 1.0 else out)
			colours.append(Color.WHITE)
	for i in n - 1:
		for k in SEGMENTS:
			var k2 := (k + 1) % SEGMENTS
			var a := i * SEGMENTS + k
			var b := i * SEGMENTS + k2
			var c := (i + 1) * SEGMENTS + k
			var d := (i + 1) * SEGMENTS + k2
			indices.append_array([a, b, c, b, d, c])

	# a wire (wall 0) is a solid rod: one skin, closed at both ends, no bore to line
	if wall <= 0.0:
		for end: int in [0, n - 1]:
			var f_solid := frames[end]
			var axis_solid: Vector3 = f_solid.z * (-1.0 if end == 0 else 1.0)
			var centre_solid := verts.size()
			verts.append(pts[end])
			normals.append(axis_solid)
			colours.append(Color.WHITE)
			for k in SEGMENTS:
				var ring_solid := end * SEGMENTS + k
				var ring2_solid := end * SEGMENTS + (k + 1) % SEGMENTS
				var c1s := verts.size()
				verts.append(verts[ring_solid])
				normals.append(axis_solid)
				colours.append(Color.WHITE)
				var c2s := verts.size()
				verts.append(verts[ring2_solid])
				normals.append(axis_solid)
				colours.append(Color.WHITE)
				if end == 0:
					indices.append_array([centre_solid, c1s, c2s])
				else:
					indices.append_array([centre_solid, c2s, c1s])
		return _commit(verts, normals, indices, colours)

	# the inner skin is a separate mesh (_tube(..., liner_only)), drawn unshaded so a bore reads black in any light;
	# this mesh keeps the outer skin and the rims, and the rim's inner edge meets the bore's end exactly

	# ---- the ends: a rim of wall at each one, and a blind disc where a canister is closed ----
	for end: int in [0, n - 1]:
		var f := frames[end]
		var axis: Vector3 = f.z * (-1.0 if end == 0 else 1.0)
		var rim := verts.size()
		for k in SEGMENTS:
			var ang := TAU * k / SEGMENTS
			var out := f.x * cos(ang) + f.y * sin(ang)
			verts.append(pts[end] + out * radii[end])
			normals.append(axis)
			colours.append(Color.WHITE)
			verts.append(pts[end] + out * inner_r[end])
			normals.append(axis)
			colours.append(SOOT)
		for k in SEGMENTS:
			var k2 := (k + 1) % SEGMENTS
			var a := rim + k * 2
			var b := a + 1
			var c := rim + k2 * 2
			var d := c + 1
			if end == 0:
				indices.append_array([a, b, c, b, d, c])
			else:
				indices.append_array([a, c, b, b, c, d])
		# `capped` is deliberately not used to close the mouth: a blind disc over the same rim ring gives three triangles
		# per edge (annulus plus disc), which is not a watertight shell. Every mouth is rimmed instead, and the joints
		# that cover a mouth - the mid pipe into the canister, the tailpipe out of it - hide it anyway.
	return _commit(verts, normals, indices, colours)


# Packs a triangle soup into a mesh. Every tube, wire and rim goes through here so they all end up as the same kind of
# surface with real triangles.
static func _commit(verts: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array,
		colours := PackedColorArray()) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	if colours.size() == verts.size():
		arrays[Mesh.ARRAY_COLOR] = colours
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# Unlit near-black for the inside of a pipe: no light reaches it, and pretending otherwise makes the bore read as a face.
static func _oval_normal(frame: Basis, angle: float) -> Vector3:
	return (frame.x * cos(angle) / frame.x.length_squared() + frame.y * sin(angle) / frame.y.length_squared()).normalized()


static func _bore_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = SOOT
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _metal(c: Color, rough: float, metallic: float) -> StandardMaterial3D:
	# vertex colours carry SOOT on the bore, so the inside of a pipe reads as a hole; the palette owns the colour itself
	var m := Materials.custom(c, rough, metallic, true)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED # the winding of a swept tube is easy to get backwards, draw both sides
	return m
