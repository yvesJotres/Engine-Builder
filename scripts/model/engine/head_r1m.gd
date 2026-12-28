extends RefCounted

# Cylinder head, cam caps, cam cover and chain tunnel of the 2015 YZF-R1 / R1M (RN32).
# Yamaha publishes only the bore, stroke and valve sizes. Every other figure here is PHOTO-DERIVED, about 5 percent either way:
# section from Cycle World 2015 R1 gallery pictures 14 and 16, scaled on the 33 mm intake valve; across the engine from picture 13,
# scaled on the 86.9 mm cylinder pitch; the cover from a used 2CR-11191-00-00, scaled on the same pitch.
# Points are [ahead, up] in mm from the bore axis and the gasket face, square to the cylinder. Notes: docs/engine_block_references.md

const MM := Units.MM_TO_SCENE
const EngineR1M := preload("res://scripts/model/engine/engine_r1m.gd")
const Revolved := preload("res://scripts/model/parts/revolved_mesh.gd")

const SECTION := [[54.7, 0], [57, 11], [58, 60], [63, 73], [80.8, 79], [81.7, 94], [81, 115], [-64, 115], [-64, 111], [-55, 102],
	[-48, 95], [-45, 87], [-48, 50], [-50, 25], [-53, 14], [-57, 0]]
const CAM_BOX := [[75, 120], [75, 84], [70, 80], [-39, 80], [-39, 90], [-42, 97], [-49, 105], [-58, 113], [-58, 120]]
# Water spaces and ports from picture 16, straightened into this frame. Lengthwise extent and the holes between them: ESTIMATE.
const WATER := [[[43, 10], [50, 10], [52, 11.5], [51.5, 18], [48, 19.5], [41, 16.5], [40.5, 13]], # under the exhaust ports
	[[-48.5, 8], [-49.5, 13], [-46.5, 21.5], [-40, 17], [-37, 10.5], [-43, 7]], # under the intake ports
	[[18.5, 49], [17.5, 40], [12, 33], [9, 26], [6.5, 20], [0, 19], [-2.5, 25], [-9, 32], [-14, 40], [-14.5, 46], [-8, 47.5], [-3.5, 49]]] # between the ports, round the plugs
const VALLEY := [[19.5, 81], [18.5, 60], [16, 55], [12, 54], [-8, 52.5], [-13, 54], [-14.5, 62], [-14.5, 81]] # the cam box's floor between the spring cups
# Port centrelines from the seat out: ahead, up, half height, half width, share of the valve's distance from the cylinder's centre
const EX_PORT := [[21, 12, 11, 11, 1.0], [28, 23, 12.5, 12, 0.9], [40, 34, 14, 14, 0.6], [52, 37, 15.5, 16, 0.25]]
const IN_PORT := [[-20, 13, 13.5, 13.5, 1.0], [-28, 25.5, 14.5, 14, 0.9], [-41, 38.5, 15.5, 16, 0.6], [-54, 50, 18, 18.5, 0.2]]
const IN_WALL := [[-44, 56], [-60, 66], [-67, 76], [-61, 87], [-53.5, 82], [-53.5, 100], [-55, 104], [-44, 104]] # behind the intake springs, out to the port's flange
const ROOF_UP := 7.2 # the pent roof's ridge; it meets the deck 30.5 mm ahead and 33.5 mm behind
const BLOCK_WATER := [-8.0, -40.0, 44.5, 49.0] # the jacket round the bores: top, bottom, inner and outer radius
const BLOCK_WATER_FRONT := 50.6 # the front slot's outer wall, 7.6 mm wide in picture 16; the rear one is 4.8
const HEAD_BOLT := 33.0 # ahead and behind the bores, ESTIMATE: clear of the jackets
const SQUISH := 1.0 # crown to deck at top dead centre, ESTIMATE
const DOME_GAP := 4.3 # dome to roof: near the 20.8 cc that 13.0:1 needs, by estimate; the chamber was not measured
const POCKET_GAP := 1.4 # valve to its pocket at their closest
const LEFT := 177.0 # across, the left end: level with the block, 163 to 195 mm in the two cover photos
const RIGHT := -178.0 # its right end, where the chain tunnel starts
const JOINT := 115.0 # the cover's joint face
const TUNNEL_JOINT := 100.0 # which steps down round the cam sprockets

const EX_FACE := [70.7, 34.0]
const EX_OUT := Vector2(0.963, -0.269) # the face leans 15.6 degrees
const EX_STUDS := [[33.0, 5.0], [-29.5, -24.0]] # away from the engine's centre, up along the face
const IN_FACE := [-72.6, 64.0]
const IN_OUT := Vector2(-0.806, 0.592)
const THROTTLE_OUT := Vector2(-0.616, 0.788) # the throttle bodies stand steeper than their flanges (picture 14)

const PLUG_AHEAD := 5.0 # the plug stands ahead of the bore axis, clear of the intake rocker shaft
const PLUG_UP := 7.0 # which puts its tip flush with the pent roof
const TOWER := [[-15, -8], [-9, -13], [9, -13], [15, -8], [15, 6], [7, 32], [-7, 32], [-15, 6]] # the plug tube's top, pointed ahead like the cover's rubber ring
const TOWER_TOP := 146.0
const ROOF := 160.0 # ESTIMATE: 3 mm over the cam chain; no side view of the cover to scale
const WALL := 3.0
const COVER := [[81, 115], [80, 123], [76, 140], [69, 154], [62, 160], [-47, 160], [-54, 154], [-60, 140], [-64, 123], [-64, 115]]
const COVER_END := [[91, 100], [91, 122], [84, 144], [72, 157], [64, 160], [-50, 160], [-60, 156], [-73, 144], [-81, 122], [-81, 100]]
const COVER_BOLTS := [[132, 47], [-46, 47], [-181, 47], [132, -44], [-46, -44], [-181, -44]] # left, ahead
const DIMPLES := [[-178, -157, 9], [-108, -65, 9], [-27, 27, 2], [65, 108, 9], [155, 168, 9]] # panels on the front wall: from, to (left), rows
const DIMPLE_PITCH := 2.85
# The front wall's castings, read off picture 13: 8.06 px/mm across at three times size, the camera 26 degrees above the gasket face.
# How far each stands out of the wall is an ESTIMATE, except the deck lobes.
const HOOD := [48.3, 49.2, 29.5] # the port's surround at its root, inside the wall: ahead, up, radius
const PILLAR := [14.5, 6.0, 78.5, 81.0, 107.0] # a pair at each cylinder: off its centre, radius, ahead, from, to
const DECK_LOBE := [87.0, 16.0, 35.0, 72.0] # the gasket face swells forward between cylinders 1-2 and 3-4: centre, half its flat, half its foot, ahead
const EAR := 140.0 # a drilled ear on the joint face, 86 mm ahead; what bolts to it was not found. Its fellow at the chain end is not drawn
const CAP_POST := [6.0, 3.2, 7.0] # the hollow post on every cam cap: radius, bore, height


