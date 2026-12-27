extends RefCounted

# The main frame, one entry in TYPES per kind. The side views were traced off the photos listed in docs/frame_references.md and
# laid onto the bike by the two points every photo shows, the steering head and the swingarm pivot. A traced point is (u, v):
# u runs from the pivot (0) to the head (1), v is square to that line, up and rearward, both as shares of the pivot-to-head
# distance. The makers publish almost no sizes, so every section and position here is ESTIMATE unless the reference notes say otherwise.
# 1 unit = 100 mm.

const RearSuspension := preload("res://scripts/model/bike/rear_suspension.gd")
const Seat := preload("res://scripts/model/bike/seat.gd")

const TUBE := 0.15
const BRACE := 0.1
const HEAD_X := 0.2 # members end inside the head tube
const SHOULDER_OUT := 0.1 # how far outside the pivot plates the rear legs land
const SHOULDER_SHARE := 0.45 # of the way from there out to the engine's width: the spars stay wide and the plates slope in under them
const LEG_RISE := 2.7 # the rear leg's top above the pivot, above every monoshock's top eye
const SHOCK_RISE := {"link": 2.3, "frame_rocker": 2.3, "horizontal_back_link": 1.4, "twin_shock": 3.0} # the shock's frame end above the pivot, as RearSuspension builds it
const CASE_RISE := 1.2 # the crankcase covers, the widest part of an engine, end this far above the countershaft
const SAMPLES := 6 # stations between two traced points
const RAMP := 1.4 # how far before a cam tunnel the frame starts bending out to pass it

