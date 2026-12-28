class_name Exhaust
extends Node3D

# Draws an ExhaustLayout: header pipes, collector, catalytic converter, mid pipe, muffler and tailpipe.

const SEGMENTS := 20 # sides around each tube
const WALL := 0.012
const SOOT := Color(0.015, 0.015, 0.017) # the inside of an exhaust is black; without it a bore reads as a face # scene units, 1.2 mm: the wall of the steel tube, so an open pipe end shows a rim and a bore
const SLIP_DEPTH := 0.3 # how far a pipe slips into its socket, and the socket wall: ESTIMATES, 30 mm and 2.2 mm
const SLIP_WALL := 0.022
const SLIP_STRAIGHT := 0.45 # the run held straight before the mouth: socket and spring
const SLIP_REDRAW := 3.0 # a secondary shorter than this end to end is redrawn as one bend into its socket
const LEAD := 1.0 # ESTIMATE: how far back a header pipe starts to turn in for a 4-1
const ABREAST := 1.3 # ESTIMATE: play between pipes abreast, taken up as they roll together
const RISE_RUN := 0.7 # ESTIMATE: the last stretch, behind the sump, over which the stubs stack
const HeadR1M := preload("res://scripts/model/engine/head_r1m.gd")
const INCANDESCENCE := preload("res://scripts/model/pipe/exhaust_incandescence.gdshader")

const LUG_RISE := 0.12 # the hanger bolt's height above the can: ESTIMATE

var drawn := {} # pipe -> [points, radii] for the header pipes whose drawn ends leave the layout's line
class HeatedSection:
	var inlet: ExhaustHeat
	var outlet: ExhaustHeat
	var cylinder: int
	var feeders: Array[int]
	var run_m: float
	var outlet_run_m: float
	var gas_retention: float
	var gas_out_c: float
	var surface: ShaderMaterial
	var meshes: Array[MeshInstance3D] = []

var _heat: Array[HeatedSection] = []
var _heat_by_pipe := {}
var _mean_flow := 0.0
var _flow_reference := 0.0
var _heat_started := false