static func fits(model: Node3D) -> bool:
	return model._oe_parts.get("cylinder_head_model") == "crossplane_inline_four" and model._spec.cylinders == 4


# The outer face of the chain end: 3 mm beyond the other engines', for the sprockets' retainers. The real one is 213 to 221 mm out.
static func end_x(model: Node3D) -> float:
	return model.primary_gear_x() - 0.12 - model.TIMING_LANE * 0.5 - 0.03


static func exhaust_port(x: float, deck: float) -> Vector3:
	return Vector3(x, deck + EX_FACE[1] * MM, EX_FACE[0] * MM)


static func exhaust_direction() -> Vector3:
	return Vector3(0, EX_OUT.y, EX_OUT.x).normalized()


static func intake_port(x: float, deck: float) -> Vector3:
	return Vector3(x, deck + IN_FACE[1] * MM, IN_FACE[0] * MM)


static func intake_direction(at_throttle: bool) -> Vector3:
	var out := THROTTLE_OUT if at_throttle else IN_OUT
	return Vector3(0, out.y, out.x).normalized()


static func build(model: Node3D, bank: Node3D, bore: float, deck: float, centres: Array) -> void:
	var cast: Material = model._metal_surface(Color(0.48, 0.5, 0.53), 0.48)
	var steel: Material = model._metal_surface(Color(0.62, 0.65, 0.68), 0.25)
	var frame := Node3D.new() # its origin is on the gasket face
	frame.name = "R1MHead"
	frame.position.y = deck
	bank.add_child(frame)
	_head(model, bank, bore, deck, centres, cast)
	_studs(frame, centres, steel)
	_head_bolts(frame, bore, centres, steel)
	_crowns(model, bore, deck)
	_dimples(model, frame, cast)
	_caps(model, bank, frame, deck, centres, cast, steel)
	_cover(model, bank, frame, deck, centres, steel)
	for c in model._cams.slice(-2): # the last journal carries the left end, 30 mm out from its cylinder (picture 13)
		var shaft := (c.node as Node3D).get_child(0) as MeshInstance3D
		var bar := shaft.mesh as CylinderMesh
		var cut := bar.height * 0.5 - 0.30
		bar.height -= cut
		shaft.position.x -= cut * 0.5
	var exhaust: Node3D = model._cams[3].node # the cam sensor's lobe, in the middle of the exhaust camshaft
	_rod(exhaust, "CamSensorLobe", Vector3(-exhaust.position.x - 0.04, 0.03, 0), Vector3(-exhaust.position.x + 0.04, 0.03, 0), 0.13, steel)