const BLACK := Color(0.10, 0.10, 0.11)
const ALU := Color(0.62, 0.63, 0.65)
# spar: [top edge, bottom edge] pairs, rear end left open for the pivot shoulder. tube / brace: traced lines. "B" is the top of the
# rear leg, "K" where that leg turns in to "S", the pivot shoulder, "M" the front engine mount, "H+" and "H-" the ends of the head tube.
const TYPES := {
	# Honda CBR1000RR-R: cast and pressed aluminium, a triangular window ahead of the engine mount
	"twin_spar": {"color": ALU, "thick": 0.36,
		"spar": [["H+", "H0"], [Vector2(0.96, 0.133), Vector2(0.95, 0.045)], [Vector2(0.79, 0.207), Vector2(0.775, 0.055)],
			[Vector2(0.73, 0.222), Vector2(0.72, 0.143)], [Vector2(0.66, 0.24), Vector2(0.655, 0.156)], [Vector2(0.57, 0.26), Vector2(0.57, 0.157)],
			[Vector2(0.475, 0.27), Vector2(0.46, 0.10)], [Vector2(0.38, 0.273), Vector2(0.375, 0.128)], [Vector2(0.29, 0.272), Vector2(0.277, 0.155)],
			[Vector2(0.17, 0.27), Vector2(0.173, 0.17)]],
		"arms": [
			[["H0", "H-"], [Vector2(0.81, 0.08), Vector2(0.81, -0.141)], [Vector2(0.695, -0.015), Vector2(0.68, -0.183)], [Vector2(0.60, 0.013), "M-"]],
			[[Vector2(0.475, 0.15), Vector2(0.57, 0.165)], [Vector2(0.475, 0.095), Vector2(0.62, 0.09)], [Vector2(0.537, 0.02), Vector2(0.66, 0.0)], ["Mr", "Mf"]]]},
	# Yamaha Deltabox: pressed aluminium, deep at the head, no window
	"deltabox": {"color": ALU, "thick": 0.32,
		"spar": [["H+", "H-"], [Vector2(0.88, 0.17), Vector2(0.82, -0.06)], [Vector2(0.74, 0.215), Vector2(0.67, 0.0)],
			[Vector2(0.58, 0.24), Vector2(0.52, 0.06)], [Vector2(0.38, 0.245), Vector2(0.35, 0.095)], [Vector2(0.19, 0.225), Vector2(0.21, 0.11)]],
		"arms": [[[Vector2(0.72, 0.07), Vector2(0.84, 0.0)], [Vector2(0.66, -0.06), Vector2(0.76, -0.12)], ["Ma", "Mb"]]]},
	# Yamaha YZF-R1 / R1M, 2015 on: traced off the bare 2015 R1, scaled by its wheelbase. "mount" is the front engine bolt there,
	# "foot" how far ahead of the pivot the spar's rear end reaches, in units; "rear" its half width there, off the 2020 R1M's top view
	"deltabox_r1": {"color": ALU, "thick": 0.32, "rear": 1.45, "mount": Vector2(0.607, -0.167), "foot": 0.20,
		"spar": [["H+", "H-"], [Vector2(0.936, 0.223), Vector2(0.808, -0.032)], [Vector2(0.786, 0.251), Vector2(0.627, 0.053)],
			[Vector2(0.617, 0.266), Vector2(0.499, 0.074)], [Vector2(0.432, 0.279), Vector2(0.396, 0.152)], [Vector2(0.300, 0.285), Vector2(0.295, 0.176)],
			[Vector2(0.176, 0.299), Vector2(0.215, 0.178)], [Vector2(0.092, 0.279), Vector2(0.156, 0.166)]],
		"arms": [[[Vector2(0.559, 0.087), Vector2(0.815, -0.010)], [Vector2(0.543, -0.007), Vector2(0.742, -0.090)],
			[Vector2(0.572, -0.090), Vector2(0.669, -0.160)], [Vector2(0.573, -0.180), Vector2(0.621, -0.200)]]]},
	# Honda CBR250 FOUR: constant-section extruded beams, 75 mm deep in Honda's brochure
	"beam": {"color": ALU, "thick": 0.30, "depth": 0.75,
		"line": [Vector2(0.97, 0.0), Vector2(0.84, 0.05), Vector2(0.68, 0.12), Vector2(0.50, 0.175), Vector2(0.34, 0.20)],
		"arms": [[[Vector2(0.62, 0.10), Vector2(0.72, 0.08)], ["Mr", "Mf"]]]},
	# Kawasaki H2 / H2R: large-tube trellis
	"trellis": {"color": Color(0.16, 0.62, 0.13), "leg": 0.17,
		"top": ["H+", Vector2(0.81, 0.25), Vector2(0.655, 0.355), Vector2(0.44, 0.35), Vector2(0.29, 0.385), "B"],
		"tubes": [["H-", Vector2(0.82, -0.08), "M"]],
		"braces": [[Vector2(0.655, 0.355), Vector2(0.80, -0.07)], [Vector2(0.755, 0.29), Vector2(0.52, 0.07)], ["M", Vector2(0.52, 0.07)],
			[Vector2(0.44, 0.35), Vector2(0.56, 0.20), Vector2(0.52, 0.07)], [Vector2(0.52, 0.07), Vector2(0.36, 0.36)], [Vector2(0.52, 0.07), "L"]],
		"nodes": [Vector2(0.52, 0.07), "B"]},
	# Kawasaki ZX-25R: a trellis ahead of a deep pressed plate that runs down to the pivot
	"trellis_plate": {"color": BLACK, "plate": Vector2(0.40, 0.20),
		"top": ["H+", Vector2(0.75, 0.18), Vector2(0.55, 0.25), Vector2(0.38, 0.25), "B"],
		"tubes": [["H-", Vector2(0.82, -0.09), Vector2(0.62, -0.02), "P"], [Vector2(0.72, -0.06), Vector2(0.62, -0.10), "M"]],
		"braces": [[Vector2(0.88, 0.13), Vector2(0.80, -0.08)], [Vector2(0.80, -0.08), Vector2(0.68, 0.205)], [Vector2(0.68, 0.205), Vector2(0.60, -0.01)],
			[Vector2(0.60, -0.01), Vector2(0.50, 0.25)]]},
	# Honda CBR250RR and CBR150R K45: a slim truss with a pressed front hanger
	"truss": {"color": BLACK, "tube": 0.125, "plate": Vector2(0.30, 0.19),
		"top": ["H+", Vector2(0.78, 0.135), Vector2(0.54, 0.19), "B"],
		"tubes": [["H-", Vector2(0.78, -0.03), Vector2(0.54, 0.035), "P"]],
		"braces": [[Vector2(0.90, 0.10), Vector2(0.82, -0.045)], [Vector2(0.82, -0.045), Vector2(0.70, 0.15)], [Vector2(0.70, 0.15), Vector2(0.60, 0.02)],
			[Vector2(0.60, 0.02), Vector2(0.48, 0.195)], [Vector2(0.48, 0.195), "P"]],
		"arms": [[[Vector2(0.70, 0.01), Vector2(0.82, -0.03)], [Vector2(0.64, -0.08), Vector2(0.73, -0.13)], ["Ma", "Mb"]]]},
	# CBR250RR MC51 only: the press-kit steel tube truss has more triangulation and a longer braced tail than the
	# generic CBR150R truss. Traced by eye from docs/reference_images/frame/honda_cbr250rr/factbook_p08_img0.jpeg.
	"truss_cbr250rr": {"color": BLACK, "tube": 0.125, "plate": Vector2(0.30, 0.19), "tail_brace": true,
		"top": ["H+", Vector2(0.80, 0.16), Vector2(0.62, 0.21), Vector2(0.42, 0.24), "B"],
		"tubes": [["H-", Vector2(0.80, -0.03), Vector2(0.62, 0.03), "P"]],
		"braces": [[Vector2(0.90, 0.10), Vector2(0.82, -0.045)], [Vector2(0.82, -0.045), Vector2(0.72, 0.18)], [Vector2(0.72, 0.18), Vector2(0.62, 0.02)],
			[Vector2(0.62, 0.02), Vector2(0.52, 0.21)], [Vector2(0.52, 0.21), Vector2(0.44, 0.04)], [Vector2(0.44, 0.04), Vector2(0.36, 0.24)],
			[Vector2(0.36, 0.24), "P"]],
		"arms": [[[Vector2(0.70, 0.01), Vector2(0.82, -0.03)], [Vector2(0.64, -0.08), Vector2(0.73, -0.13)], ["Ma", "Mb"]]]},
	# Yamaha RD350 YPVS: the classic twin-loop steel cradle
	"double_cradle": {"color": BLACK, "cradle": true, "leg": 0.13, "tube": 0.13,
		"top": ["H+", Vector2(0.79, 0.08), Vector2(0.48, 0.14), "B"],
		"braces": [["H-", Vector2(0.72, 0.09)]]},
	# Harley-Davidson Sportster: one backbone over the engine, twin downtubes
	"backbone_cradle": {"color": BLACK, "cradle": true, "backbone": true, "leg": 0.14, "tube": 0.11},
	# Kawasaki Ninja 150: rectangular perimeter spars and a cradle under the engine
	"perimeter_cradle": {"color": BLACK, "cradle": true, "tube": 0.11, "thick": 0.26, "depth": 0.6,
		"line": [Vector2(1.0, 0.04), Vector2(0.90, 0.11), Vector2(0.78, 0.14), Vector2(0.55, 0.16), Vector2(0.40, 0.17), Vector2(0.26, 0.17)]},
	# Kawasaki Ninja 300: bent main tubes with a gusseted head; the engine closes the diamond
	"diamond": {"color": BLACK, "tube": 0.17, "leg": 0.17,
		"top": ["H0", Vector2(0.80, 0.10), Vector2(0.66, 0.125), Vector2(0.50, 0.12), "B"],
		"tubes": [[Vector2(0.80, 0.09), Vector2(0.66, -0.06), "M"]],
		"arms": [[["H+", "H-"], [Vector2(0.88, 0.08), Vector2(0.86, 0.0)]]],
		"braces": [[Vector2(0.62, 0.12), "M"]]},
	# Yamaha MT-07: straight twin upper tubes, a second pair looping down to the front mount and back up
	"backbone": {"color": BLACK, "tube": 0.16, "leg": 0.16,
		"top": ["H+", Vector2(0.62, 0.17), Vector2(0.36, 0.22), "B"],
		"tubes": [["H-", Vector2(0.80, -0.13), "M", Vector2(0.50, 0.02), Vector2(0.44, 0.20)]]},
	# Ducati 1199: a closed box, which is also the airbox, bolted to the cylinder heads
	"monocoque": {"color": ALU, "thick": 0.30, "leg": 0.12, "box": true},
	# Ducati Panigale V4 "Front Frame": a short casting; the engine carries the rest
	"front_frame": {"color": Color(0.33, 0.33, 0.35), "thick": 0.34, "leg": 0.12,
		"spar_to_heads": [["H+", "H-"], [Vector2(0.86, 0.16), Vector2(0.84, -0.09)], [Vector2(0.72, 0.17), Vector2(0.70, -0.02)],
			[Vector2(0.60, 0.165), Vector2(0.58, 0.05)], ["Hr", "Hs"]],
		"arms": [[[Vector2(0.70, 0.04), Vector2(0.86, -0.04)], [Vector2(0.65, -0.07), Vector2(0.74, -0.14)], ["Ma", "Mb"]]]},
}