func build(layout: ExhaustLayout, muffler_scene: PackedScene = null) -> void:
	for c in get_children():
		remove_child(c) # now, so the mounts never pick up a part of the old exhaust
		c.queue_free()
	_heat.clear()
	_heat_by_pipe.clear()
	_mean_flow = 0.0
	_flow_reference = 0.0
	_heat_started = false
	var header := _metal(Materials.colour_of("header"), 0.4, 0.86)
	var cat := _metal(Materials.colour_of("catalyst"), 0.6, 0.2)
	var muffler := _metal(Materials.colour_of("canister"), 0.4, 0.74)
	var chrome := _metal(Materials.colour_of("chrome"), 0.25, 0.92)
	var clamp_mat := _metal(Materials.colour_of("clamp"), 0.45, 0.79)
	preload("res://scripts/model/wear.gd").apply(clamp_mat, "steel")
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
	if layout.r6:
		# the 2017 R6's titanium headers and the lighter canister under its silver heat shield
		header = _metal(Color(0.60, 0.55, 0.50), 0.37, 0.50)
		muffler = _metal(Color(0.64, 0.60, 0.55), 0.40, 0.45)
		chrome = _metal(Color(0.10, 0.10, 0.12), 0.60, 0.20) # the recessed outlet is dark inside the oval end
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
	# drawing only: pipes that end on one point fan out into a cluster there; the layout the gas solver reads is untouched
	drawn = {}
	for pipe in layout.pipes:
		if _merges(layout, pipe):
			_cluster(layout, pipe, drawn)
	for pipe in layout.pipes:
		var path: PackedVector3Array = drawn[pipe][0] if drawn.has(pipe) else pipe.pts
		var sizes: PackedFloat32Array = drawn[pipe][1] if drawn.has(pipe) else pipe.outer_radii()
		var mat: Material = header
		match pipe.kind:
			"catalyst":
				mat = muffler if pipe.style == "in_can" else cat
			"muffler":
				mat = muffler
			"tail":
				mat = chrome
		if layout.r6 and pipe.kind in ["mid", "collector"]:
			# on the R6 the lift from the catalyst box to the can is the black EXUP outlet casting
			mat = _metal(Color(0.075, 0.075, 0.085), 0.58, 0.20)
		# Keep per-part finish adjustments local to this pipe.
		if mat is StandardMaterial3D:
			mat = (mat as StandardMaterial3D).duplicate()
			if mat.metallic >= 0.3 and not layout.r1: # the R1M photos show clean, unmottled metal
				preload("res://scripts/model/wear.gd").apply(mat, "heat")
		_add_heat_section(layout, pipe)
		if pipe.style == ExhaustLayout.NINJA_SLIP_ON:
			_draw_ninja_slip_on(pipe, layout.pipes[layout.pipes.find(pipe) + 1], clamp_mat)
			continue
		if pipe.kind == "muffler" and pipe.style == "r1m":
			var tail := layout.pipes[layout.pipes.find(pipe) + 1]
			ExhaustR1MModel.draw_can(self, pipe, mat, tail.outer_radii()[-1])
			continue
		if (layout.r1 or layout.r1_box) and ExhaustR1MModel.draw(self, layout, pipe, mat):
			continue
		if pipe.socket_radius > 0.0:
			welded = true
			_add_pipe_mesh(pipe, _pressed_collector(pipe, false), mat, "", path)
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
		if _merges(layout, pipe):
			var mouth := layout.pipes[pipe.feeders[0]].radii[-1]
			if layout.pipes[pipe.feeders[0]].kind == "secondary":
				mouth += SLIP_WALL # the outline of the two sockets, which stand a little apart
			_add_pipe_mesh(pipe, _merge_collector(pipe, drawn, layout, mouth, 0.0), mat, "", path)
			_add_pipe_mesh(pipe, _merge_collector(pipe, drawn, layout, mouth, WALL), _bore_material(), "_Bore")
			var out_axis := pipe.pts[0].direction_to(pipe.pts[-1])
			outlet_rings[pipe] = _ring_at(pipe.pts[-1], out_axis, pipe.radii[-1])
			_weld(pipe.pts[-1], pipe.radii[-1], clamp_mat, "CollectorWeld%d" % pipe.feeders.size(), out_axis)
			if layout.pipes[pipe.feeders[0]].kind == "secondary":
				_slip_joint(pipe, layout, drawn, mat, clamp_mat)
			elif _stubbed(layout, pipe): # where each header pipe is welded to its stub on the collector
				for index in pipe.feeders:
					var feeder: ExhaustLayout.Pipe = layout.pipes[index]
					_weld(drawn[feeder][0][-1] - out_axis * 0.04, feeder.radii[-1], clamp_mat, "StubWeld%d" % index, out_axis)
		elif pipe.gap != Vector2.ZERO: # a turbo stands here
			var piece := 0
			for stretch in [Vector2(0.0, pipe.gap.x), Vector2(pipe.gap.y, INF)]:
				var part := _stretch(path, sizes, stretch)
				if part[0].size() < 2:
					continue
				var suffix := "" if piece == 0 else "_%d" % piece
				_add_pipe_mesh(pipe, _tube(part[0], part[1], false, WALL, false, pipe.oval), mat, suffix, path)
				_add_pipe_mesh(pipe, _tube(part[0], part[1], false, WALL, true, pipe.oval), _bore_material(), suffix + "_Bore")
				piece += 1
		elif not used_asset:
			var shell := _tube(path, sizes, pipe.kind == "muffler", WALL, false, pipe.oval)
			_add_pipe_mesh(pipe, shell, mat, "", path)
			if pipe.kind == "tail" and not pipe.shell_radii.is_empty() and pipe.radii[-1] < pipe.shell_radii[-1]:
				_db_killer(pipe, clamp_mat)
			if pipe.kind in ["primary", "secondary", "collector", "chamber", "catalyst"]:
				# The first rings of the shell are the actual outer wall vertices.
				var skin: PackedVector3Array = shell.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				var end := path.size() * SEGMENTS
				outlet_rings[pipe] = skin.slice(end - SEGMENTS, end)
				for index in pipe.feeders:
					var inlet: ExhaustLayout.Pipe = layout.pipes[index]
					if outlet_rings.has(inlet) and inlet.pts[-1].is_equal_approx(pipe.pts[0]):
						_join_rims(inlet, pipe, outlet_rings[inlet], skin.slice(0, SEGMENTS), mat)
			if WALL > 0.0:
				var liner: Material = _bore_material()
				if pipe.kind == "tail" or (pipe.kind == "muffler" and pipe.style in ExhaustLayout.CANLESS):
					liner = _outlet_material(path[-1], path[-2], sizes[-1]-WALL)
				_add_pipe_mesh(pipe, _tube(path, sizes, false, WALL, true, pipe.oval), liner, "_Bore")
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
			_flange(pipe.pts[0], out_dir, pipe.radii[0], "Flange_%d" % (pipe.cyl + 1), header, clamp_mat, layout.r1_factory_mounts)
		var at_r1_slip_joint := pipe.kind == "muffler" and pipe.feeders.size() == 1 and layout.pipes[pipe.feeders[0]].style == "r1_link"
		if pipe.kind in ["collector", "muffler"] and pipe.pts.size() >= 2 and not at_r1_slip_joint:
			var joint_axis: Vector3 = (pipe.pts[1] - pipe.pts[0]).normalized()
			var joint_tangent := joint_axis.cross(Vector3.UP).normalized()
			if joint_tangent.length() < 0.1:
				joint_tangent = joint_axis.cross(Vector3.RIGHT).normalized()
			# a merge is welded, or has its springs on the sockets
			for s in (0 if _merges(layout, pipe) else 2):
				_sprung_hooks(pipe.pts[0], joint_axis, joint_tangent * (1.0 if s == 0 else -1.0), pipe.radii[0], pipe.radii[0],
						"%sSpring%d" % [pipe.kind.capitalize(), s], clamp_mat)
		# band clamps where one part meets the next, and two straps round the canister
		var turbine_here := pipe.gap.x == 0.0 and pipe.gap.y > 0.0 # no pipe under a clamp there
		if not layout.r1 and not at_r1_slip_joint and not turbine_here and pipe.kind in ["catalyst", "mid", "muffler"] and not (welded and pipe.kind == "catalyst"):
			_clamp(pipe.pts[0], pipe.pts[1], pipe.radii[0], clamp_mat, 0.1,
				"%sClamp" % str(pipe.kind).capitalize())
		if pipe.kind == "muffler" and pipe.style not in ExhaustLayout.CANLESS:
			var axis: Vector3 = (pipe.pts[-1] - pipe.pts[0]).normalized()
			if layout.black: # the Sportster's cans hang from behind; what shows is a plain tube with a closed end
				_disc(pipe.pts[-1] - axis * 0.01, -axis, pipe.outer_radii()[-1], layout.pipes[-1].radii[0], muffler, "MufflerEndPlate")
				continue
			if layout.pipes[-1].kind == "tail" and layout.pipes[-1].radii[0] < ExhaustLayout.TAIL_R: # a plate carries an outlet pipe too narrow for the can's mouth
				_disc(pipe.pts[-1] - axis * 0.01, -axis, pipe.outer_radii()[-1], layout.pipes[-1].radii[0], muffler, "MufflerEndPlate")
			var straps := [0.3, 0.72]
			for i in straps.size():
				var s: float = straps[i]
				_clamp(pipe.pts[0].lerp(pipe.pts[-1], s), pipe.pts[0].lerp(pipe.pts[-1], s) + axis, pipe.outer_radii()[2],
					clamp_mat, 0.14, "MufflerStrap%d" % i, 1.04)
			# the hanger's lug and rubber, on top of the front strap: the Ninja 300, H2R and CBR1000RR-R all pick the can up near
			# its front. ExhaustMounts carries it on to the frame, because this node knows nothing about the bike.
			var hanger := Node3D.new()
			hanger.name = "MufflerHanger"
			hanger.position = pipe.pts[0].lerp(pipe.pts[-1], straps[0]) + Vector3(0.0, pipe.outer_radii()[2], 0.0)
			add_child(hanger, true) # a second can's hanger is MufflerHanger2
			var lug := MeshInstance3D.new()
			lug.name = "Lug"
			var plate := BoxMesh.new()
			plate.size = Vector3(0.06, LUG_RISE * 2.0, 0.24)
			lug.mesh = plate
			lug.material_override = clamp_mat
			lug.position = Vector3(0.0, LUG_RISE * 0.5, 0.0)
			hanger.add_child(lug)
			var bobbin := MeshInstance3D.new()
			bobbin.name = "Bobbin"
			bobbin.mesh = _drum(0.10, 0.12)
			bobbin.material_override = _metal(Color(0.12, 0.12, 0.13), 0.9, 0.0)
			bobbin.position = Vector3(0.0, LUG_RISE, 0.0)
			bobbin.quaternion = Quaternion(Vector3.UP, Vector3.RIGHT)
			hanger.add_child(bobbin)

	for pipe in layout.pipes:
		if pipe.style == "r1_link":
			ExhaustR1MModel.dress_link(self, layout.r1_box_origin, clamp_mat)
			break
	if layout.r1_factory_mounts:
		ExhaustR1MModel.dress(self, layout, clamp_mat)
		return
	if layout.r6:
		ExhaustR6Model.dress(self, layout, clamp_mat)
	# the lambda sensor: a boss welded into the collector with the sensor threaded into it. The physics already
	# reads lambda; this is the part that measures it. ExhaustMounts runs its lead to the frame.
	for pipe in layout.pipes:
		if layout.r6:
			break # the R6 has its own two sensors on the secondaries; ExhaustR6Model places them
		if pipe.kind == "collector" and pipe.pts.size() >= 2:
			var n_axis: Vector3 = (pipe.pts[1] - pipe.pts[0]).normalized()
			# level and outboard, clear of the ground and the sump
			var n_out := Vector3.UP.cross(n_axis).normalized()
			if n_out.length() < 0.1:
				n_out = Vector3.LEFT
			if n_out.x * signf(pipe.pts[1].x) < 0.0:
				n_out = -n_out
			var boss := Node3D.new()
			boss.name = "LambdaBoss"
			if welded:
				n_out = Vector3.LEFT
			var station := pipe.pts[0].lerp(pipe.pts[1], 0.55) if welded else pipe.pts[1]
			var index := layout.pipes.find(pipe)
			if layout.pipes.any(func(p): return p.gap.y > 0.0 and p.gap.x == 0.0 and p.feeders.has(index)):
				station -= n_axis * 0.12 # the turbine flange is at the outlet end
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
			break

	# a muffler is a chambered can, not a straight-through tube, and a catalyst is packed with matrix: both stop the eye
	# at a dark surface instead of letting it run out of the far end of the exhaust
	for pipe in layout.pipes:
		if pipe.kind == "muffler" and pipe.style != ExhaustLayout.NINJA_SLIP_ON and pipe.style not in ExhaustLayout.CANLESS and pipe.pts.size() >= 2 and pipe.box.is_empty():
			var baffle_at: Vector3 = pipe.pts[0].lerp(pipe.pts[-1], 0.45)
			var baffle_axis: Vector3 = (pipe.pts[-1] - pipe.pts[0]).normalized()
			_disc(baffle_at, baffle_axis, pipe.outer_radii()[2] * 0.94 / pipe.oval, 0.10, _metal(SOOT, 0.9, 0.0), "MufflerBaffle")
			# the perforated core the outlet feeds into: without it the eye runs the length of the canister and out of
			# the far end of the exhaust, so the bore shows the sky instead of a dark cavity
			var core_end: Vector3 = pipe.pts[-1]
			var core_back: Vector3 = core_end - baffle_axis * minf(1.4, pipe.pts[0].distance_to(core_end) * 0.7)
			var core_radius := 0.26
			var core := MeshInstance3D.new()
			core.name = "MufflerCore"
			core.mesh = _tube(PackedVector3Array([core_back, core_end]), PackedFloat32Array([core_radius, core_radius]), false, WALL)
			core.material_override = _outlet_material(core_end, core_back, core_radius-WALL, 0.22)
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