static func _head(model: Node3D, bank: Node3D, bore: float, deck: float, centres: Array, cast: Material) -> void:
	var head := CSGCombiner3D.new()
	head.name = "InlineCylinderHead"
	head.position.y = deck
	head.material_override = cast
	bank.add_child(head)
	model._covers.append(head)
	var body := _slab(head, SECTION, RIGHT, LEFT, true)
	body.name = "Casting"
	body.material = cast
	_front(head, centres)
	for x: float in centres:
		var across := x / MM
		var outward := signf(across)
		_cone(head, _p(across, HOOD[0], HOOD[1]), HOOD[2], _on_face(across, 0, -4.0), 27.0)
		_hole(head, _p(across, 47, 40.6), _p(across, EX_FACE[0], EX_FACE[1]), 26.0, true) # machined ring
		for stud: Array in EX_STUDS:
			var seat := Vector2(outward * stud[0], stud[1])
			_cone(head, _on_face(across + seat.x * 0.94, seat.y + 4.0, -24.0), 12.0, _on_face(across + seat.x, seat.y, -5.0), 8.5)
			var web := seat.normalized().orthogonal() # from the boss in to the ring
			var ends: Array[Vector3] = []
			for depth: float in [-22.0, -7.0]:
				for q: Vector2 in [web * 15.0, web * -15.0, seat - web * 8.0, seat + web * 8.0]:
					ends.append(_on_face(across + q.x, q.y, depth))
			_block(head, ends)
		var face := _p(across, IN_FACE[0], IN_FACE[1])
		var inward := -_p(0, IN_OUT.x, IN_OUT.y)
		_hole(head, face + inward * 32.0, face, 25.0, true)
		for side: float in [-1.0, 1.0]: # the joint's bolts
			var ear := face + Vector3(side * 29.0 * MM, 0, 0)
			_hole(head, ear + inward * 24.0, ear, 7.0, true)
	for boss: Array in [[74, 97, 10], [-40, 100, 12]]: # round bosses on the left end; what they serve was not found
		_hole(head, _p(LEFT - 5, boss[0], boss[1]), _p(LEFT + 15, boss[0], boss[1]), boss[2], true)
	var widths := {true: (sqrt(Cylinder.runner_area_of(model._spec) / PI) * Units.M_TO_SCENE - IntakeModel.OPEN_TUBE_WALL) / MM,
		false: (model._spec.header_primary_mm * 0.5 * MM - Exhaust.WALL) / MM}
	for v: Dictionary in model._valves:
		if v.intake: # the wall under the port, outside the head (picture 16)
			_port(head, (v.rest - Vector3(0, deck, 0)) / MM, v.axis, float(centres[v.cyl]) / MM, true, float(widths[true]), 4.0)
	for x: float in centres:
		_slab(head, IN_WALL, x / MM - 33.0, x / MM + 33.0, true)
	_slab(head, CAM_BOX, RIGHT + 4.0, LEFT - 6.0, false)
	_slab(head, VALLEY, RIGHT + 24.0, LEFT - 8.0, false)
	for passage: Array in WATER:
		_slab(head, passage, RIGHT + 12.0, LEFT - 8.0, false)
	for x: float in _bolt_xs(bore, centres): # metal round the head bolts, through the water
		for side: float in [-1.0, 1.0]:
			_hole(head, _p(x, side * HEAD_BOLT, 0.5), _p(x, side * HEAD_BOLT, 80), 7.5, true)
	for x: float in centres:
		_hole(head, _p(x / MM, PLUG_AHEAD, 4), _p(x / MM, PLUG_AHEAD, 30), 9.5, true)
		_hole(head, _p(x / MM, PLUG_AHEAD, 28), _p(x / MM, PLUG_AHEAD, 56), 14.0, true)
	_passages(head, centres, -1.0, 12.0)
	for i in centres.size():
		var across: float = centres[i] / MM
		# cam cap foot under each camshaft and the plug's tube between them
		_box(head, across, 8.5, 32, 76, 76, 113.0)
		_box(head, across, 8.5, -58, -9, 76, 116.0)
		_hole(head, _p(across, PLUG_AHEAD, 40), _p(across, PLUG_AHEAD, 146), 14.0, true)
		_tower(head, across, 112.0, TOWER_TOP, 0.0, true)
	_box(head, RIGHT + 10.0, 10.0, 32, 76, 76, 113.0) # the wide cap at the chain end
	_box(head, RIGHT + 10.0, 10.0, -58, -9, 76, 116.0)
	for v: Dictionary in model._valves: # the spring's pocket, then the port's branch down to the seat
		var foot: Vector3 = v.rest - Vector3(0, deck, 0)
		var low: float = v.spring_base - v.seat
		_hole(head, foot + v.axis * low, foot + v.axis * (low + 0.62), float(v.retainer_r) / MM + 2.0, false)
		_port(head, foot / MM, v.axis, float(centres[v.cyl]) / MM, v.intake, float(widths[v.intake]))
		var face: float = (v.node.get_child(0) as MeshInstance3D).mesh.get_aabb().size.x * 0.5 / MM
		_hole(head, foot - v.axis * 0.05, foot + v.axis * 0.055, face + 1.9, false) # the seat ring's recess
	for own: Node3D in model._banks: # each cylinder's parts hang on its own node, all at one place on an inline engine
		for guide in own.get_children():
			if str(guide.name).begins_with("ValveGuide"):
				var half: Vector3 = guide.basis.y * (guide.mesh as CylinderMesh).height * 0.5
				var at: Vector3 = guide.position - Vector3(0, deck, 0)
				_hole(head, at - half, at + half, (guide.mesh as CylinderMesh).top_radius / MM - 0.05, false)
	for x: float in centres:
		var across := x / MM
		_tower(head, across, TOWER_TOP - 14.0, TOWER_TOP + 1.0, 2.5, false)
		_chamber(head, across, bore / MM * 0.5)
		var plug: Vector3 = model.IgnitionHardware.plug_size(model._spec, model._preset_id) / MM
		_hole(head, _p(across, PLUG_AHEAD, -2), _p(across, PLUG_AHEAD, PLUG_UP + plug.y), plug.x, false)
		_hole(head, _p(across, PLUG_AHEAD, PLUG_UP + plug.y - 1.0), _p(across, PLUG_AHEAD, 150), model.IgnitionHardware.well_radius(bore) / MM, false)
	for i in 2:
		var cam: Vector3 = model._cams[i].node.position - Vector3(0, deck, 0)
		_hole(head, Vector3((RIGHT - 5.0) * MM, cam.y, cam.z), Vector3((LEFT - 6.0) * MM, cam.y, cam.z), float(model._hw().shaft_r) / MM + 0.3, false)
	_bolt_holes(head, bore, centres, -1.0, 90.0)


# What stands out of the front wall, cut back where the header flanges and their nuts sit.
static func _front(head: CSGCombiner3D, centres: Array) -> void:
	for side: float in [-1.0, 1.0]:
		_lobe(head, Vector3.ZERO, side, 0.0, 7.0)
		_hole(head, _p(side * DECK_LOBE[0], 54, 40), _p(side * DECK_LOBE[0], 61.7, 84), 7.0, true) # the rib between two ports
	_hole(head, _p(0, 50.5, 3), _p(0, 56.3, 84), 7.0, true) # and the one in the middle, under its round boss
	_cone(head, _p(0, 52, 58), 8.0, _p(0, 68, 84), 14.0)
	_hole(head, _p(0, 78.5, 81), _p(0, 78.5, 92), 5.5, true)
	_box(head, 0, 24.0, 78, 83, 92, 101.0) # the plain pad under the middle dimples
	for x: float in centres:
		for side: float in [-1.0, 1.0]:
			var at: float = x / MM + side * PILLAR[0]
			_hole(head, _p(at, PILLAR[2], PILLAR[3]), _p(at, PILLAR[2], PILLAR[4]), PILLAR[1], true)
			_ball(head, _p(at, PILLAR[2], PILLAR[3]), PILLAR[1])
			_ball(head, _p(at, PILLAR[2], PILLAR[4]), PILLAR[1])
	_cone(head, _p(EAR, 78, 98), 4.0, _p(EAR, 86, 108), 8.0)
	_hole(head, _p(EAR, 86, 107), _p(EAR, 86, 115), 8.0, true)
	_hole(head, _p(EAR, 86, 100), _p(EAR, 86, 116), 3.5, false)
	for x: float in centres:
		var across := x / MM
		_hole(head, _on_face(across, 0, 0), _on_face(across, 0, 40), 33.0, false)
		for stud: Array in EX_STUDS:
			var seat: float = across + signf(across) * stud[0]
			_hole(head, _on_face(seat, stud[1], -5.0), _on_face(seat, stud[1], 40), 11.0, false)


# One forward swell of the gasket face: on the head above it, the gasket, or the block below. `at` is the body's gasket height.
static func _lobe(body: Node3D, at: Vector3, side: float, low: float, high: float, proud := 0.0) -> void:
	var outline := PackedVector2Array([Vector2(DECK_LOBE[2], 45.0) * MM, Vector2(-DECK_LOBE[2], 45.0) * MM])
	for k in 17:
		var across: float = lerpf(-DECK_LOBE[2], DECK_LOBE[2], k / 16.0)
		var rise := smoothstep(DECK_LOBE[2], DECK_LOBE[1], absf(across))
		outline.append(Vector2(across, lerpf(54.0, DECK_LOBE[3], rise) + proud) * MM)
	var part := CSGPolygon3D.new()
	part.polygon = outline
	part.depth = (high - low) * MM
	part.rotation.x = PI * 0.5
	part.position = at + _p(side * DECK_LOBE[0], 0, low)
	body.add_child(part)