var _parent: Node3D
var _paint: StandardMaterial3D
var _steel: Material
var _head: Vector3
var _pivot: Vector3
var _waist: float
var _rear: float # half width at the spars' rear end, the waist unless the type narrows behind the cylinders
var _shoulder: float
var _airbox: AABB # empty where the airbox is not drawn
var _seat: Dictionary # Seat.plan(), empty without a tank
var _body: PackedScene # the preset's authored body, null when the seat is generated
var _twin := false # twin rear shocks
var _traced := false # the R1M's frame, whose seat and tank bolt on where the photos show it
var _tail_brace := false # the CBR250RR tail carries a diagonal stay from the lower frame to the seat rail
var _marks := {} # the named points, on the +X side
var _shell := PackedVector3Array() # the drawn tank's triangles, empty when there is no tank to touch


# The closed cam-chain tunnels stand out of the engine's side, some where a frame narrows to the pivot. Filled by engine_boxes().
# Each is [box in the bike's space, bike to part, box in the part]: a tunnel leans with its cylinder, so its upright box is far too big.
static var _tunnels: Array = []
static var _crankcase := PackedVector3Array() # its triangles, in bike space
static var _castings: Array = [] # the cylinder castings, each [part to bike, size]: what a front mount's lug grows from


# The engine's parts as boxes in the bike's space, for the frame to hug.
static func engine_boxes(engine: EngineModel) -> Array[AABB]:
	var boxes: Array[AABB] = []
	_tunnels = []
	_castings = []
	_crankcase = PackedVector3Array()
	for node in engine.find_children("Casting", "CSGBox3D", true, false):
		if str(node.get_parent().name).begins_with("CylinderCover") or str(node.get_parent().name).ends_with("CylinderCasting"):
			_castings.append([(node as CSGBox3D).global_transform, (node as CSGBox3D).size])
	for node in engine.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.mesh != null:
			boxes.append(part.global_transform * part.get_aabb())
			if part.name == "CrankcaseCover":
				_crankcase = part.global_transform * part.mesh.get_faces()
			if str(part.name).begins_with("TimingTunnel"):
				_tunnels.append([boxes[-1], part.global_transform.affine_inverse(), part.get_aabb()])
	# a tunnel and the chain gear inside it don't set the frame's width: the frame bends round them locally
	return boxes.filter(func(box: AABB) -> bool:
		return not _tunnels.any(func(tunnel: Array) -> bool: return (tunnel[0] as AABB).grow(0.05).encloses(box)))


# `at`, moved out far enough that a member of this radius passes outside every cam tunnel.
static func _past_tunnels(at: Vector3, radius: float) -> Vector3:
	var side := -1.0 if at.x < 0.0 else 1.0
	var out := absf(at.x)
	for tunnel in _tunnels:
		var box: AABB = tunnel[0]
		var outer := box.end.x if side > 0.0 else -box.position.x
		var inner := box.position.x if side > 0.0 else -box.end.x
		if outer <= 0.0 or out + radius < inner: # the other side of the engine, or well inboard of it
			continue
		var own: AABB = tunnel[2]
		var local: Vector3 = (tunnel[1] as Transform3D) * Vector3(box.get_center().x, at.y, at.z)
		var away := Vector2(maxf(maxf(own.position.y - local.y, local.y - own.end.y) - radius, 0.0),
			maxf(maxf(own.position.z - local.z, local.z - own.end.z) - radius, 0.0)).length()
		if away < RAMP:
			out = maxf(out, lerpf(outer + radius + 0.08, out, smoothstep(0.0, RAMP, away)))
	return Vector3(out * side, at.y, at.z)


# Where the crankcase's back starts, going forward from `z` at this half width between two heights; INF where it is not that wide.
static func _case_behind(half: float, low: float, high: float, z: float) -> float:
	var nearest := INF
	for i in range(0, _crankcase.size(), 3):
		for k in 5:
			for side: int in [-1, 1]:
				var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(side * half, lerpf(low, high, k / 4.0), z), Vector3.BACK, _crankcase[i], _crankcase[i + 1], _crankcase[i + 2])
				if hit != null:
					nearest = minf(nearest, (hit as Vector3).z)
	return nearest