# The layout is in flow order, so each section receives its feeders' outlet gas.
func _draw_ninja_slip_on(pipe: ExhaustLayout.Pipe, tail: ExhaustLayout.Pipe, steel: Material) -> void:
	var mm := Units.MM_TO_SCENE
	var start := pipe.pts[0]
	var end := tail.pts[-1]
	var axis := start.direction_to(end)
	var across := axis.cross(Vector3.UP).normalized()
	var up := across.cross(axis)
	var front := start + axis * ExhaustLayout.NINJA_SLIP_ON_FRONT_MM * mm
	var rear := front + axis * ExhaustLayout.NINJA_SLIP_ON_SLEEVE_MM * mm
	var half_width := ExhaustLayout.NINJA_SLIP_ON_WIDTH_MM * 0.5 * mm
	var half_height := ExhaustLayout.NINJA_SLIP_ON_HEIGHT_MM * 0.5 * mm
	var section := PackedVector2Array([Vector2(0.0, 1.0), Vector2(1.0, 0.5), Vector2(1.0, -0.5),
			Vector2(0.0, -1.0), Vector2(-1.0, -0.5), Vector2(-1.0, 0.5)])
	var profile := PackedVector3Array()
	var inlet := PackedVector3Array()
	var outlet := PackedVector3Array()
	for i in 24:
		var face := i >> 2
		var corner := section[face]
		var edge := section[(face + 1) % 6]
		var point := corner.lerp(edge, (i % 4) * 0.25)
		if i % 4 == 0:
			point = corner.lerp((section[(face + 5) % 6] + edge) * 0.5, 0.13)
		profile.append(across * point.x * half_width + up * point.y * half_height)
		var angle := TAU * i / 24.0
		var radial := across * sin(angle) + up * cos(angle)
		inlet.append(radial * (pipe.radii[0] + WALL))
		outlet.append(radial * (tail.radii[-1] + WALL))
	var carbon := _metal(Color(0.68, 0.68, 0.70), 0.46, 0.05)
	carbon.albedo_texture = preload("res://assets/models/yamaha_yzf_r1m/bodywork_CarbonTwill.png")
	_add_pipe_mesh(pipe, _silencer_skin(front, rear, profile, profile), carbon)
	_add_pipe_mesh(pipe, _silencer_skin(start, front, inlet, profile), steel, "_Inlet")
	var cap_shoulder := rear.lerp(end, 0.32)
	_add_pipe_mesh(pipe, _silencer_skin(rear, cap_shoulder, profile, profile, 1.0, 0.9), carbon, "_EndCapShoulder")
	_add_pipe_mesh(pipe, _silencer_skin(cap_shoulder, end, profile, outlet, 0.9, 1.0), carbon, "_EndCap")
	for band in [front, rear - axis * 12.0 * mm]:
		_add_pipe_mesh(pipe, _silencer_skin(band, band + axis * 12.0 * mm, profile, profile, 1.012, 1.012), steel, "_EndBand")
	var strap := front + axis * 65.0 * mm
	_add_pipe_mesh(pipe, _silencer_skin(strap, strap + axis * 40.0 * mm, profile, profile, 1.03, 1.03), carbon, "_MountStrap")
	var hanger := Node3D.new()
	hanger.name = "MufflerHanger"
	hanger.position = strap + axis * 20.0 * mm + up * half_height
	add_child(hanger)
	var tab := BoxMesh.new()
	tab.size = Vector3(5.0 * mm, LUG_RISE + 8.0 * mm, 22.0 * mm)
	_add_mesh(tab, carbon, "AkrapovicStrapTab", hanger.position + Vector3.UP * (LUG_RISE * 0.5 - 4.0 * mm))
	_add_mesh(_drum(0.085, 0.20), steel, "AkrapovicMountSpacer", hanger.position + Vector3.UP * LUG_RISE, across)