# Pent roof between the two valve planes, no wider than the bore.
static func _chamber(head: CSGCombiner3D, across: float, radius: float) -> void:
	var chamber := CSGCombiner3D.new()
	chamber.name = "Chamber%d" % head.get_child_count()
	chamber.operation = CSGShape3D.OPERATION_SUBTRACTION
	head.add_child(chamber)
	_slab(chamber, [[30.5, 0], [0, ROOF_UP], [-33.5, 0], [-33.5, -2], [30.5, -2]], across - radius, across + radius, true)
	_hole(chamber, _p(across, 0, -3), _p(across, 0, 10), radius, true)
	(chamber.get_child(1) as CSGShape3D).operation = CSGShape3D.OPERATION_INTERSECTION


# One valve's half of a port: round at the seat, joining its neighbour's on the way out, the pipe's own bore at the flange.
static func _port(head: CSGCombiner3D, foot: Vector3, axis: Vector3, centre: float, intake: bool, bore: float, wall := 0.0) -> void:
	var face: Array = IN_FACE if intake else EX_FACE
	var out := IN_OUT if intake else EX_OUT
	var throat := 13.5 if intake else 10.8
	var marks: Array = []
	for reach: float in ([] if wall > 0.0 else [-1.5, 5.0]):
		marks.append([foot.z + axis.z * reach, foot.y + axis.y * reach, throat, throat, 1.0])
	marks.append_array(IN_PORT if intake else EX_PORT)
	for reach: float in [-8.0, 0.0 if wall > 0.0 else 2.0]:
		marks.append([face[0] + out.x * reach, face[1] + out.y * reach, bore, bore, 0.0])
	var rows: Array = []
	for i in marks.size() - 1:
		for k in 4:
			var row: Array = []
			for j in 5:
				row.append(cubic_interpolate(marks[i][j], marks[i + 1][j], marks[maxi(i - 1, 0)][j], marks[mini(i + 2, marks.size() - 1)][j], k / 4.0))
			rows.append(row)
	rows.append(marks[-1])
	var rings: Array[PackedVector3Array] = []
	var hubs: Array[Vector3] = []
	for i in rows.size():
		var a: Array = rows[maxi(i - 1, 0)]
		var b: Array = rows[mini(i + 1, rows.size() - 1)]
		var along := Vector2(b[0] - a[0], b[1] - a[1]).normalized()
		var hub := Vector3(centre + (foot.x - centre) * rows[i][4], rows[i][1], rows[i][0]) * MM
		var ring := PackedVector3Array()
		for k in 24:
			var turn := Vector2.from_angle(TAU * k / 24.0)
			ring.append(hub + Vector3(turn.x * (rows[i][3] + wall), -along.x * turn.y * (rows[i][2] + wall), along.y * turn.y * (rows[i][2] + wall)) * MM)
		rings.append(ring)
		hubs.append(hub)
	_skin(head, rings, hubs, wall > 0.0)


# A closed body through a row of 24-point rings.
static func _skin(parent: Node3D, rings: Array[PackedVector3Array], hubs: Array[Vector3], solid: bool) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rings.size(): # one winding all round: the cutter drops a shape with a single flipped face
		for k in 24:
			var j := (k + 1) % 24
			var faces: Array = []
			if i + 1 < rings.size():
				faces = [rings[i][k], rings[i][j], rings[i + 1][j], rings[i][k], rings[i + 1][j], rings[i + 1][k]]
			if i == 0:
				faces.append_array([hubs[0], rings[0][j], rings[0][k]])
			elif i + 1 == rings.size():
				faces.append_array([hubs[-1], rings[-1][k], rings[-1][j]])
			for corner: Vector3 in faces:
				surface.add_vertex(corner)
	surface.generate_normals()
	var part := CSGMesh3D.new()
	part.mesh = surface.commit()
	part.operation = CSGShape3D.OPERATION_UNION if solid else CSGShape3D.OPERATION_SUBTRACTION
	parent.add_child(part)


# A taper between two circles that both face the way the header leaves, whatever the line between their middles.
static func _cone(parent: Node3D, a: Vector3, radius_a: float, b: Vector3, radius_b: float) -> void:
	var rings: Array[PackedVector3Array] = []
	var out := exhaust_direction()
	var up := Vector3(0, out.z, -out.y)
	for end: Array in [[a, radius_a], [b, radius_b]]:
		var ring := PackedVector3Array()
		for k in 24:
			var turn := Vector2.from_angle(TAU * k / 24.0)
			ring.append(end[0] + (Vector3.RIGHT * turn.x - up * turn.y) * end[1] * MM)
		rings.append(ring)
	_skin(parent, rings, [a, b] as Array[Vector3], true)