# The widest of those boxes between two heights that reaches back past `behind_z`; 0 where there is none.
static func _half_width(boxes: Array[AABB], low: float, high: float, behind_z := INF) -> float:
	var half := 0.0
	for box in boxes:
		if box.end.y > low and box.position.y < high and box.position.z < behind_z:
			half = maxf(half, maxf(box.end.x, -box.position.x))
	return half


# Builds the frame and returns what the rear shock bolts to: {"half": half width there, "z": Callable(y),
# "shoulder": half width at the pivot plates, "foot_front": how far ahead of the pivot its feet reach}.
# `width`: the frame's half width outside the engine's covers. `tank_bottom` may be infinite when there is no tank.
static func build(host: Node3D, chassis: Node3D, kind: String, color: Color, pivot: Vector3, pivot_half: float, width: float,
		engine_bounds: AABB, tank_bottom: Vector3, steel: Material) -> Dictionary:
	var frame := new()
	frame._airbox = host.airbox
	frame._seat = host.seat
	frame._body = Drivetrain._preset_scene(host.seat_id, "body") if not Seat.STYLES.has(Seat.chosen_style(host.seat_style)) else null
	var shell: MeshInstance3D = host.get_parent().find_child("TankShell", true, false) if host.get_parent() != null else null
	if shell != null and shell.mesh != null:
		for vertex in shell.mesh.get_faces():
			frame._shell.append(shell.global_transform * vertex)
	frame._twin = host._running_gear.rear_suspension == "twin_shock"
	return frame._build(host, chassis, TYPES[kind], color, pivot, pivot_half, width, engine_bounds, tank_bottom, steel)