static func _silencer_skin(from: Vector3, to: Vector3, inlet: PackedVector3Array,
		outlet: PackedVector3Array, inlet_scale := 1.0, outlet_scale := 1.0) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v := from.distance_to(to) / (20.0 * Units.MM_TO_SCENE)
	for i in inlet.size():
		var next := (i + 1) % inlet.size()
		var a := from + inlet[i] * inlet_scale
		var b := from + inlet[next] * inlet_scale
		var c := to + outlet[next] * outlet_scale
		var d := to + outlet[i] * outlet_scale
		var u := float(i) * 16.0 / inlet.size()
		var next_u := float(i + 1) * 16.0 / inlet.size()
		var positions := [a, d, b, b, d, c]
		var uv := [Vector2(u, 0.0), Vector2(u, v), Vector2(next_u, 0.0),
				Vector2(next_u, 0.0), Vector2(u, v), Vector2(next_u, v)]
		for index in positions.size():
			surface.set_uv(uv[index])
			surface.add_vertex(positions[index])
	surface.generate_normals()
	return surface.commit()


func _add_heat_section(layout: ExhaustLayout, pipe: ExhaustLayout.Pipe) -> void:
	var section := HeatedSection.new()
	section.feeders = pipe.feeders
	section.cylinder = pipe.cyl
	var exposed := pipe.kind in ["primary", "secondary", "collector", "mid", "chamber"]
	exposed = exposed or (pipe.kind == "muffler" and pipe.style in ExhaustLayout.CANLESS)
	var metal := "shielded"
	if exposed and pipe.box.is_empty():
		metal = "steel"
		if layout.r1 or (layout.r6 and pipe.kind in ["primary", "secondary"]):
			metal = "titanium"
		elif not layout.cover_pipes.is_empty() or layout.r6:
			metal = "stainless"
	section.inlet = ExhaustHeat.new(metal)
	section.outlet = ExhaustHeat.new(metal)
	if section.inlet.emissivity > 0.0:
		section.surface = ShaderMaterial.new()
		section.surface.shader = INCANDESCENCE
		section.surface.set_shader_parameter("emissivity", section.inlet.emissivity)
		section.surface.set_shader_parameter("onset_c", ExhaustHeat.VISIBLE_ONSET_C)
	if section.feeders.is_empty() and not pipe.radii.is_empty():
		var inlet_m := pipe.radii[0] / Units.M_TO_SCENE
		_flow_reference += 2.0 * PI * inlet_m * inlet_m # estimated half-coupling mass flux, 2 kg/(m² s)
	for feeder in section.feeders:
		section.run_m += _heat[feeder].outlet_run_m
	section.run_m /= maxf(section.feeders.size(), 1.0)
	var length_m := pipe.length_m()
	section.outlet_run_m = section.run_m + length_m
	section.gas_retention = exp(-0.65 * length_m)
	_heat.append(section)
	_heat_by_pipe[pipe] = section