# A body with eight corners: four round its back, then the same four round its front.
static func _block(parent: Node3D, corners: Array[Vector3]) -> void:
	var middle := Vector3.ZERO
	for corner in corners:
		middle += corner / 8.0
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face: Array in [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
		for k in [1, 2]:
			var a := corners[face[0]]
			var b := corners[face[k]]
			var c := corners[face[k + 1]]
			_triangle(surface, a, b, c, (a + b + c) / 3.0 - middle)
	var part := CSGMesh3D.new()
	part.mesh = surface.commit()
	parent.add_child(part)


static func _bolt_xs(bore: float, centres: Array) -> Array:
	return EngineModel._stud_xs(bore, centres).map(func(x: float) -> float: return clampf(x / MM, RIGHT + 10.0, LEFT - 10.0))


static func _bolt_holes(body: CSGCombiner3D, bore: float, centres: Array, low: float, high: float) -> void:
	for x: float in _bolt_xs(bore, centres):
		for side: float in [-1.0, 1.0]:
			_hole(body, _p(x, side * HEAD_BOLT, low), _p(x, side * HEAD_BOLT, high), 4.7, false)


static func _head_bolts(frame: Node3D, bore: float, centres: Array, steel: Material) -> void:
	for x: float in _bolt_xs(bore, centres):
		for side: float in [-1.0, 1.0]:
			_rod(frame, "HeadBolt", _p(x, side * HEAD_BOLT, -45), _p(x, side * HEAD_BOLT, 80), 4.5 * MM, steel)
			_rod(frame, "HeadBoltWasher", _p(x, side * HEAD_BOLT, 80), _p(x, side * HEAD_BOLT, 82), 7.4 * MM, steel)
			_rod(frame, "HeadBoltHead", _p(x, side * HEAD_BOLT, 82), _p(x, side * HEAD_BOLT, 89), 6.5 * MM, steel, 6)


# Where the water crosses the gasket: small holes in front, slots behind (picture 16).
static func _passages(body: CSGCombiner3D, centres: Array, low: float, high: float) -> void:
	for x: float in centres:
		for side: float in [-12.0, 12.0]:
			_hole(body, _p(x / MM + side, 45.3, low), _p(x / MM + side, 45.3, high), 2.2, false)
		_slab(body, [[-44.6, low], [-48.6, low], [-48.6, high - 2.0], [-44.6, high - 2.0]], x / MM - 10.0, x / MM + 10.0, false)


# The block below the gasket: a jacket round all four bores, its bolt holes and the passages up. `at` is the casting's own origin.
static func drill_block(body: CSGCombiner3D, at: Vector3, bore: float, deck: float, centres: Array, water: bool) -> void:
	var tools := CSGCombiner3D.new()
	tools.name = "WaterAndBolts"
	tools.operation = CSGShape3D.OPERATION_SUBTRACTION
	tools.position = Vector3(0, deck, 0) - at
	for side: float in [-1.0, 1.0]:
		if not water:
			_lobe(body, tools.position, side, -1.4, 1.4, 1.0)
			continue
		_lobe(body, tools.position, side, -7.0, 0.0) # and it fades back into the block's front wall
		var under: Array[Vector3] = []
		for q: Array in [[-24, 52, -7], [24, 52, -7], [DECK_LOBE[1], DECK_LOBE[3], -7], [-DECK_LOBE[1], DECK_LOBE[3], -7],
				[-16, 52, -30], [16, 52, -30], [12, 55, -30], [-12, 55, -30]]:
			under.append(tools.position + _p(side * DECK_LOBE[0] + q[0], q[1], q[2]))
		_block(body, under)
	body.add_child(tools)
	if water:
		for x: float in centres: # wider and flat-fronted under the exhaust side
			_slab(tools, [[0, BLOCK_WATER[0]], [BLOCK_WATER_FRONT, BLOCK_WATER[0]], [BLOCK_WATER_FRONT, BLOCK_WATER[1]], [0, BLOCK_WATER[1]]], x / MM - 17.0, x / MM + 17.0, true)
		for k in 2:
			for x: float in centres:
				var spill := 0.0 if k == 0 else 1.0
				_hole(tools, _p(x / MM, 0, BLOCK_WATER[1] - spill), _p(x / MM, 0, BLOCK_WATER[0] + spill), BLOCK_WATER[3 - k], k == 0)
	_passages(tools, centres, -9.0 if water else -3.0, 5.0)
	_bolt_holes(tools, bore, centres, -46.0 if water else -3.0, 3.0)
	for part in tools.get_children(): # cut together, so all but the jacket's core add up
		if not (water and part.get_index() >= centres.size() * 2 and part.get_index() < centres.size() * 3):
			part.operation = CSGShape3D.OPERATION_UNION


# Domed crowns with a pocket for each valve. The piston's height at top dead centre is the engine model's; the pocket floors
# come from the valve and piston travel.
static func _crowns(model: Node3D, bore: float, deck: float) -> void:
	var spec: EngineSpec = model._spec
	var gap := spec.stroke_mm / (spec.compression_ratio - 1.0) # flat crown to deck at top dead centre
	var throw := spec.stroke_mm * 0.5
	var rod: float = model._rod_len / MM
	var alloy: Material = model._metal_surface(Color(0.70, 0.73, 0.77), 0.33)
	for i in model._pistons.size():
		var x: float = model._chambers[i].x
		var crown := CSGCombiner3D.new()
		crown.name = "PistonCrown%d" % i
		crown.material_override = alloy
		crown.position.y = model.PISTON_CROWN * bore
		(model._pistons[i] as Node3D).add_child(crown)
		var radius := bore / MM * 0.5 - 1.0
		_hole(crown, _p(0, 0, -0.5), _p(0, 0, gap - SQUISH), radius, true)
		var dome := CSGCombiner3D.new()
		crown.add_child(dome)
		var top := ROOF_UP - DOME_GAP
		_slab(dome, [[30.5 * top / ROOF_UP, 0], [0, top], [-33.5 * top / ROOF_UP, 0], [-33.5, -2], [30.5, -2]].map(func(p: Array) -> Array: return [p[0], p[1] + gap]), -radius, radius, true)
		_hole(dome, _p(0, 0, 0), _p(0, 0, 20), radius - 2.0, true)
		(dome.get_child(1) as CSGShape3D).operation = CSGShape3D.OPERATION_INTERSECTION
		for v: Dictionary in model._valves:
			if v.cyl != i:
				continue
			var foot: Vector3 = (v.rest - Vector3(x, deck, 0)) / MM + Vector3(0, gap, 0)
			var lowest := INF
			for angle in range(0, 720, 3):
				var turn := deg_to_rad(angle)
				var drop: float = throw + rod - throw * cos(turn) - sqrt(rod * rod - pow(throw * sin(turn), 2.0))
				lowest = minf(lowest, drop * v.axis.y - Cylinder.valve_lift(spec, v.intake, angle) * 1000.0)
			var face: AABB = (v.node.get_child(0) as MeshInstance3D).mesh.get_aabb()
			_hole(crown, (foot + v.axis * (lowest + face.position.y / MM - POCKET_GAP)) * MM, (foot + v.axis * 30.0) * MM, face.size.x * 0.5 / MM + 2.0, false)
		model._chambers[i].roof = deck + 5.5 * MM
		model._chambers[i].crown = crown.position.y + (gap - SQUISH) * MM


static func _studs(frame: Node3D, centres: Array, steel: Material) -> void:
	for i in centres.size():
		var across: float = centres[i] / MM
		for k in 2:
			var stud: Array = EX_STUDS[k]
			_rod(frame, "ExhaustStud%d%s" % [i, "AB"[k]], _on_face(across + signf(across) * stud[0], stud[1], -12.0),
				_on_face(across + signf(across) * stud[0], stud[1], 17.0), 4.0 * MM, steel)
		for side: float in [-1.0, 1.0]:
			var ear := _p(across + side * 29.0, IN_FACE[0], IN_FACE[1])
			_rod(frame, "IntakeJointBolt%d" % i, ear, ear + _p(0, IN_OUT.x, IN_OUT.y) * 5.0, 5.0 * MM, steel, 6)


# The header's flange on the head's own studs: a plate with a bore and two stud holes, and a nut on each stud.
# The stud pattern is PHOTO-DERIVED; the plate's outline and thickness are ESTIMATES.
static func exhaust_flange(node: Node3D, dir: Vector3, radius: float, steel: Material, dark: Material) -> void:
	var up := Vector3.RIGHT.cross(dir).normalized() * -1.0 # up along the leaning face
	var outward := signf(node.position.x)
	var turn := Basis(dir, up, dir.cross(up))
	var side := outward * signf(dir.cross(up).x) # the plate's own axis runs to the rider's right
	var outline := PackedVector2Array()
	var holes: Array = [[Vector2.ZERO, radius / MM]]
	for k in 24:
		outline.append(Vector2.from_angle(TAU * k / 24.0) * (radius / MM + 4.5))
	for stud: Array in EX_STUDS:
		var at := Vector2(stud[0] * side, stud[1])
		holes.append([at, 4.5])
		for k in 12:
			outline.append(at + Vector2.from_angle(TAU * k / 12.0) * 9.0)
		var nut := MeshInstance3D.new()
		nut.name = "Nut%d" % (holes.size() - 2)
		nut.mesh = Revolved.build(PackedVector2Array([Vector2(0.042, 0.0), Vector2(0.075, 0.0), Vector2(0.075, 0.065), Vector2(0.042, 0.065), Vector2(0.042, 0.0)]), 0.0, TAU, 6)
		nut.material_override = dark
		nut.quaternion = Quaternion(Vector3.UP, dir)
		nut.position = dir * 0.08 + turn * Vector3(0, at.y, at.x) * MM
		node.add_child(nut)
	var hull := Geometry2D.convex_hull(outline)
	hull.remove_at(hull.size() - 1) # it repeats the first point
	var plate := MeshInstance3D.new()
	plate.name = "Plate"
	plate.mesh = EngineR1M.slab(Array(hull).map(func(p: Vector2) -> Array: return [p.x, p.y]), 0.0, 8.0, 0.8, 0, holes)
	plate.material_override = steel
	plate.basis = turn
	node.add_child(plate)


# Cast dimples on the front wall, one mesh.
static func _dimples(model: Node3D, frame: Node3D, cast: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for panel: Array in DIMPLES:
		var count := int((panel[1] - panel[0]) / DIMPLE_PITCH)
		for i in count:
			for j in int(panel[2]):
				var middle := Vector2(panel[0] + DIMPLE_PITCH * (i + 0.5), 109.0 - j * DIMPLE_PITCH)
				var tip := _p(middle.x, 82.4, middle.y)
				var ring: Array[Vector3] = []
				for corner: Vector2 in [Vector2(-1.3, -1.3), Vector2(1.3, -1.3), Vector2(1.3, 1.3), Vector2(-1.3, 1.3)]:
					ring.append(_p(middle.x + corner.x, 81.0, middle.y + corner.y))
				for k in 4:
					_triangle(surface, tip, ring[k], ring[(k + 1) % 4], tip - _p(middle.x, 78, middle.y))
	var part: MeshInstance3D = model._add_part(frame, surface.commit(), cast, "HeadDimples")
	model._covers.append(part)


# One cap per camshaft on each cylinder's centreline, and a wide one beside the chain.
static func _caps(model: Node3D, bank: Node3D, frame: Node3D, deck: float, centres: Array, cast: Material, steel: Material) -> void:
	var places: Array = [[RIGHT + 10.0, 10.0]]
	for x: float in centres:
		places.append([x / MM, 8.5])
	for i in 2:
		var cam: Vector3 = model._cams[i].node.position - Vector3(0, deck, 0)
		var side := "Intake" if i == 0 else "Exhaust"
		var ahead := cam.z / MM
		var up := cam.y / MM
		for k in places.size():
			var cap := CSGCombiner3D.new()
			cap.name = "CamCap%d%s" % [k, side]
			cap.material_override = cast
			frame.add_child(cap)
			_slab(cap, [[ahead - 18, up], [ahead + 18, up], [ahead + 18, up + 10], [ahead + 8, up + 17], [ahead - 8, up + 17], [ahead - 18, up + 10]],
				places[k][0] - places[k][1], places[k][0] + places[k][1], true)
			_hole(cap, _p(places[k][0] - 12, ahead, up), _p(places[k][0] + 12, ahead, up), float(model._hw().shaft_r) / MM + 0.3, false)
			_hole(cap, _p(places[k][0], ahead, up + 12), _p(places[k][0], ahead, up + 17 + CAP_POST[2]), CAP_POST[0], true)
			_hole(cap, _p(places[k][0], ahead, up + 13), _p(places[k][0], ahead, up + 18 + CAP_POST[2]), CAP_POST[1], false)
			for out: float in [-14.0, 14.0]:
				_rod(frame, "CamCapBolt%d%s" % [k, side], _p(places[k][0], ahead + out, up + 8), _p(places[k][0], ahead + out, up + 18), 4.5 * MM, steel, 6)


static func _cover(model: Node3D, bank: Node3D, frame: Node3D, deck: float, centres: Array, steel: Material) -> void:
	var silver: Material = model._metal_surface(Color(0.6, 0.6, 0.61), 0.42) # bare magnesium
	var black: Material = model._mat(Color(0.05, 0.05, 0.055), 0.6)
	var end := end_x(model) / MM
	var cover := CSGCombiner3D.new()
	cover.name = "InlineCamCover"
	cover.position.y = deck
	cover.material_override = silver
	bank.add_child(cover)
	model._covers.append(cover)
	var body := _slab(cover, COVER, RIGHT - 2.0, LEFT, true)
	body.name = "Casting"
	body.material = silver
	_slab(cover, COVER_END, end + 5.0, RIGHT, true)
	_slab(cover, _inset(COVER_END, 2.0, 100.0), end, end + 5.0, true) # its rounded outer edge
	_slab(cover, _rim(COVER, 3.0, 115.0, 119.0), RIGHT, LEFT + 3.0, true)
	_slab(cover, _rim(COVER_END, 3.0, 100.0, 104.0), end, RIGHT, true)
	for dome: Array in [[41, 62], [-41, 62], [-128, 62], [-41, -47], [128, -47], [41, -47]]: # over the cap bolts
		_ball(cover, _p(-dome[0], dome[1], ROOF - 4.0), 8.0)
	for x: float in centres:
		_hole(cover, _p(x / MM, PLUG_AHEAD, ROOF - 6.0), _p(x / MM, PLUG_AHEAD, ROOF + 1.5), 19.0, true)
	for bolt: Array in COVER_BOLTS:
		_hole(cover, _p(bolt[0], bolt[1], ROOF - 5.0), _p(bolt[0], bolt[1], ROOF + 1.0), 13.0, true)
	_slab(cover, _inset(COVER, WALL, 113.0), RIGHT - 4.0, LEFT - WALL, false)
	_slab(cover, _inset(COVER_END, WALL, 98.0), end + WALL, RIGHT + 1.0, false)
	for x: float in centres:
		_tower(cover, x / MM, TOWER_TOP + 1.5, ROOF - 2.0, 0.0, true)
		_tower(cover, x / MM, TOWER_TOP, ROOF - WALL, 2.5, false)
		_hole(cover, _p(x / MM, PLUG_AHEAD, ROOF - 8.0), _p(x / MM, PLUG_AHEAD, ROOF + 5.0), 16.5, false)
	for i in centres.size(): # rubber ring between the plug's tube and the cover
		var seal := CSGCombiner3D.new()
		seal.name = "PlugTubeSeal%d" % i
		seal.material_override = black
		frame.add_child(seal)
		_tower(seal, centres[i] / MM, TOWER_TOP, TOWER_TOP + 1.5, 0.0, true)
		_tower(seal, centres[i] / MM, TOWER_TOP - 1.0, TOWER_TOP + 3.0, 2.5, false)
	for i in COVER_BOLTS.size():
		var bolt: Array = COVER_BOLTS[i]
		_rod(frame, "CoverWasher%d" % i, _p(bolt[0], bolt[1], ROOF), _p(bolt[0], bolt[1], ROOF + 3.0), 11.0 * MM, black)
		_rod(frame, "CoverBolt%d" % i, _p(bolt[0], bolt[1], ROOF - 32.0), _p(bolt[0], bolt[1], ROOF + 3.0), 3.0 * MM, steel)
		_rod(frame, "CoverBoltHead%d" % i, _p(bolt[0], bolt[1], ROOF + 3.0), _p(bolt[0], bolt[1], ROOF + 8.0), 6.5 * MM, steel, 6)
	for side: float in [-1.0, 1.0]: # reed valves of the air induction, between cylinders 1-2 and 3-4
		var tag := "R" if side < 0.0 else "L"
		var reed: MeshInstance3D = model._add_box(frame, Vector3(60, 13, 52) * MM, _p(side * 87.0, -34, ROOF + 6.0), silver)
		reed.name = "ReedValveCap" + tag
		model._covers.append(reed)
		for ear: float in [-1.0, 1.0]:
			_rod(frame, "ReedCapEar" + tag, _p(side * 87.0 + ear * 35.0, -22, ROOF - 1.0), _p(side * 87.0 + ear * 35.0, -22, ROOF + 6.0), 7.0 * MM, silver)
			_rod(frame, "ReedCapScrew" + tag, _p(side * 87.0 + ear * 35.0, -22, ROOF + 6.0), _p(side * 87.0 + ear * 35.0, -22, ROOF + 9.0), 4.0 * MM, steel, 6)
		CableMesh.add(frame, "ReedPipe" + tag, PackedVector3Array([_p(side * 87.0, -42, ROOF + 10.0), _p(side * 87.0, -34, ROOF + 18.0),
			_p(side * 87.0, -16, ROOF + 22.0), _p(side * 87.0, 14, ROOF + 24.0)]), 9.0 * MM, silver)
	_rod(frame, "CamSensorBody", _p(0, 47, 134), _p(0, 47, ROOF + 7.0), 9.0 * MM, black)
	model._add_box(frame, Vector3(22, 5, 34) * MM, _p(-3, 41, ROOF + 2.0), black).name = "CamSensorFlange"


# The chain tunnel, part of the block below the gasket and of the head above it: walls close round the chain, open to the sprockets.
static func tunnel(model: Node3D, bank: Node3D, points: PackedVector2Array, deck: float, floor_y: float, x: float) -> void:
	var hull := Geometry2D.convex_hull(points)
	hull.resize(hull.size() - 1)
	var inside := Geometry2D.offset_polygon(hull, GearboxModel.CASE_GAP, Geometry2D.JOIN_ROUND)[0]
	var outside := Geometry2D.offset_polygon(inside, 0.03, Geometry2D.JOIN_ROUND)[0]
	var cast: Material = model._metal_surface(Color(0.48, 0.5, 0.53), 0.48)
	var outer := end_x(model)
	for part: Array in [["TimingTunnel", floor_y, deck], ["TimingTunnelHead", deck, deck + TUNNEL_JOINT * MM]]:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var slice := PackedVector2Array([Vector2(part[1], -9), Vector2(part[2], -9), Vector2(part[2], 9), Vector2(part[1], 9)])
		var whole: PackedVector2Array = Geometry2D.intersect_polygons(outside, slice)[0]
		if part[0] == "TimingTunnel":
			whole = _down_to_covers(model, whole, outside, floor_y)
		_prism(surface, whole, outer, outer + 0.028)
		_prism(surface, whole, x + 0.063, RIGHT * MM + 0.01)
		for wall in Geometry2D.clip_polygons(whole, inside):
			_prism(surface, wall, outer + 0.028, x + 0.063)
		model._covers.append(model._add_part(bank, surface.commit(), cast, part[0]))


# The tunnel's wall goes on down in front of the crank to the edges of the crank and clutch covers, as in Cycle World photo 08.
static func _down_to_covers(model: Node3D, whole: PackedVector2Array, outside: PackedVector2Array, floor_y: float) -> PackedVector2Array:
	var turn := Basis(Vector3.RIGHT, -deg_to_rad(model._spec.slant_deg))
	var pieces := Geometry2D.intersect_polygons(outside, PackedVector2Array([Vector2(floor_y - 0.45, 0), Vector2(floor_y + 0.01, 0), Vector2(floor_y + 0.01, 9), Vector2(floor_y - 0.45, 9)]))
	for cover: Array in [EngineR1M.CRANK_COVER, EngineR1M.CLUTCH_FLANGE]:
		var edge := PackedVector2Array()
		for p in EngineR1M.smooth(cover):
			var q := turn * _p(0, p.x, p.y)
			edge.append(Vector2(q.y + model._crank_y, q.z))
		edge = Geometry2D.offset_polygon(edge, 0.005)[0]
		var left: Array[PackedVector2Array] = []
		for piece in pieces:
			left.append_array(Geometry2D.clip_polygons(piece, edge))
		pieces = left
	for piece in pieces:
		var joined := Geometry2D.merge_polygons(whole, piece)
		if joined.size() == 1:
			whole = joined[0]
	return whole


# A polygon of (up, ahead) carried across from x0 to x1.
static func _prism(surface: SurfaceTool, polygon: PackedVector2Array, x0: float, x1: float) -> void:
	for i in polygon.size():
		var a := polygon[i - 1]
		var b := polygon[i]
		var out := (b - a).orthogonal().normalized()
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out * 0.0005, polygon):
			out = -out
		var normal := Vector3(0, out.x, out.y)
		_triangle(surface, Vector3(x0, a.x, a.y), Vector3(x0, b.x, b.y), Vector3(x1, b.x, b.y), normal)
		_triangle(surface, Vector3(x0, a.x, a.y), Vector3(x1, b.x, b.y), Vector3(x1, a.x, a.y), normal)
	var faces := Geometry2D.triangulate_polygon(polygon)
	for i in range(0, faces.size(), 3):
		for x: float in [x0, x1]:
			var corner := func(k: int) -> Vector3: return Vector3(x, polygon[faces[i + k]].x, polygon[faces[i + k]].y)
			_triangle(surface, corner.call(0), corner.call(1), corner.call(2), Vector3(-1.0 if x == minf(x0, x1) else 1.0, 0, 0))


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var order := [a, b, c]
	if normal.dot(out) < 0.0:
		order = [a, c, b]
		normal = -normal
	for p: Vector3 in order:
		surface.set_normal(normal)
		surface.add_vertex(p)


static func _p(across: float, ahead: float, up: float) -> Vector3:
	return Vector3(across, up, ahead) * MM


# A point off the exhaust face: across, up along the face, and out from it.
static func _on_face(across: float, up: float, out: float) -> Vector3:
	return _p(across, EX_FACE[0] - EX_OUT.y * up + EX_OUT.x * out, EX_FACE[1] + EX_OUT.x * up + EX_OUT.y * out)


static func _slab(parent: Node3D, points: Array, x0: float, x1: float, solid: bool) -> CSGPolygon3D:
	var part := CSGPolygon3D.new()
	var polygon := PackedVector2Array()
	for p: Array in points:
		polygon.append(Vector2(-p[0], p[1]) * MM)
	part.polygon = polygon
	part.depth = (x1 - x0) * MM
	part.rotation.y = PI * 0.5
	part.position.x = x1 * MM
	part.operation = CSGShape3D.OPERATION_UNION if solid else CSGShape3D.OPERATION_SUBTRACTION
	parent.add_child(part)
	return part


# The D-shaped plug tower from `low` to `high`, or its inside at `wall`.
static func _tower(parent: Node3D, across: float, low: float, high: float, wall: float, solid: bool) -> void:
	var outline := PackedVector2Array()
	for p: Array in TOWER:
		outline.append(Vector2(p[0], p[1]) * MM)
	var part := CSGPolygon3D.new()
	part.polygon = Geometry2D.offset_polygon(outline, -wall * MM)[0] if wall > 0.0 else outline
	part.depth = (high - low) * MM
	part.rotation.x = PI * 0.5 # depth runs up, local Y ahead
	part.position = _p(across, 0, low)
	part.operation = CSGShape3D.OPERATION_UNION if solid else CSGShape3D.OPERATION_SUBTRACTION
	parent.add_child(part)


static func _box(parent: Node3D, across: float, half: float, back: float, front: float, low: float, high: float) -> void:
	_slab(parent, [[back, low], [front, low], [front, high], [back, high]], across - half, across + half, true)


static func _hole(parent: Node3D, a: Vector3, b: Vector3, radius_mm: float, solid: bool) -> void:
	var part := CSGCylinder3D.new()
	part.radius = radius_mm * MM
	part.height = a.distance_to(b)
	part.sides = 32 if radius_mm > 15.0 else 20
	part.position = (a + b) * 0.5
	part.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	part.operation = CSGShape3D.OPERATION_UNION if solid else CSGShape3D.OPERATION_SUBTRACTION
	parent.add_child(part)


static func _ball(parent: Node3D, at: Vector3, radius_mm: float) -> void:
	var part := CSGSphere3D.new()
	part.radius = radius_mm * MM
	part.radial_segments = 16
	part.rings = 8
	part.position = at
	parent.add_child(part)


static func _rod(parent: Node3D, label: String, a: Vector3, b: Vector3, radius: float, mat: Material, sides := 20) -> void:
	var part: MeshInstance3D = EngineModel._add_cyl(parent, radius, a.distance_to(b), (a + b) * 0.5, mat)
	(part.mesh as CylinderMesh).radial_segments = sides
	part.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	part.name = label


# The outline moved in by a wall, open down to `foot`.
static func _inset(points: Array, wall: float, foot: float) -> Array:
	var out: Array = []
	for p: Array in points:
		var from := Vector2(p[0], p[1])
		var middle := Vector2(5.0, points[0][1])
		var moved := Vector2(from.x - signf(from.x - middle.x) * wall, minf(from.y, ROOF - wall))
		if is_equal_approx(from.y, points[0][1]):
			moved.y = foot
		out.append([moved.x, moved.y])
	return out


static func _rim(points: Array, lip: float, low: float, high: float) -> Array:
	var front: float = points[0][0] + lip
	var back: float = points[-1][0] - lip
	return [[front, low], [front, high], [back, high], [back, low]]