func _build(host: Node3D, chassis: Node3D, type: Dictionary, color: Color, pivot: Vector3, pivot_half: float, width: float,
		engine_bounds: AABB, tank_bottom: Vector3, steel: Material) -> Dictionary:
	_parent = chassis
	_steel = steel
	_traced = type.has("mount")
	_tail_brace = type.get("tail_brace", false)
	_pivot = pivot
	_head = BikeForks.steer_point(host, -0.24)
	var alu: bool = type.color == ALU
	_paint = Materials.custom(color, 0.42 if alu else 0.35, 0.45 if alu else 0.15)
	preload("res://scripts/model/wear.gd").apply(_paint, "steel" if alu else "paint")
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	# above the covers an engine is about three quarters as wide; never inside the tank, though
	var thick_half: float = type.get("thick", 0.24) * 0.5
	var clear: float = maxf(thick_half, type.get("tube", TUBE)) + 0.04
	# above the crankcase covers, which the frame goes over
	var above := _half_width(host.engine_boxes, pivot.y - 0.15 + CASE_RISE, INF) # the pivot sits 0.15 above the crank
	# hug the engine, never wider than the covers' share
	var covers := maxf(width * 0.8, 1.35)
	_waist = clampf(above + clear, 1.2, covers) if above > 0.0 else covers
	_rear = minf(type.rear, _waist) if type.has("rear") and Presets.oe_parts(host.seat_id).get("narrow_tail_frame", false) else _waist # another engine is wider there
	var shoulder := lerpf(pivot_half + SHOULDER_OUT, _rear, SHOULDER_SHARE)
	_shoulder = shoulder
	var leg_top := LEG_RISE + (0.5 if host._running_gear.rear_suspension == "twin_shock" else 0.0)
	var front_z: float = engine_bounds.end.z if engine_bounds.has_volume() else pivot.z + 3.2
	var mount := Vector3(_waist, pivot.y + CASE_RISE + 0.35, front_z - 0.1)
	if type.has("mount"):
		mount = _at(type.mount)
	var heads := Vector3(_waist, tank_bottom.y - 0.75 if tank_bottom.is_finite() else pivot.y + 3.0, pivot.z + 1.7)
	var in_head := Vector3(HEAD_X, 0, 0)
	var plate_z: float = pivot.z - (host._running_gear.pivot_plate_setback + 0.1 if host._running_gear.pivot_plate_setback > 0.0 else 0.0)
	_marks = {
		"H+": BikeForks.steer_point(host, 0.12) + in_head, "H0": BikeForks.steer_point(host, -0.24) + in_head, "H-": BikeForks.steer_point(host, -0.6) + in_head,
		"S": Vector3(shoulder, pivot.y + RearSuspension.SHOULDER_RISE, plate_z),
		"K": Vector3(_narrowed(0.35), pivot.y + RearSuspension.SHOULDER_RISE + 0.2, lerpf(plate_z, pivot.z, 0.3) - 0.2),
		"L": Vector3(_narrowed(0.75), pivot.y + lerpf(RearSuspension.SHOULDER_RISE, leg_top, 0.45), lerpf(plate_z, pivot.z, 0.45)),
		"P": Vector3(_narrowed(0.85), pivot.y + lerpf(RearSuspension.SHOULDER_RISE, leg_top, 0.6), pivot.z + 0.25),
		"B": Vector3(_rear, pivot.y + leg_top, pivot.z),
		"M": mount,
		"M-": mount + Vector3(0, -0.22, 0.05),
		"Ma": mount + Vector3(0, 0.05, -0.29), "Mb": mount + Vector3(0, -0.29, 0.05), "Mr": mount + Vector3(0, -0.2, -0.22), "Mf": mount + Vector3(0, -0.2, 0.2),
		"Hr": heads + Vector3(0, 0.16, 0), "Hs": heads + Vector3(0, -0.2, 0),
	}
	for mark: String in ["K", "L", "P", "B"]:
		var at: Vector3 = _marks[mark]
		var need := _half_width(host.engine_boxes, at.y - 0.8, at.y + 1.0, at.z + 0.3)
		_marks[mark].x = clampf(need + clear, at.x, maxf(at.x, _rear)) if need > 0.0 else at.x
	var tube: float = type.get("tube", TUBE)
	var thick: float = type.get("thick", 0.24)
	var leg: float = type.get("leg", 0.0)
	var box_end := Vector3.ZERO
	var leg_line := [_marks.B, _marks.K, _marks.S] # what the rear shock's top mount bolts to, top to bottom
	if type.has("box"):
		box_end = _monocoque(tank_bottom, front_z, thick)
		mount = Vector3.INF
	for side: int in [-1, 1]:
		var top: Array = type.get("top", [])
		if type.has("spar") or type.has("line"):
			var rows: Array = _beam_rows(type.line, type.depth) if type.has("line") else type.spar.map(func(row): return row.map(_at))
			top = rows.map(func(row): return row[0])
			_marks.B = rows[-1][0].lerp(rows[-1][1], 0.5)
			_marks.L = _marks.K + Vector3(0, 0.15, -0.2)
			var foot: Vector3 = _marks.S
			var ahead := 0.1 if host._running_gear.pivot_plate_setback > 0.0 else 0.5 # a set-back pivot keeps clear of the airbox
			ahead = type.get("foot", ahead - 0.25) + 0.25
			var knee: Vector3 = _marks.K + Vector3(0.0, 0.0, ahead)
			var toe := foot + Vector3(0.0, -0.04, type.get("foot", minf(ahead, 0.35)))
			var case_z := _case_behind(foot.x - thick * 0.5, toe.y, knee.y, minf(foot.z, _marks.K.z)) - 0.08
			knee.z = minf(knee.z, case_z)
			toe.z = minf(toe.z, case_z)
			rows.append([_marks.K + Vector3(0.0, 0.3, -0.45), knee])
			rows.append([foot + Vector3(0.0, -0.04, -0.62), toe])
			leg_line = rows.map(func(row): return _at(row[0]).lerp(_at(row[1]), 0.5))
			_plate("FrameSpar%d" % side, rows, thick, side)
		elif type.has("spar_to_heads"):
			var rows: Array = type.spar_to_heads.map(func(row): return row.map(_at))
			top = rows.map(func(row): return row[0])
			_plate("FrameSpar%d" % side, rows, thick, side)
			_bolt("FrameHeadBolt%d" % side, heads, side)
		elif type.has("box"):
			top = [box_end, _marks.Hr]
			_plate("FrameSpar%d" % side, [[box_end + Vector3(0, 0.0, 0.2), box_end + Vector3(0, -0.9, 0.2)],
				[_marks.Hr, _marks.Hs]], thick, side)
			_bolt("FrameHeadBolt%d" % side, heads, side)
		elif not top.is_empty():
			_tube("FrameTop%d" % side, top, tube, side)
		if leg > 0.0:
			_tube("FrameDown%d" % side, ["B", "K", "S"], leg, side)
		if type.has("plate"):
			var foot: Vector3 = _marks.S
			var lead := _at(type.plate)
			_plate("FramePlate%d" % side, [[_marks.B + Vector3(0, 0.1, -0.15), lead],
				[_marks.L + Vector3(0, 0.1, -0.4), _marks.L + Vector3(0, 0.1, 0.42)], [foot + Vector3(0, -0.04, -0.3), foot + Vector3(0, -0.04, 0.1)]], 0.14, side)
		for i in type.get("tubes", []).size():
			_tube("FrameLower%d_%d" % [i, side], type.tubes[i], tube * 0.92, side)
		for i in type.get("braces", []).size():
			_tube("FrameBrace%d_%d" % [i, side], type.braces[i], minf(BRACE, tube), side)
		for i in type.get("arms", []).size():
			if not type.has("box"):
				_plate("FrameArm%d_%d" % [i, side], type.arms[i].map(func(row): return row.map(_at)), thick * 0.8, side)
		for i in type.get("nodes", []).size():
			var at := _past_tunnels(_side(_at(type.nodes[i]), side), 0.24)
			BikeChassis.add_member(chassis, "FrameBoss%d_%d" % [i, side], at - Vector3(0.17, 0, 0), at + Vector3(0.17, 0, 0), 0.24, _paint)
			_flat_ends(chassis.get_node("FrameBoss%d_%d" % [i, side]))
		if type.has("cradle"):
			_cradle(host, tube, engine_bounds, side)
		elif mount.is_finite() and not type.has("mount"): # FrameR1M builds the traced one, once the legs stand
			_bolt("FrameMountBolt%d" % side, mount + Vector3(0, -0.05, 0), side)
			_mount_lug(mount + Vector3(0, -0.05, 0), side)
		if type.has("backbone"):
			var over := tank_bottom.y - (0.1 if _twin else 0.14) if tank_bottom.is_finite() else pivot.y + 3.6
			if _airbox.has_volume():
				over = maxf(over, _airbox.end.y + tube + 0.12) # the spine passes over the air cleaner's lid
			var back := Vector3(0.0, over, pivot.z + 0.1)
			top = [back + Vector3(0, 0, 3.0), back]
			if side > 0:
				_line("FrameTop1", [_head + Vector3(0, 0.3, 0), Vector3(0, over, minf(_head.z - 0.15, front_z + 0.8)), top[0] + Vector3(0, 0, -0.6), back], tube)
			_line("FramePost%d" % side, [back + Vector3(side * 0.05, 0, 0.1), _side(_marks.B, side) + Vector3(0, 0.6, 0), _side(_marks.B, side)], tube * 0.9)
		if tank_bottom.is_finite():
			_carry_tank_and_seat(top.map(_at), tank_bottom, side)
	var shock_y: float = pivot.y + SHOCK_RISE[host._running_gear.rear_suspension]
	var shock_at := _at_height(leg_line, shock_y)
	shock_at.x = _past_tunnels(shock_at, 0.11).x
	if shock_at.z > pivot.z + 0.15 and host._running_gear.rear_suspension != "twin_shock": # the spar passes ahead of the shock's cross shaft: a tab reaches back to it
		for side: int in [-1, 1]:
			BikeChassis.add_member(chassis, "FrameShockTab%d" % side, _side(shock_at, side), _side(Vector3(shock_at.x, shock_y, pivot.z), side), 0.13, _paint)
	if host._running_gear.rear_suspension != "twin_shock": # the boss on each spar that the shock's cross shaft bolts through
		for side: int in [-1, 1]:
			BikeChassis.add_member(chassis, "FrameShockBoss%d" % side, _side(shock_at - Vector3(0.05, 0, 0), side), _side(shock_at + Vector3(0.05, 0, 0), side), 0.11, _paint)
	var mount_z := minf(shock_at.z, pivot.z) # never over the engine
	if host._running_gear.rear_suspension == "twin_shock": # a rail runs back from the seat post to the shock tops, a strut on up to the seat
		var eye := RearSuspension.twin_top(pivot, host.rear_axle)
		for side: int in [-1, 1]:
			var end := Vector3(shock_at.x, eye.y, eye.z)
			_line("ShockRail%d" % side, [_side(_at_height(leg_line, eye.y), side), _side(end, side)], 0.1)
			if tank_bottom.is_finite():
				_line("ShockStrut%d" % side, [_side(end, side), _side(_body_point(tank_bottom, Seat.under(_seat, 0.7, Seat.bottom(_seat, 0.7) + 0.02, 0.42), 0.42), side)], 0.08)
		mount_z = eye.z
	return {"shoulder": shoulder, "foot_front": type.get("foot", plate_z - pivot.z + 0.1), "paint": _paint, "half": shock_at.x,
		"z": func(y: float) -> float: return minf(_at_height(leg_line, y).z, mount_z)}