func update_heat(gas_c: float, delta: float, mass_flow_kg_s: float, ambient_c := ExhaustHeat.AMBIENT_C,
		port_gas_c: Array[float] = []) -> void:
	# A port sensor can hold the last blowdown temperature without hot gas
	# flowing. Smooth the pulsating mass flow and let zero flow cool the walls.
	_mean_flow = lerpf(_mean_flow, maxf(mass_flow_kg_s, 0.0), 1.0 - exp(-maxf(delta, 0.0) / 0.6))
	var coupling := _mean_flow / maxf(_mean_flow + _flow_reference, 0.000001)
	for section in _heat:
		if not _heat_started:
			section.inlet.wall_c = ambient_c
			section.outlet.wall_c = ambient_c
		var inlet_c := gas_c
		if not section.feeders.is_empty():
			inlet_c = 0.0
			for feeder in section.feeders:
				inlet_c += _heat[feeder].gas_out_c
			inlet_c /= section.feeders.size()
		elif section.cylinder >= 0 and section.cylinder < port_gas_c.size():
			inlet_c = port_gas_c[section.cylinder]
		section.gas_out_c = lerpf(ambient_c, inlet_c, section.gas_retention)
		section.inlet.step(inlet_c, delta, coupling, ambient_c, 1.0 / (1.0 + section.run_m))
		section.outlet.step(section.gas_out_c, delta, coupling, ambient_c, 1.0 / (1.0 + section.outlet_run_m))
		if section.meshes.is_empty():
			continue
		var active := maxf(section.inlet.wall_c, section.outlet.wall_c) > ExhaustHeat.VISIBLE_ONSET_C
		if active:
			section.surface.set_shader_parameter("wall_c", Vector2(section.inlet.wall_c, section.outlet.wall_c))
		var overlay: Material = section.surface if active else null
		for mesh in section.meshes:
			if mesh.material_overlay != overlay:
				mesh.material_overlay = overlay
	_heat_started = true


# What a test (or a HUD) can ask: the wall temperature of part i, and whether it is glowing.
func part_wall_c(i: int, outlet := false) -> float:
	if i < 0 or i >= _heat.size():
		return 0.0
	return _heat[i].outlet.wall_c if outlet else _heat[i].inlet.wall_c


func part_glow(i: int) -> float:
	if i < 0 or i >= _heat.size() or _heat[i].meshes.is_empty():
		return 0.0
	return maxf(_heat[i].inlet.glow_strength(), _heat[i].outlet.glow_strength())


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


static func _merges(layout: ExhaustLayout, pipe: ExhaustLayout.Pipe) -> bool:
	if pipe.kind != "collector" or pipe.socket_radius > 0.0 or not pipe.box.is_empty() or pipe.feeders.size() < 2:
		return false
	for index in pipe.feeders:
		if layout.pipes[index].pts[-1].distance_to(pipe.pts[0]) > 0.02:
			return false
	return true


# Seats each feeder's end around the collector's mouth, in the order the pipes arrive so that none cross, and eases the last
# stretch of its drawn path over to that seat. Three or more pipes arrive touching, as a triangle or a diamond (Vibrant 4-1
# photo), and the shell draws them together. The overlap between neighbours is an estimate. docs/exhaust_references.md
static func _cluster(layout: ExhaustLayout, collector: ExhaustLayout.Pipe, drawn: Dictionary) -> void:
	var axis := collector.pts[0].direction_to(collector.pts[-1])
	var side := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(axis)
	var order := []
	for index in collector.feeders:
		var pts := layout.pipes[index].pts
		var back := pts[-1]
		for i in range(pts.size() - 2, -1, -1):
			back = pts[i]
			if back.distance_to(pts[-1]) > 1.0:
				break
		var from := back - collector.pts[0]
		order.append([atan2(from.dot(up), from.dot(side)), index])
	order.sort_custom(func(a, b): return a[0] < b[0])
	var n := order.size()
	var stubbed := _stubbed(layout, collector)
	var turn := Vector2.ZERO
	for k in n:
		turn += Vector2.from_angle(order[k][0] - TAU * k / n)
	for k in n:
		var feeder: ExhaustLayout.Pipe = layout.pipes[order[k][1]]
		var angle := turn.angle() + TAU * k / n
		# a secondary slips into its own socket, so the pair sits side by side and arrives straight for the sleeve's length
		var slip := feeder.kind == "secondary"
		var spread := 1.05 if slip else 0.92 / sin(PI / n) # neighbours just bite into each other
		var seat := (side * cos(angle) + up * sin(angle)) * feeder.radii[-1] * spread
		if stubbed:
			continue
		if slip and feeder.pts[0].distance_to(collector.pts[0]) < SLIP_REDRAW: # a car's long secondary keeps its route
			drawn[feeder] = _slip_line(feeder, collector.pts[0] + seat, axis)
			continue
		var fine := [feeder.pts.duplicate(), feeder.outer_radii()]
		var path: PackedVector3Array = fine[0]
		var gone := 0.0
		var previous := path[-1]
		for i in range(path.size() - 1, 0, -1): # never the first point: that is the port or the joint upstream
			gone += previous.distance_to(path[i])
			previous = path[i]
			# over to its seat, and the last bit straight along the collector so the end sits square in the mouth
			var seated := path[i] + seat * (1.0 - smoothstep(0.0, 1.2, gone))
			var straight := 1.0 - smoothstep(0.0, 0.6, gone)
			path[i] = seated.lerp(collector.pts[0] + seat - axis * gone, straight)
		path[-1] += axis * 0.04 # tucked just inside the mouth, so no slot shows between them
		drawn[feeder] = [path, fine[1]]
	if stubbed:
		var across: Array = collector.feeders.map(func(i): return layout.pipes[i])
		across.sort_custom(func(a, b): return a.pts[0].dot(side) < b.pts[0].dot(side))
		for k in 4:
			drawn[across[k]] = _lead_line(across[k], collector.pts[0], side * (-1.0 if k < 2 else 1.0), up, axis, k == 0 or k == 3)