# ClipCheck reads a CylinderMesh as a capsule, which makes a short fat boss reach well past its flat ends.
static func _flat_ends(part: MeshInstance3D) -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, (part.mesh as PrimitiveMesh).get_mesh_arrays())
	part.mesh = mesh


# A traced or named point on the +X side. The half width grows from the head tube to the engine's over the first 40 % of the way back.
func _at(point) -> Vector3:
	if point is Vector3:
		return point
	if point is String:
		return _marks[point]
	var along := _head - _pivot
	var up := Vector3(0.0, along.z, -along.y)
	var at: Vector3 = _pivot + along * point.x + up * point.y
	at.x = lerpf(HEAD_X, _waist, smoothstep(-0.12, 0.32, 1.0 - point.x) if point.x < 0.97 else 0.0)
	at.x = minf(at.x, lerpf(_rear, _waist, smoothstep(0.1, 0.42, point.x)))
	return at


# A half width between the pivot shoulder's (0) and the engine's (1): the rear legs curve in over these.
func _narrowed(share: float) -> float:
	return lerpf(_shoulder, _rear, share)


static func _side(at: Vector3, side: int) -> Vector3:
	return Vector3(at.x * side, at.y, at.z)


func _tube(part: String, points: Array, radius: float, side: int) -> void:
	_line(part, points.map(func(point): return _side(_at(point), side)), radius)


# CableMesh rounds the bends; the extra stations give the clip check something to sample along a straight run.
func _line(part: String, points: Array, radius: float) -> void:
	var fine := PackedVector3Array()
	var moved := false
	for i in points.size() - 1:
		var steps := maxi(1, ceili((points[i] as Vector3).distance_to(points[i + 1]) / 0.25))
		for k in steps + (1 if i == points.size() - 2 else 0):
			var at: Vector3 = (points[i] as Vector3).lerp(points[i + 1], float(k) / steps)
			fine.append(_past_tunnels(at, radius))
			moved = moved or not fine[-1].is_equal_approx(at)
	CableMesh.add(_parent, part, fine if moved else PackedVector3Array(points), radius, _paint)


# A box section with chamfered edges, `thick` across, between a top and a bottom edge line, smoothed through its rows.
func _plate(part: String, rows: Array, thick: float, side: int) -> void:
	var rings := []
	for i in rows.size() - 1:
		for k in SAMPLES + (1 if i == rows.size() - 2 else 0):
			var edge := []
			for j in 2:
				var before: Vector3 = _at(rows[maxi(i - 1, 0)][j])
				var after: Vector3 = _at(rows[mini(i + 2, rows.size() - 1)][j])
				edge.append(_side(_at(rows[i][j]).cubic_interpolate(_at(rows[i + 1][j]), before, after, float(k) / SAMPLES), side))
			# sampled right across the section: a tunnel crossing its middle would pass between the two edges
			var moved := [edge[0], edge[1]]
			for t in 9:
				var at: Vector3 = (edge[0] as Vector3).lerp(edge[1], t / 8.0)
				var shift: float = absf(_past_tunnels(at, thick * 0.5).x) - absf(at.x)
				for j in 2:
					moved[j].x = side * maxf(absf(moved[j].x), absf(edge[j].x) + shift)
			edge = moved
			rings.append(_section(edge[0], edge[1], thick * 0.5))
	_loft(part, rings)


static func _section(top: Vector3, bottom: Vector3, half: float) -> Array:
	var down := bottom - top
	var cut := down.normalized() * minf(0.07, down.length() * 0.3)
	var x := Vector3(half, 0, 0)
	var flat := Vector3(maxf(half - 0.07, half * 0.5), 0, 0)
	return [top + flat, top + x + cut, bottom + x - cut, bottom + flat, bottom - flat, bottom - x - cut, top - x + cut, top - flat]


func _loft(part: String, rings: Array) -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var count: int = rings[0].size()
	for i in rings.size() - 1:
		for k in count:
			var k2 := (k + 1) % count
			BikeSwingarm._add_quad(verts, normals, indices, rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k])
	for ring: Array in [rings[0], rings[-1]]:
		for k in 3:
			BikeSwingarm._add_quad(verts, normals, indices, ring[k], ring[k + 1], ring[6 - k], ring[7 - k])
	RearSuspension._mesh(_parent, part, verts, normals, indices, _paint)


# Equal-depth beams: the edges lie square to the centre line.
func _beam_rows(line: Array, depth: float) -> Array:
	var rows := []
	for i in line.size():
		var at := _at(line[i])
		var along: Vector3 = _at(line[mini(i + 1, line.size() - 1)]) - _at(line[maxi(i - 1, 0)])
		var up := Vector3(0.0, -along.z, along.y).normalized() * depth * 0.5
		rows.append([at + up, at - up])
	return rows


# The closed box from the head back to the tank; returns where the side cheeks carry on from, on the +X side.
func _monocoque(tank_bottom: Vector3, front_z: float, thick: float) -> Vector3:
	var back := maxf(front_z + 0.5, tank_bottom.z + 2.2 if tank_bottom.is_finite() else 0.0)
	var low: float = (tank_bottom.y if tank_bottom.is_finite() else _pivot.y + 3.9) - 0.9
	var half := _waist + thick * 0.5
	var rings := []
	var rows := [ # z, top, bottom, half width
		[_head.z + 0.15, _head.y + 0.62, _head.y - 0.55, 0.24], [_head.z - 0.45, _head.y + 0.72, _head.y - 0.85, 0.62],
		[lerpf(_head.z, back, 0.55), _head.y + 0.66, lerpf(_head.y - 0.9, low, 0.6), half * 0.82], [back, _head.y + 0.35, low, half]]
	for i in rows.size() - 1:
		for k in SAMPLES + (1 if i == rows.size() - 2 else 0):
			var row := []
			for j in 4:
				row.append(cubic_interpolate(float(rows[i][j]), rows[i + 1][j], rows[maxi(i - 1, 0)][j], rows[mini(i + 2, rows.size() - 1)][j], float(k) / SAMPLES))
			rings.append(_section(Vector3(0, row[1], row[0]), Vector3(0, row[2], row[0]), row[3]))
	_loft("FrameMonocoque", rings)
	return Vector3(_waist, low + 0.95, back)


# Downtube, lower rail and the climb to the pivot plate. A four-stroke's header comes down between the downtubes and leaves over
# the rail; a two-stroke's expansion chamber is too fat for that, so its rails run close together between the chambers.
func _cradle(host: Node3D, radius: float, engine_bounds: AABB, side: int) -> void:
	var ground: float = host.front_axle.y - host._front_tire_radius
	var tyre_back: float = host.front_axle.z - host._front_tire_radius
	var two_stroke: bool = host._running_gear.pivot_plate_setback > 0.0
	var lane := 0.3 if two_stroke else 0.85
	var under: float = engine_bounds.position.y if engine_bounds.has_volume() else _pivot.y - 1.1
	var y := under - radius - 0.15 if two_stroke else ground + 0.95
	var front := tyre_back - radius - (0.03 if two_stroke else 0.12)
	if _twin and engine_bounds.has_volume(): # the Sportster's downtubes run close ahead of its engine, not along the tyre
		front = minf(front, engine_bounds.end.z + 1.3)
	# a four-stroke's clutch cover reaches back past the pivot, so its rail climbs behind and below the cover
	var foot := Vector3(RearSuspension.pivot_half(host._chain_x) - 0.1, _pivot.y - (0.55 if two_stroke else 0.62), _pivot.z - (0.08 if two_stroke else 0.26))
	var points := [_marks["H-"], Vector3(lane, _pivot.y + 0.6, front), Vector3(lane, y + 0.4, front), Vector3(lane, y, front - 0.45),
		Vector3(minf(lane, 0.5), y, _pivot.z - 0.03), foot]
	_line("FrameDownTube%d" % side, points.map(func(point): return _side(point, side)), radius)
	if two_stroke:
		var on_rail := Vector3(side * lane, y, 0.3)
		BikeChassis.add_member(_parent, "FrameMountBolt%d" % side, on_rail, Vector3(on_rail.x, under, 0.3), 0.09, _steel)
	elif engine_bounds.has_volume():
		_line("FrameMount%d" % side, [Vector3(side * lane, _pivot.y + 0.5, front), Vector3(side * lane, _pivot.y + 0.2, engine_bounds.end.z - 0.02)], 0.09)


# A through bolt with its boss, from the frame in to the engine's side.
func _bolt(part: String, at: Vector3, side: int) -> void:
	var out := Vector3(side, 0, 0)
	var centre := _past_tunnels(_side(at, side), 0.15) # out with the member it holds
	BikeChassis.add_member(_parent, part, centre - out * 0.1, centre + out * 0.22, 0.09, _steel) # short inside: the engine is close


# The lug between that bolt and the outer cylinder's casting: in ahead of the cam tunnel, then back to the block. ESTIMATE
func _mount_lug(at: Vector3, side: int) -> void:
	var bolt := _past_tunnels(_side(at, side), 0.15)
	var end := Vector3.INF
	for casting in _castings:
		var place: Transform3D = casting[0]
		var half: Vector3 = casting[1] * 0.5 - Vector3.ONE * 0.01 # stops at the wall, clear of what is inside
		var near := place * (place.affine_inverse() * bolt).clamp(-half, half)
		if near.distance_to(bolt) < end.distance_to(bolt):
			end = near
	if end.is_finite():
		_line("FrameMountLug%d" % side, [bolt, Vector3(end.x, bolt.y, bolt.z), end], 0.07)


# Rails under the tank, hung from the main frame, and the seat subframe.
# The rubber block the tank sits on: from a mount's end straight up to the shell. Nothing where the end already meets it.
func _cushion(end: Vector3, side: int) -> void:
	var from := _side(end, side)
	var reach := INF
	for i in range(0, _shell.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, Vector3.UP, _shell[i], _shell[i + 1], _shell[i + 2])
		if hit != null:
			reach = minf(reach, (hit as Vector3).y - from.y)
	if reach > 0.02 and reach < 0.8:
		BikeChassis.add_member(_parent, "TankCushion%d_%d" % [_parent.get_child_count(), side], from, from + Vector3(0, reach, 0), 0.09, _steel)