# A full-length 4-1 collector: each pipe turns into its own stub, two over two.
static func _stubbed(layout: ExhaustLayout, collector: ExhaustLayout.Pipe) -> bool:
	return layout.long_merge and collector.feeders.size() == 4 \
			and collector.feeders.all(func(f): return layout.pipes[f].kind == "primary")


# A header pipe turns in well before the merge, so the four run side by side into their stubs. Behind the sump each
# outer pipe then rolls over its inner neighbour, one diameter from it all the way, to sit two over two at the mouth.
static func _lead_line(feeder: ExhaustLayout.Pipe, mouth: Vector3, outward: Vector3, up: Vector3, axis: Vector3, outer: bool) -> Array:
	var r := feeder.outer_radii()[-1]
	var flat := mouth + outward * r * (3.0 if outer else 1.0) * ABREAST
	var pts := feeder.pts
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	var keep := pts.size() - 1
	var gone := 0.0
	while keep > 1 and (gone < minf(LEAD, total * 0.6) or (flat - pts[keep]).dot(axis) < RISE_RUN + 0.3):
		gone += pts[keep].distance_to(pts[keep - 1])
		keep -= 1
	var from := pts[keep]
	var to := flat - axis * RISE_RUN
	var reach := from.distance_to(to) * 0.4
	var lead := from + pts[keep - 1].direction_to(from) * reach
	var path := pts.slice(0, keep)
	var sizes := feeder.outer_radii().slice(0, keep)
	for i in 17:
		path.append(from.bezier_interpolate(lead, to - axis * reach, to, i / 16.0))
	for i in range(1, 9):
		var turn := PI / 2.0 * smoothstep(0.0, 1.0, i / 8.0)
		var close := lerpf(ABREAST, 1.0, smoothstep(0.0, 1.0, i / 8.0))
		var at := mouth - axis * RISE_RUN * (1.0 - i / 8.0) + outward * r * close - up * r * sin(turn)
		if outer:
			at += (outward * cos(turn) + up * sin(turn)) * 2.0 * r * (close + 0.1 * sin(PI * i / 8.0)) # the twist brings them closer than their cross-sections
		path.append(at)
	path.append(path[-1] + axis * 0.04)
	while sizes.size() < path.size():
		sizes.append(feeder.outer_radii()[-1])
	return [path, sizes]


# A secondary leaves its first merge the way the route does and arrives along the collector, in one even bend and then a
# straight run for the socket and spring. It is only about 100 mm long, too short to ease the route's own points.
static func _slip_line(feeder: ExhaustLayout.Pipe, seat: Vector3, axis: Vector3) -> Array:
	var from := feeder.pts[0]
	var to := seat - axis * SLIP_STRAIGHT
	var reach := from.distance_to(to) * 0.4
	var lead := from + from.direction_to(feeder.pts[1]) * reach
	var path := PackedVector3Array()
	for i in 17:
		path.append(from.bezier_interpolate(lead, to - axis * reach, to, i / 16.0))
	for i in range(1, 7):
		path.append(to.lerp(seat + axis * 0.04, i / 6.0))
	var sizes := PackedFloat32Array()
	sizes.resize(path.size())
	sizes.fill(feeder.outer_radii()[-1])
	return [path, sizes]


# The socket each secondary slips into, and the spring that holds it there: one hook welded to the pipe, one to the socket.
func _slip_joint(collector: ExhaustLayout.Pipe, layout: ExhaustLayout, drawn: Dictionary, mat: Material, steel: Material) -> void:
	var axis := collector.pts[0].direction_to(collector.pts[-1])
	for k in collector.feeders.size():
		var feeder: ExhaustLayout.Pipe = layout.pipes[collector.feeders[k]]
		var r := feeder.radii[-1]
		var end: Vector3 = drawn[feeder][0][-1] - axis * 0.04
		# outward from the other socket and turned under, where no engine cover hangs
		var out := ((end - collector.pts[0]).normalized() + Vector3.DOWN).slide(axis).normalized()
		var socket := MeshInstance3D.new()
		socket.name = "SlipSocket%d" % k
		socket.mesh = _tube(PackedVector3Array([end - axis * SLIP_DEPTH, end]), PackedFloat32Array([r + SLIP_WALL, r + SLIP_WALL]),
				false, SLIP_WALL)
		socket.material_override = mat
		add_child(socket)
		_weld(end - axis * SLIP_DEPTH, r + SLIP_WALL, steel, "SlipMouth%d" % k, axis)
		_sprung_hooks(end - axis * (SLIP_DEPTH + 0.14), axis, out, r, r + SLIP_WALL, "CollectorSpring%d" % k, steel)