# p moved onto the authored body's underside when the preset has one (its origin is the tank bottom); p otherwise.
func _body_point(tank_bottom: Vector3, p: Vector3, half: float) -> Vector3:
	if _body == null or not tank_bottom.is_finite():
		return p
	var mount := Seat.body_mount(_body, half, p.z - tank_bottom.z)
	if not is_finite(mount.y):
		return p
	return Vector3(mount.x, tank_bottom.y + mount.y + 0.02, p.z) # 2 mm inside the underside


func _carry_tank_and_seat(top: Array, tank_bottom: Vector3, side: int) -> void:
	var y := tank_bottom.y - 0.12
	var ends := []
	var box := _airbox
	for dz: float in [-0.8, 0.8]:
		var rail := Vector3(0.6, y + 0.04, tank_bottom.z + dz)
		var near := _on_line(top, rail.z)
		if _traced and dz < 0.0:
			near = FrameR1M.add_tab(_parent, "Tank", "FrameSpar", _pivot, FrameR1M.TANK, side, _steel, _paint, Materials.tyre())
			near.x = absf(near.x)
		ends.append(rail)
		if dz < 0.0 and box.has_volume(): # up beside the airbox and in over its lid to the tank's flank, past the ECU
			if near.y > box.end.y and near.x < box.end.x: # a spine already over the lid: straight out to the tank's flank
				_cushion(Vector3(0.74, maxf(near.y, box.end.y + 0.2), near.z), side)
				_line("TankMount%d" % side, [_side(near, side), _side(Vector3(0.74, maxf(near.y, box.end.y + 0.2), near.z), side)], 0.07)
				continue
			var out := maxf(near.x - 0.1, box.end.x + 0.12)
			_line("TankMount%d" % side, [_side(near, side), _side(Vector3(out, box.end.y - 0.32, box.get_center().z), side),
				_side(Vector3(out, box.end.y + 0.16, box.get_center().z), side), _side(Vector3(0.95, box.end.y + 0.16, box.get_center().z), side), _side(Vector3(0.74, box.end.y + 0.2, box.get_center().z), side)], 0.07)
			_cushion(Vector3(0.74, box.end.y + 0.2, box.get_center().z), side)
			continue
		var run := y
		if box.has_volume() and rail.z > box.position.z - 0.1 and rail.z < box.end.z + 0.1:
			run = maxf(y, box.end.y + 0.18) # over the lid, not through it
			rail.y = run + 0.04
		_line(("TankMount%d" if dz < 0.0 else "TankFront%d") % side,
			[_side(near, side), _side(Vector3(maxf(near.x - 0.1, 0.62), run, rail.z), side), _side(rail, side)], 0.07)
		_cushion(rail, side)
	if not box.has_volume():
		BikeChassis.add_member(_parent, "TankRail%d" % side, _side(ends[0], side), _side(ends[1], side), 0.08, _paint)
	var tail: Vector3 = _body_point(tank_bottom, Seat.under(_seat, 0.7, Seat.bottom(_seat, 0.7) + 0.02, 0.42), 0.42)
	var rider: Vector3 = Seat.under(_seat, 0.34, Seat.bottom(_seat, 0.34) - 0.02, 0.5)
	var crown: Vector3 = _marks.B
	var on_heads: bool = top[-1] == _marks.Hr # no spar reaches the rear leg: the seat hangs off the cylinder heads and the leg
	var from: Vector3 = _marks.Hs if on_heads else crown
	var stay: Vector3 = crown if on_heads else _marks.L
	if _traced:
		var bolts := FrameR1M.SEAT.map(func(p: Vector2) -> Vector3: return FrameR1M.add_tab(_parent, "Seat%d" % FrameR1M.SEAT.find(p), "FrameSpar", _pivot, p, side, _steel, _paint).abs())
		from = Vector3(bolts[0].x, bolts[0].y, FrameR1M.at(_pivot, 0.0, FrameR1M.SEAT[0]).z)
		stay = Vector3(bolts[1].x, bolts[1].y, FrameR1M.at(_pivot, 0.0, FrameR1M.SEAT[1]).z)
	# back past the engine and its airbox before closing in under the seat
	var knee := Vector3(from.x, lerpf(from.y, tail.y, 0.6), _pivot.z - 0.45)
	var upper := Vector3(rider.x, rider.y, minf(rider.z, knee.z - 0.5))
	_line("SeatRail%d" % side, [_side(from, side), _side(knee, side), _side(upper, side), _side(tail, side)], 0.09)
	if not _twin: # twin shocks have their own rail and strut
		_line("Subframe%d" % side, [_side(stay, side), _side(_body_point(tank_bottom, tail + Vector3(0.02, -0.02, 0.35), 0.42), side)], 0.08)
		if _tail_brace:
			_line("SubframeBrace%d" % side, [_side(stay, side), _side(upper, side)], 0.075)


# The point of a top-to-bottom line at this height.
static func _at_height(line: Array, y: float) -> Vector3:
	for i in line.size() - 1:
		if y <= line[i].y and y >= line[i + 1].y:
			return line[i].lerp(line[i + 1], inverse_lerp(line[i].y, line[i + 1].y, y))
	return line[0] if y > line[0].y else line[-1]


# The point of a front-to-rear line at this z.
static func _on_line(line: Array, z: float) -> Vector3:
	for i in line.size() - 1:
		if z <= line[i].z and z >= line[i + 1].z:
			return line[i].lerp(line[i + 1], inverse_lerp(line[i].z, line[i + 1].z, z))
	return line[0] if z > line[0].z else line[-1]