# The baffle insert: a narrow tube up the outlet, a washer closing the gap round it, and the screw that holds it in.
func _db_killer(tail: ExhaustLayout.Pipe, steel: Material) -> void:
	var end := tail.pts[-1]
	var axis := tail.pts[-2].direction_to(end)
	var bore := tail.radii[-1]
	var outer := tail.shell_radii[-1] - WALL
	var side := axis.cross(Vector3.RIGHT).normalized()
	for part in [["DbKiller", end - axis * 0.5, end + axis * 0.08, bore + WALL, WALL],
			["DbKillerFlange", end - axis * 0.01, end + axis * 0.03, outer, outer - bore],
			["DbKillerScrew", end + axis * 0.02 + side * (bore + outer) * 0.5, end + axis * 0.05 + side * (bore + outer) * 0.5, 0.035, 0.0]]:
		var mesh := MeshInstance3D.new()
		mesh.name = "%s%d" % [part[0], get_child_count()] if has_node(part[0]) else part[0]
		mesh.mesh = _tube(PackedVector3Array([part[1], part[2]]), PackedFloat32Array([part[3], part[3]]), false, part[4])
		mesh.material_override = steel
		add_child(mesh)


# A spring 22 mm long standing just clear of the tube, hooked to it at both ends: `under` and `over` are the tube's radius
# at the first and second hook.
func _sprung_hooks(at: Vector3, axis: Vector3, out: Vector3, under: float, over: float, spring_name: String,
		steel: Material) -> void:
	var coil := under * 0.2
	var stand := over + coil + 0.012
	_spring(at + out * stand, axis, coil, spring_name, steel)
	for end in 2:
		var radius := under if end == 0 else over
		var hook := MeshInstance3D.new()
		hook.name = "%sHook%d" % [spring_name, end]
		var root := at + axis * (0.22 * end) + out * radius * 0.96
		var tip := at + axis * (0.22 * end) + out * stand
		hook.mesh = _tube(PackedVector3Array([root, tip + out * 0.012]), PackedFloat32Array([0.018, 0.018]), false)
		hook.material_override = steel
		add_child(hook)


static func _ring_at(centre: Vector3, axis: Vector3, radius: float) -> PackedVector3Array:
	var turn := Quaternion(Vector3.FORWARD, axis)
	var ring := PackedVector3Array()
	for k in SEGMENTS:
		ring.append(centre + turn * (Vector3(cos(TAU * k / SEGMENTS), sin(TAU * k / SEGMENTS), 0.0) * radius))
	return ring


# A welded merge: round tubes that lean into each other, with a crease between neighbours, ending in the round outlet.
static func _merge_collector(pipe: ExhaustLayout.Pipe, drawn: Dictionary, layout: ExhaustLayout, mouth: float, inset: float) -> ArrayMesh:
	var axis := pipe.pts[0].direction_to(pipe.pts[-1])
	var seats: Array[Vector3] = []
	for index in pipe.feeders:
		seats.append(drawn[layout.pipes[index]][0][-1] - pipe.pts[0])
	# how far in the tube centres move over the merge (1.56 diameters across the outlet end of three or more)
	var close := 1.0
	for seat in seats:
		close = minf(close, mouth * 0.56 / maxf(seat.slide(axis).length(), 0.001))
	var turn := Quaternion(Vector3.FORWARD, axis)
	var around := SEGMENTS * 3
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous := PackedVector3Array()
	for j in 13:
		var t := j / 12.0
		var ring := PackedVector3Array()
		var outs := PackedVector3Array()
		var reaches := PackedFloat32Array()
		for k in around:
			var out := turn * Vector3(cos(TAU * k / around), sin(TAU * k / around), 0.0)
			var reach := 0.0
			for seat in seats:
				var centre_of_tube := seat.slide(axis) * lerpf(1.0, close, smoothstep(0.0, 0.85, t))
				var along := out.dot(centre_of_tube)
				var miss := centre_of_tube.length_squared() - along * along
				if miss < mouth * mouth:
					reach = maxf(reach, along + sqrt(mouth * mouth - miss))
			var radius := lerpf(reach, pipe.radii[-1], smoothstep(0.45, 1.0, t)) - inset
			ring.append(pipe.pts[0].lerp(pipe.pts[-1], t) + out * radius)
			outs.append(out)
			reaches.append(radius + inset)
		if j > 0:
			for k in around:
				var next := (k + 1) % around
				var quad := [previous[k], previous[next], ring[k], ring[next]]
				for v in ([0, 2, 1, 1, 2, 3] if inset > 0.0 else [0, 1, 2, 1, 3, 2]):
					surface.add_vertex(quad[v])
		if inset == 0.0 and (j == 0 or j == 12): # the wall's edge at the mouth and the outlet
			var centre := pipe.pts[0].lerp(pipe.pts[-1], t)
			surface.set_smooth_group(-1) # the rim is flat: smoothing it into the skin leaves a ragged bright edge
			for k in around:
				var next := (k + 1) % around
				# worked out as the bore mesh works them out, so the two meet exactly
				var inner := [centre + outs[k] * (reaches[k] - WALL), centre + outs[next] * (reaches[next] - WALL)]
				var rim := [ring[k], ring[next], inner[0], inner[1]]
				for v in ([0, 2, 1, 1, 2, 3] if j == 0 else [0, 1, 2, 1, 3, 2]):
					surface.add_vertex(rim[v])
			surface.set_smooth_group(0)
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
func _add_pipe_mesh(pipe: ExhaustLayout.Pipe, mesh: Mesh, mat: Material, suffix := "",
		heat_path := PackedVector3Array()) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Pipe_%s%s" % [str(pipe.name).replace(" ", ""), suffix]
	mi.mesh = mesh
	mi.material_override = mat
	var section: HeatedSection = _heat_by_pipe.get(pipe)
	if section != null and section.surface != null and heat_path.size() > 1:
		mi.mesh = _with_heat_coordinates(mesh, heat_path)
		section.meshes.append(mi)
	if suffix.is_empty():
		mi.set_meta(&"appearance_part", "muffler" if pipe.kind == "muffler" else "pipes")
	add_child(mi)


# Add a distance coordinate to the existing shell, preserving its vertices,
# normals, and base material. Project against the swept path, including bends.
static func _with_heat_coordinates(mesh: Mesh, path: PackedVector3Array) -> ArrayMesh:
	var offsets := PackedFloat32Array([0.0])
	for i in range(1, path.size()):
		offsets.append(offsets[-1] + path[i - 1].distance_to(path[i]))
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv2 := PackedVector2Array()
	uv2.resize(vertices.size())
	for v in vertices.size():
		var nearest := INF
		var distance := 0.0
		for i in range(1, path.size()):
			var point := Geometry3D.get_closest_point_to_segment(vertices[v], path[i - 1], path[i])
			var error := vertices[v].distance_squared_to(point)
			if error < nearest:
				nearest = error
				distance = offsets[i - 1] + path[i - 1].distance_to(point)
		uv2[v] = Vector2(clampf(distance / maxf(offsets[-1], 0.0001), 0.0, 1.0), 0.0)
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	var shell := ArrayMesh.new()
	shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return shell


# The part of a pipe between two distances along it, with its radii.
static func _stretch(path: PackedVector3Array, sizes: PackedFloat32Array, span: Vector2) -> Array:
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	var run := 0.0
	for i in range(1, path.size()):
		var step := path[i - 1].distance_to(path[i])
		var from := maxf(span.x - run, 0.0)
		var to := minf(span.y - run, step)
		if to - from > 0.001:
			for at in ([from, to] if points.is_empty() else [to]):
				points.append(path[i - 1].lerp(path[i], at / step))
				radii.append(lerpf(sizes[i - 1], sizes[i], at / step))
		run += step
	return [points, radii]


# The flange a header bolts to the head with, with its crush gasket and two studs. A real one is an 8-10 mm steel plate
# the tube is welded through, and the pipe's own radius sets its size: ESTIMATE the plate at 1.9x the tube radius.
#   port  the exhaust port, i.e. pipe.pts[0]
#   dir   the direction the pipe leaves the port in
func _flange(port: Vector3, dir: Vector3, radius: float, plate_name: String, steel: Material, dark: Material, r1m := false) -> void:
	var node := Node3D.new()
	node.name = plate_name
	# seated on the port face, not straddling it: a flat plate centred on a round head has half of itself in the casting
	var gasket_thickness := 0.025
	node.position = port + dir * gasket_thickness
	add_child(node)
	if r1m: # shortcut: another muffler on an R1M still gets the plain flange, off its studs; pass the head's studs in then
		HeadR1M.exhaust_flange(node, dir, radius, steel, dark)
	# A washer, not a disc. A solid plate across the port caps the pipe, and the header then reads as a blank rod: the
	# bore has to be the pipe's own, so the eye goes through the flange and down the primary.
	var plate := _tube(PackedVector3Array([Vector3.ZERO, dir * 0.10]),
		PackedFloat32Array([radius * 1.25, radius * 1.25]), false, radius * 0.27)
	if not r1m:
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
	if r1m:
		return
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
func _clamp(at: Vector3, toward: Vector3, radius: float, mat: Material, width := 0.1, clamp_name := "Clamp", strap_scale := 1.0) -> void:
	var dir := (toward - at).normalized()
	# The band sits outside the existing pipe. A capped cylinder closes
	# the gas path with a bright disc when viewed through the outlet.
	var outer := radius * strap_scale * 1.12
	var mesh := _tube(PackedVector3Array([Vector3.DOWN*width*0.5, Vector3.UP*width*0.5]),
			PackedFloat32Array([outer,outer]), false, outer - radius + WALL)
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
		# The outlet liner has its own depth-dependent finish.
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

	# the inner skin is a separate mesh (_tube(..., liner_only)), with its own material;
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
	# the face a viewer sees must be the side its normals point to: with culling off Godot turns the normal of a back face
	# round, which lit every tube from underneath
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var face := (verts[indices[i + 2]] - verts[a]).cross(verts[indices[i + 1]] - verts[a])
		if face.dot(normals[a] + normals[indices[i + 1]] + normals[indices[i + 2]]) < 0.0:
			var swap := indices[i + 1]
			indices[i + 1] = indices[i + 2]
			indices[i + 2] = swap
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


static func _outlet_material(lip: Vector3, previous: Vector3, radius: float, exposure := 1.0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/model/pipe/outlet_liner.gdshader")
	material.set_shader_parameter("lip", lip)
	material.set_shader_parameter("axis", previous.direction_to(lip))
	material.set_shader_parameter("radius", maxf(radius,0.0001))
	material.set_shader_parameter("exposure", exposure)
	return material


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
