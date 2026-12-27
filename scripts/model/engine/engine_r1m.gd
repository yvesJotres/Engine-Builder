extends RefCounted

# The outside of the 2015 YZF-R1/R1M engine: covers, lower case, sump, oil and water parts.
# Outlines are traced from photographs, in millimetres ahead of and above the crank centre with the bike upright.
# RIGHT SIDE: Cycle World photo 08, scaled on the 1405 mm wheelbase. SUMP, FILTER, SIGHT GLASS: Cycle World cutaway 14, moved
# 60 mm back so that its pan flange ends where photo 08 has it. Sources, method and gaps: docs/engine_block_references.md.
# ESTIMATES: no photo gives sizes across the bike. Those are fitted between the drawn crankcase ends and marked "across".

const MM := Units.MM_TO_SCENE
const GearboxModel := preload("res://scripts/model/bike/gearbox_model.gd")
const FrontR1M := preload("res://scripts/model/bike/parts/front_r1m.gd")
const PRESET := "yamaha_yzf_r1m"
const TO_YZ := Transform2D(Vector2(0, MM), Vector2(MM, 0), Vector2.ZERO) # (ahead, up) mm -> local (Y, Z)
const ANGLES := 144

const CLUTCH_FLANGE := [[-116, 197], [-95, 201], [-81, 207], [-64, 197], [-44, 188], [-29, 177], [-14, 173], [-12, 158], [-14, 136],
	[-14, 110], [-20, 100], [-22, 83], [-24, 60], [-26, 47], [-37, 39], [-56, 17], [-71, -2], [-76, -17], [-90, -21], [-103, -16],
	[-120, -19], [-129, -26], [-142, -24], [-151, -13], [-182, -8], [-198, -12], [-208, 1], [-207, 20], [-213, 43], [-222, 59],
	[-221, 75], [-219, 104], [-217, 127], [-213, 144], [-200, 149], [-179, 166], [-160, 178], [-151, 187], [-131, 188]]
const CLUTCH_BOLTS := [[-151, 177], [-80, 197], [-22, 166], [-23, 116], [-35, 53], [-86, -9], [-136, -19], [-198, -1], [-217, 65], [-203, 138]]
const CLUTCH_DOME := [-135, 78, 72, 89] # centre ahead, up; half width, half height
const CLUTCH_BOSS := 41.0 # radius of the round boss on the clutch centre
const FILLER := [-74, 141, 18] # oil filler cap: ahead, up, radius
const RELEASE_DIR := Vector2(-28, -113) # the clutch lever shaft leaves the cover downward, its splined end below
const CRANK_COVER := [[-24, 62], [-9, 63], [-2, 51], [21, 46], [34, 44], [42, 37], [43, 21], [57, -5], [55, -18], [43, -22], [41, -41],
	[22, -50], [16, -62], [1, -62], [-3, -51], [-24, -44], [-38, -25], [-51, -24], [-55, -13], [-47, -1], [-48, 17], [-37, 34], [-26, 47]]
const CRANK_BOLTS := [[-18, 56], [35, 37], [46, -10], [8, -55], [-47, -16]]
const BLOCK_END := [[-10, 87], [80, 26], [145, 110], [150, 123], [126, 145], [120, 167], [30, 216], [6, 163], [8, 124]]
const BLOCK_RIBS := [[[58, 168], [7, 75]], [[118, 128], [64, 38]]]
const BLOCK_PANELS := [[[55, 161], [109, 131], [97, 104], [47, 135]], [[39, 123], [87, 93], [66, 54], [16, 85]]]
# the top edge stays inside the drawn crankcase, the rest is the photo's
const LOWER_CASE := [[-196, -41], [-57, -45], [0, -54], [92, -34], [118, -8], [125, -21], [117, -77], [103, -117], [38, -160], [-187, -135]]
const PAN := [[-184, -131], [36, -156], [30, -178], [-100, -180], [-120, -175], [-159, -159], [-184, -153]]
const SEAM := [[-190, -129], [40, -155], [40, -163], [-190, -137]]
# shortcut: the photo's bowl reaches 227 mm below the crank, but the drawn collectors run through that place; give it its full
# depth when the headers follow the real ones
const BOWL := [[66, -150], [54, -188], [36, -196], [-40, -200], [-84, -164], [-110, -152]]
const TUNNEL_FOOT := 42.0 # the cam chain tunnel's foot along the cylinders, 19 mm on below BLOCK_END to stand behind the cover's rim
# The gearbox half of the case. Its back follows the shafts it holds: selector shaft, drum, output shaft (cutaways 14 and 15).
const GEARBOX := [[-30, 160], [-148, 168], [-174, 160], [-186, 140], [-194, 112], [-209, 84], [-211, 20], [-209, -44], [-60, -48], [-40, 60]]
const GEARBOX_SPLIT := [[-215, 30], [-215, 18], [-52, -2], [-52, 10]] # the joint of the case halves, through both shafts
const GEARBOX_RIGHT := -100.0 # across: about 200 mm wide in cutaway 15, scaled on the 86.9 mm between its injectors
const GEARBOX_LEFT := 104.0 # across: up to the front sprocket
const PICKUP := [3, -184]
const DRAIN := [41, -190]
const PAN_BOLTS := [-160, -121, -46, 20] # ahead, along the seam
const FILTER := [70, -105, 32] # ahead, up, radius: 64 mm can
const SIGHT_GLASS := [-32, -92, 19]
const PRESSURE_SWITCH := [24, -102, 11]
const PUMP := [-137, -68, 47] # water pump housing: ahead, up, radius
const PUMP_PIPE := [[-130, -69], [-111, -74], [-64, -94], [1, -110], [67, -118], [94, -115], [104, -100]]
const PUMP_HOSE := [[-128, -120], [-86, -131], [-30, -140], [35, -144], [68, -141], [87, -130]]
# clutch cable, to the lever under the cover: across to the right, ahead, up. The first two, round the front of the frame spar, and
# all the sizes across are ESTIMATES
const CLUTCH_CABLE := [[170, 270, 331], [193, 290, 221], [193, 242, 45], [193, 193, -9], [193, 113, -64], [193, 33, -94], [193, -32, -87]]
const PIPE_RADIUS := 11.5
# From the pump round the front of the case, [across, ahead, up]: photos in Yamaha's recall bulletin M2015-013R, steps 6 to 9. The
# steel pipe comes down from the radiator, the black one goes up into the block. Exact places are ESTIMATES that clear the headers.
const RETURN_FRONT := [[-140, 118, -112], [-104, 121, -112], [-86, 128, -100], [-85, 138, -80], [-87, 142, -30], [-87, 140, 14], [-102, 124, 41], [-150, 124, 41],
	[-179, 146, 37], [-179, 190, 48]]
# where the cooler's two lines leave the front of the case: beside the filter, and on the right. Which one is the way out is an ESTIMATE.
const COOLER_OUT := [108, 100, -118]
const COOLER_BACK := [-112, 112, -72]
const FEED_FRONT := [[-118, 116, -140], [-55, 118, -140], [-12, 126, -130], [0, 140, -104], [0, 143, -20], [0, 140, 34], [0, 130, 70], [0, 100, 90]]

const CASE_HALF := 125.0 # across: lower case below the crank; the pump stands about 25 mm outboard of the gearbox in cutaway 15
const PAN_HALF := 100.0 # across: the row of pan bolts along the back of cutaway 15
const BOWL_HALF := 40.0 # across: 0.39 of the pan's width in the rear cutaway photo


# ---- castings on the engine ----

# The crankcase: the crank chamber, the clutch chamber behind the traced cover and the narrower gearbox between them, one mesh
# about the crank in the leaning engine's own space. half: the crank chamber's half length, scene units.
static func crankcase(spec: EngineSpec, chamber: ArrayMesh, half: float) -> ArrayMesh:
	var upright := Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(spec.slant_deg)))
	var end := half / MM
	var main := GearboxModel.mainshaft_position(Vector3.ZERO, spec) / MM
	var output := GearboxModel.countershaft_position(Vector3.ZERO, spec) / MM
	var bell := []
	for p in smooth(CLUTCH_FLANGE, 1):
		var q := Vector2(main.z, main.y).lerp(p, 0.96)
		bell.append([q.x, q.y])
	# The mainshaft, countershaft and shift spindle pass through the case. ESTIMATE: hole sizes, just clear of the shafts.
	var spindle := Vector2(output.z - 10.0, output.y + 130.0)
	var holes := [[Vector2(main.z, main.y), 7.0], [Vector2(output.z, output.y), 7.0], [spindle, 8.0]]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_open_to_balancer(surface, spec, chamber, end)
	var parts: Array[ArrayMesh] = [slab(GEARBOX, GEARBOX_RIGHT, GEARBOX_LEFT, 7.0, 1, holes), slab(bell, 2.0 - end, GEARBOX_RIGHT + 25.0, 6.0, 0, holes)]
	# the joint runs along both shafts, so it stops short of each
	var joint: Array[PackedVector2Array] = [smooth(GEARBOX_SPLIT, 0)]
	for hole: Array in holes:
		var cut: Array[PackedVector2Array] = []
		for piece in joint:
			cut.append_array(Geometry2D.clip_polygons(piece, _ellipse(hole[0], hole[1], hole[1])))
		joint = cut
	for piece in joint:
		parts.append(slab(Array(piece).map(func(q: Vector2) -> Array: return [q.x, q.y]), GEARBOX_RIGHT + 4.0, GEARBOX_LEFT - 4.0, 1.0, 0))
	# bearing housings on the sprocket side
	for hole: Array in [[Vector2(main.z, main.y), 31.0, 7.0], [Vector2(output.z, output.y), 36.0, 5.0], [spindle, 15.0, 9.0]]:
		var ring := []
		for p in _ellipse(hole[0], hole[1], hole[1]):
			ring.append([p.x, p.y])
		parts.append(slab(ring, GEARBOX_LEFT - 8.0, GEARBOX_LEFT + hole[2], 2.0, 0, holes))
	# ribs down the back, in line with the joint's bolts
	for i in 4:
		var x := lerpf(GEARBOX_RIGHT + 18.0, GEARBOX_LEFT - 18.0, i / 3.0)
		parts.append(slab([[-188, 118], [-211, 88], [-216, 60], [-216, -40], [-200, -40], [-178, 100]], x - 3.5, x + 3.5, 1.5, 0))
		var boss := []
		for p in _ellipse(Vector2(-209, 24), 9.0, 20.0):
			boss.append([p.x, p.y])
		parts.append(slab(boss, x - 9.0, x + 9.0, 3.0, 0))
	for part in parts:
		surface.append_from(part, 0, upright)
	return preload("res://scripts/model/parts/mesh_finish.gd").commit(surface, 40.0, true)


# The crank chamber without its front wall, and the balance shaft's hollow chamber in its place: walls and end plates that clear
# the turning weight and the idler gear. ESTIMATE: the size follows the drawn balance shaft. All in the leaning engine's space.
static func _open_to_balancer(surface: SurfaceTool, spec: EngineSpec, chamber: ArrayMesh, end: float) -> void:
	var model := load("res://scripts/model/engine/engine_model.gd")
	var front: float = model.crankcase_radius(spec) / MM
	var wall := spec.bore_mm * 0.04
	var low := front
	var faces := chamber.get_faces()
	for i in range(0, faces.size(), 3):
		var tri := [faces[i] / MM, faces[i + 1] / MM, faces[i + 2] / MM]
		var normal: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0]).normalized()
		if absf(normal.z) > 0.99 and tri.all(func(p: Vector3) -> bool: return p.z > front - wall - 0.1):
			for p: Vector3 in tri:
				low = minf(low, p.y)
			continue
		for k in 3:
			surface.set_normal(-normal)
			surface.add_vertex(faces[i + k])
	var shaft: Vector3 = model.balance_offset(spec) / MM
	var sweep: float = EngineSpec.BALANCER_RADIUS * Units.M_TO_SCENE / MM + model.BALANCER_WEIGHT_RADIUS / MM + 2.5
	var teeth := float(model.BALANCE_TEETH + 2 * model.IDLER_TEETH)
	var idler: Vector3 = shaft * (0.5 * model.BALANCE_TEETH + 1.5 * model.IDLER_TEETH) / teeth
	var idler_tip: float = shaft.length() * (0.5 * model.IDLER_TEETH + 1.0) / teeth + 2.5
	var hulls := []
	for metal: float in [0.0, wall]:
		var points := _ellipse(Vector2(shaft.z, shaft.y), sweep + metal, sweep + metal)
		points.append_array(_ellipse(Vector2(idler.z, idler.y), idler_tip + metal, idler_tip + metal))
		hulls.append(Geometry2D.convex_hull(points).slice(1))
	var ahead := PackedVector2Array([Vector2(front - wall, -front * 3), Vector2(front * 4, -front * 3), Vector2(front * 4, front * 3), Vector2(front - wall, front * 3)])
	var nose: PackedVector2Array = Geometry2D.intersect_polygons(hulls[1], ahead)[0]
	var old_wall := PackedVector2Array([Vector2(front - wall, low), Vector2(front, low), Vector2(front, front), Vector2(front - wall, front)])
	for part: PackedVector2Array in Geometry2D.clip_polygons(Geometry2D.merge_polygons(nose, old_wall)[0], hulls[0]):
		surface.append_from(slab(_pairs(part), 1.0 - end, end - 1.0, 0.2, 0), 0, Transform3D.IDENTITY)
	for side: float in [-1.0, 1.0]:
		surface.append_from(slab(_pairs(nose), minf(side * end, side * (end - wall)), maxf(side * end, side * (end - wall)), 0.5, 0), 0, Transform3D.IDENTITY)


static func _pairs(outline: PackedVector2Array) -> Array:
	return Array(outline).map(func(p: Vector2) -> Array: return [p.x, p.y])


# BLOCK_END in the engine's own (Y, Z): the outside of the cam chain tunnel.
static func block_end(model: Node3D) -> PackedVector2Array:
	var turn := Basis(Vector3.RIGHT, -deg_to_rad(model._spec.slant_deg))
	var out := PackedVector2Array()
	for p: Array in BLOCK_END:
		var q := turn * _at([0.0, p[0], p[1]])
		out.append(Vector2(q.y + model._crank_y, q.z))
	return out


static func build(model: Node3D, case_material: Material) -> void:
	var frame := Node3D.new()
	frame.name = "R1MCastings"
	frame.position = Vector3(0, model._crank_y, 0)
	frame.basis = Basis(Vector3.RIGHT, -deg_to_rad(model._spec.slant_deg)) # the photo's upright axes inside the leaning engine
	model.add_child(frame)
	var alu := case_material
	var steel := Materials.steel()
	var dark := Materials.named("dark")

	_cover(model, frame, "LowerCrankcase", slab(LOWER_CASE, -CASE_HALF, GEARBOX_LEFT, 5.0, 0), alu)
	# ahead of the sprocket it is as wide on the left as on the right
	_cover(model, frame, "LowerCrankcaseFront", slab([[-88, -40]] + LOWER_CASE.slice(1, 9) + [[-88, -148]], 0.0, CASE_HALF, 5.0, 0), alu)
	_cover(model, frame, "PanFlange", slab(SEAM, -PAN_HALF - 8.0, PAN_HALF + 8.0, 1.0, 0), alu)
	_cover(model, model, "OilPan", slab(PAN, -PAN_HALF, PAN_HALF, 6.0, 0), alu) # the oil system and the clearance checks look for it here
	model.get_node("OilPan").transform = frame.transform
	_cover(model, frame, "SumpBowl", slab(BOWL, -BOWL_HALF, BOWL_HALF, 14.0), alu)
	for side: float in [-1.0, 1.0]:
		for i in PAN_BOLTS.size():
			var ahead: float = PAN_BOLTS[i]
			var seam := lerpf(-133.0, -159.0, (ahead + 190.0) / 230.0)
			var x := side * (PAN_HALF + 3.0)
			_tube(frame, "PanBoltBoss", [[x, ahead, seam + 24.0], [x, ahead, seam - 14.0]], 9.0, alu)
			_tube(frame, "PanBolt", [[x, ahead, seam - 14.0], [x, ahead, seam - 20.0]], 5.5, steel, 6)
	# two more at each end: Yamaha's bulletin M2023-002 shows 12 bolts round the strainer cover
	for x: float in [-50.0, 50.0]:
		for end: Array in [[-186.0, -133.0], [36.0, -159.0]]:
			_tube(frame, "PanBolt", [[x, end[0], end[1] - 8.0], [x, end[0], end[1] - 20.0]], 5.5, steel, 6)
	_tube(frame, "SumpDrainBolt", [[0, DRAIN[0], DRAIN[1]], [0, DRAIN[0] + 3, DRAIN[1] - 14]], 8.5, steel, 6)

	# left side of the lower case
	_tube(frame, "SightGlassRim", [[CASE_HALF - 2, SIGHT_GLASS[0], SIGHT_GLASS[1]], [CASE_HALF + 7, SIGHT_GLASS[0], SIGHT_GLASS[1]]], SIGHT_GLASS[2], alu)
	_tube(frame, "SightGlass", [[CASE_HALF, SIGHT_GLASS[0], SIGHT_GLASS[1]], [CASE_HALF + 8, SIGHT_GLASS[0], SIGHT_GLASS[1]]], SIGHT_GLASS[2] * 0.7, dark)
	_tube(frame, "OilPressureSwitchBoss", [[CASE_HALF - 2, PRESSURE_SWITCH[0], PRESSURE_SWITCH[1]], [CASE_HALF + 9, PRESSURE_SWITCH[0], PRESSURE_SWITCH[1]]], PRESSURE_SWITCH[2], alu)
	_tube(frame, "OilPressureSwitch", [[CASE_HALF + 8, PRESSURE_SWITCH[0], PRESSURE_SWITCH[1]], [CASE_HALF + 20, PRESSURE_SWITCH[0], PRESSURE_SWITCH[1]]], 7.0, dark)

	# the case wall that the clutch cover is bolted to, open round the mainshaft
	var case_end: float = model._shaft_len * 0.5 + model._spec.bore_mm * MM * 0.25
	var main := GearboxModel.mainshaft_position(Vector3.ZERO, model._spec) / MM
	var opening := _ellipse(Vector2(main.z, main.y), 30.0, 30.0)
	_cover(model, frame, "ClutchCoverWall", FrontR1M.plate(smooth(CLUTCH_FLANGE), [opening], 0.01 - case_end, 0.13 - case_end, TO_YZ), alu)
	_build_block_end(model, frame)
	_build_water_pump(frame, alu, steel, dark)


# On the outside of the cam chain tunnel: two ribs from the top to the foot and two raised panels between them.
static func _build_block_end(model: Node3D, frame: Node3D) -> void:
	var casting: Material = model._mat(Color(0.48, 0.5, 0.53), 0.48)
	var wall: float = (model.primary_gear_x() - 0.12 - model.TIMING_LANE * 0.5) / MM + 10.0 # the tunnel's outer face, 10 mm out
	for i in 2:
		_cover(model, frame, "BlockPanel%d" % i, slab(BLOCK_PANELS[i], wall - 14.0, wall - 9.0, 2.0), casting)
		var rib: Array = BLOCK_RIBS[i]
		var bar := _tube(frame, "BlockRib%d" % i, [[wall - 10.0, rib[0][0], rib[0][1]], [wall - 10.0, rib[1][0], rib[1][1]]], 8.0, casting)
		bar.set_meta("traced", true)
		model._covers.append(bar)


static func _build_water_pump(frame: Node3D, alu: Material, steel: Material, dark: Material) -> void:
	var c := Vector2(PUMP[0], PUMP[1])
	var r: float = PUMP[2]
	var circle := _ellipse(c, r, r)
	var x := -CASE_HALF
	var housing := loft(c, [[x + 4.0, circle, 1.0], [x - 12.0, circle, 1.0], [x - 14.0, circle, 0.95], [x - 18.0, circle, 0.86],
		[x - 25.0, circle, 0.62], [x - 28.0, circle, 0.40]], -1.0)
	_part(frame, "WaterPumpHousing", housing, alu)
	for i in 4:
		var at := c + Vector2.from_angle(PI * 0.25 + i * PI * 0.5) * (r + 2.0)
		_tube(frame, "WaterPumpBoss", [[x + 2, at.x, at.y], [x - 13, at.x, at.y]], 8.5, alu)
		_tube(frame, "WaterPumpBolt", [[x - 13, at.x, at.y], [x - 18, at.x, at.y]], 5.5, steel, 6)
	# delivery pipe out of the housing's centre, and the inlet elbow low on it
	var out := x - 34.0
	var route := [[x - 20.0, PUMP_PIPE[0][0], PUMP_PIPE[0][1]]]
	for p: Array in PUMP_PIPE:
		route.append([out, p[0], p[1]])
	route.append_array(RETURN_FRONT) # on to the radiator's lower hose (cooling_r1m.gd)
	_cable(frame, "WaterPumpPipe", route, PIPE_RADIUS, alu)
	_tube(frame, "WaterPumpElbow", [[out, -118, -72], [out, -84, -86]], PIPE_RADIUS + 3.0, alu)
	_tube(frame, "WaterPumpInlet", [[x - 14.0, -132, -100], [x - 22.0, -100, -128]], PIPE_RADIUS + 4.0, alu)
	route = []
	for p: Array in PUMP_HOSE.slice(1):
		route.append([x - 26.0, p[0], p[1]])
	route.push_front([x - 22.0, -104, -127])
	route.append_array(FEED_FRONT)
	_cable(frame, "WaterPumpHose", route, PIPE_RADIUS + 1.0, dark)
	_tube(frame, "BlockInletFlange", [[0, 100, 90], [0, 117, 78]], PIPE_RADIUS + 5.0, dark)
	for side: float in [-1.0, 1.0]:
		_tube(frame, "BlockInletLug", [[side * 17.0, 101, 91], [side * 17.0, 113, 82]], 7.0, dark)
		_tube(frame, "BlockInletBolt", [[side * 17.0, 113, 82], [side * 17.0, 117, 79]], 4.6, steel, 6)
	# saddle that holds the steel pipe to the case
	_tube(frame, "WaterPipeSaddle", [[-87, 141, -26], [-87, 141, -12]], PIPE_RADIUS + 2.0, steel)
	_tube(frame, "WaterPipeSaddleLeg", [[-70, 141, -19], [-70, 122, -19]], 6.0, steel)
	_tube(frame, "WaterPipeSaddleFoot", [[-76, 141, -19], [-66, 141, -19]], 6.0, steel)
	_tube(frame, "WaterPumpHoseClamp", [[x - 24.0, -92, -130], [x - 24.5, -84, -131.5]], PIPE_RADIUS + 2.2, steel)


# Spin-on oil filter on the left of the lower case; returns its centre in the model's own space.
static func build_filter(model: Node3D) -> Vector3:
	var frame := model.get_node("R1MCastings") as Node3D
	var dark := Materials.named("dark")
	var near := CASE_HALF
	var housing := Node3D.new()
	housing.name = "OilFilterHousing"
	housing.transform = frame.transform
	model.add_child(housing)
	_tube(housing, "OilFilterCover", [[near - 2, FILTER[0], FILTER[1]], [near + 6, FILTER[0], FILTER[1]]], FILTER[2] + 5.0, model.get_node("CrankcaseCover").material_override)
	var can := _ellipse(Vector2(FILTER[0], FILTER[1]), FILTER[2], FILTER[2])
	var shell := loft(Vector2(FILTER[0], FILTER[1]), [[near + 5, can, 1.0], [near + 52, can, 1.0], [near + 60, can, 0.93], [near + 64, can, 0.78], [near + 65, can, 0.5]], 1.0)
	_part(housing, "OilFilterCup", shell, dark)
	return frame.transform * _at([near - 10.0, FILTER[0], FILTER[1]])


# A point (ahead, up) in millimetres on the bike's centre line, in the model's own space.
static func point(model: Node3D, at: Array) -> Vector3:
	return (model.get_node("R1MCastings") as Node3D).transform * _at([0.0, at[0], at[1]])


# ---- covers on the clutch node, whose origin is the mainshaft axis ----

# main: the mainshaft from the crank, (ahead, up) mm. base: the case wall round the primary gears, (Y, Z) in scene units.
# u runs outboard. gear_u: face past the driven gear. top_u: the dome's flat. min_radius: what the cover must clear, mm.
static func clutch_cover(main: Vector2, base: PackedVector2Array, foot_u: float, gear_u: float, top_u: float, min_radius: float) -> ArrayMesh:
	var hull := PackedVector2Array()
	for p in base:
		hull.append(Vector2(p.y, p.x) / MM + main)
	var flange := smooth(CLUTCH_FLANGE)
	for i in flange.size(): # the trace is good to a few millimetres: never closer to the gear than its clearance
		var from := flange[i] - main
		flange[i] = main + from.normalized() * maxf(from.length(), min_radius)
	var dome := _ellipse(Vector2(CLUTCH_DOME[0], CLUTCH_DOME[1]), CLUTCH_DOME[2], CLUTCH_DOME[3])
	var boss := _ellipse(main, CLUTCH_BOSS, CLUTCH_BOSS)
	var rings := [[foot_u, hull, 1.0], [gear_u, hull, 1.0], [gear_u, flange, 1.0], [gear_u + 0.07, flange, 1.0], [gear_u + 0.085, flange, 0.98],
		[gear_u + 0.11, flange, 0.90], [gear_u + 0.13, dome, 1.03], [top_u - 0.07, dome, 0.99], [top_u - 0.03, dome, 0.95], [top_u, dome, 0.84],
		[top_u, boss, 1.16], [top_u - 0.018, boss, 1.10], [top_u - 0.018, boss, 1.04], [top_u + 0.012, boss, 1.0], [top_u + 0.02, boss, 0.95]]
	return loft(main, rings.map(func(ring: Array) -> Array: return [-ring[0] / MM, ring[1], ring[2]]), -1.0, main)


static func crank_end_cover(main: Vector2, foot_u: float, top_u: float) -> ArrayMesh:
	var outline := smooth(CRANK_COVER)
	var dish := _ellipse(Vector2.ZERO, 37.0, 37.0)
	var rings := [[foot_u, outline, 1.0], [top_u - 0.07, outline, 1.0], [top_u - 0.055, outline, 0.97], [top_u - 0.045, dish, 1.12], [top_u - 0.01, dish, 1.0], [top_u, dish, 0.90]]
	return loft(Vector2.ZERO, rings.map(func(ring: Array) -> Array: return [-ring[0] / MM, ring[1], ring[2]]), -1.0, main)


static func clutch_cover_fittings(parent: Node3D, main: Vector2, gear_u: float, top_u: float, crank_u: float, casting: Material) -> void:
	var steel := Materials.steel()
	var dark := Materials.named("dark")
	var u := -(gear_u + 0.085) / MM
	for set: Array in [["ClutchCoverBolt", CLUTCH_BOLTS, u], ["CrankCoverBolt", CRANK_BOLTS, -(crank_u - 0.055) / MM]]:
		for i in set[1].size():
			var at := Vector2(set[1][i][0], set[1][i][1]) - main
			var x: float = set[2]
			_tube(parent, "%sBoss%d" % [set[0], i], [[x + 8.0, at.x, at.y], [x - 2.0, at.x, at.y]], 8.5, casting)
			_tube(parent, "%s%d" % [set[0], i], [[x - 2.0, at.x, at.y], [x - 3.5, at.x, at.y]], 6.5, steel)
			_tube(parent, "%sHead%d" % [set[0], i], [[x - 3.5, at.x, at.y], [x - 8.0, at.x, at.y]], 4.6, steel, 6)
	var filler := Vector2(FILLER[0], FILLER[1]) - main
	var top := -top_u / MM
	_tube(parent, "OilFillerNeck", [[u + 4.0, filler.x, filler.y], [top + 2.0, filler.x, filler.y]], FILLER[2] + 1.5, casting)
	_tube(parent, "OilFillerCap", [[top + 2.0, filler.x, filler.y], [top - 5.0, filler.x, filler.y]], FILLER[2], dark)
	var grip := Vector2.from_angle(deg_to_rad(-50)) * 13.0
	_tube(parent, "OilFillerGrip", [[top - 6.0, filler.x - grip.x, filler.y - grip.y], [top - 6.0, filler.x + grip.x, filler.y + grip.y]], 3.5, dark)


# Turns the clutch release so that its lever shaft points down and its cable forward. Its x then runs the other way.
static func release_basis() -> Basis:
	var down := RELEASE_DIR.normalized()
	return Basis(Vector3.LEFT, Vector3(0, down.y, down.x), Vector3(0, down.x, -down.y))


# The clutch cover's edge as the release sees it: (Y, Z) in the turned frame.
static func release_wall(main: Vector2) -> PackedVector2Array:
	var turn := release_basis().inverse()
	var wall := PackedVector2Array()
	for p in smooth(CLUTCH_FLANGE):
		var q := turn * Vector3(0, (p.y - main.y) * MM, (p.x - main.x) * MM)
		wall.append(Vector2(q.y, q.z))
	return wall


# ---- mesh helpers, all in (ahead, up) millimetres ----

# Corner cutting, so that a hand traced outline reads as a casting.
static func smooth(points: Array, passes := 2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in points:
		out.append(Vector2(p[0], p[1]))
	for k in passes:
		var next := PackedVector2Array()
		for i in out.size():
			var b := out[(i + 1) % out.size()]
			next.append(out[i].lerp(b, 0.25))
			next.append(out[i].lerp(b, 0.75))
		out = next
	return out


# A solid between two planes across the bike, its edges bevelled at both ends.
static func slab(points: Array, x0: float, x1: float, bevel: float, passes := 1, holes: Array = []) -> ArrayMesh:
	var outline := smooth(points, passes)
	var n := outline.size()
	var area := 0.0
	for i in n:
		area += outline[i - 1].cross(outline[i])
	if area < 0.0:
		outline.reverse()
	var inner := PackedVector2Array()
	for i in n:
		var a := (outline[i] - outline[i - 1]).normalized()
		var b := (outline[(i + 1) % n] - outline[i]).normalized()
		inner.append(outline[i] + (a.orthogonal() + b.orthogonal()).normalized() * -bevel)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [[x0, inner], [x0 + bevel, outline], [x1 - bevel, outline], [x1, inner]]
	var middle := Vector2.ZERO
	for p in outline:
		middle += p / n
	for k in 3:
		for i in n:
			var j := (i + 1) % n
			var quad := [_at([rings[k][0], rings[k][1][i].x, rings[k][1][i].y]), _at([rings[k][0], rings[k][1][j].x, rings[k][1][j].y]),
				_at([rings[k + 1][0], rings[k + 1][1][j].x, rings[k + 1][1][j].y]), _at([rings[k + 1][0], rings[k + 1][1][i].x, rings[k + 1][1][i].y])]
			var edge := outline[j] - outline[i]
			var out := Vector3(k - 1.0, -edge.x, edge.y).normalized()
			_face(surface, [quad[0], quad[1], quad[2]], out)
			_face(surface, [quad[0], quad[2], quad[3]], out)
	var caps: Array[PackedVector2Array] = [inner]
	for hole: Array in holes:
		var at: Vector2 = hole[0]
		var round := _ellipse(at, hole[1], hole[1])
		var cut: Array[PackedVector2Array] = []
		for piece in caps: # split at the hole's centre first, so that no piece is left with an island in it
			for side: float in [-1000.0, 1000.0]:
				var half := PackedVector2Array([Vector2(at.x, -1000), Vector2(at.x + side, -1000), Vector2(at.x + side, 1000), Vector2(at.x, 1000)])
				for part in Geometry2D.intersect_polygons(piece, half):
					cut.append_array(Geometry2D.clip_polygons(part, round))
		caps = cut
		if Geometry2D.is_point_in_polygon(at, inner):
			for i in round.size():
				var a := round[i]
				var b := round[(i + 1) % round.size()]
				var out := (at - (a + b) * 0.5).normalized()
				for face: Array in [[[x0, a], [x0, b], [x1, b]], [[x0, a], [x1, b], [x1, a]]]:
					_face(surface, face.map(func(c: Array) -> Vector3: return _at([c[0], c[1].x, c[1].y])), Vector3(0, out.y, out.x))
	for piece in caps:
		var order := Geometry2D.triangulate_polygon(piece)
		for t in range(0, order.size(), 3):
			for end: Array in [[x0, -1.0], [x1, 1.0]]:
				_face(surface, [0, 1, 2].map(func(c: int) -> Vector3: return _at([end[0], piece[order[t + c]].x, piece[order[t + c]].y])), Vector3(end[1], 0, 0))
	return preload("res://scripts/model/parts/mesh_finish.gd").commit(surface, 40.0, true)


# Rings [x, outline, scale about its own middle] joined into one open-backed shell round `centre`, closed at the last ring.
# side: the way the closed end faces. origin: the (ahead, up) point that becomes the mesh's own origin.
static func loft(centre: Vector2, rings: Array, side: float, origin := Vector2.ZERO) -> ArrayMesh:
	var lines: Array[PackedVector3Array] = []
	for ring: Array in rings:
		var outline: PackedVector2Array = ring[1]
		var middle := Rect2(outline[0], Vector2.ZERO)
		for p in outline:
			middle = middle.expand(p)
		var scaled := PackedVector2Array()
		for p in outline:
			scaled.append(middle.get_center().lerp(p, ring[2]))
		var line := PackedVector3Array()
		for i in ANGLES:
			var reach := 0.0
			var ray := Vector2.from_angle(TAU * i / ANGLES)
			for k in scaled.size():
				var hit: Variant = Geometry2D.segment_intersects_segment(centre, centre + ray * 1000.0, scaled[k], scaled[(k + 1) % scaled.size()])
				if hit != null:
					reach = maxf(reach, centre.distance_to(hit))
			var p := centre + ray * reach - origin
			line.append(_at([ring[0], p.x, p.y]))
		lines.append(line)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hub := _at([rings[-1][0], centre.x - origin.x, centre.y - origin.y])
	for k in lines.size() - 1:
		var normals := PackedVector3Array()
		for i in ANGLES:
			var round_way := lines[k][(i + 1) % ANGLES] - lines[k][i - 1] + lines[k + 1][(i + 1) % ANGLES] - lines[k + 1][i - 1]
			normals.append((lines[k + 1][i] - lines[k][i]).cross(round_way).normalized() * side) # outward
		for i in ANGLES:
			var j := (i + 1) % ANGLES
			var corners := [[lines[k][i], normals[i]], [lines[k][j], normals[j]], [lines[k + 1][j], normals[j]], [lines[k + 1][i], normals[i]]]
			for tri: Array in [[0, 1, 2], [0, 2, 3]]:
				_corners(surface, tri.map(func(c: int) -> Array: return corners[c]))
	for i in ANGLES:
		_face(surface, [lines[-1][i], lines[-1][(i + 1) % ANGLES], hub], Vector3(side, 0, 0))
	return preload("res://scripts/model/parts/mesh_finish.gd").commit(surface, 40.0, true)


static func _face(surface: SurfaceTool, corners: Array, normal: Vector3) -> void:
	_corners(surface, corners.map(func(c: Vector3) -> Array: return [c, normal]))


# Godot draws the side whose corners run clockwise
static func _corners(surface: SurfaceTool, corners: Array) -> void:
	var turned: Vector3 = (corners[1][0] - corners[0][0]).cross(corners[2][0] - corners[0][0])
	for k: int in ([0, 2, 1] if turned.dot(corners[0][1] + corners[1][1] + corners[2][1]) > 0.0 else [0, 1, 2]):
		surface.set_normal(corners[k][1])
		surface.add_vertex(corners[k][0])


static func _at(p: Array) -> Vector3: # [across, ahead, up] mm
	return Vector3(p[0], p[2], p[1]) * MM


static func _ellipse(centre: Vector2, half_width: float, half_height: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 72:
		out.append(centre + Vector2.from_angle(TAU * i / 72.0) * Vector2(half_width, half_height))
	return out


static func _part(parent: Node3D, part_name: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.material_override = material
	parent.add_child(part, true)
	return part


# A casting that goes see-through in the inspection view.
static func _cover(model: Node3D, frame: Node3D, part_name: String, mesh: Mesh, material: Material) -> void:
	var part := _part(frame, part_name, mesh, material)
	part.set_meta("traced", true)
	model._covers.append(part)


static func _tube(parent: Node3D, part_name: String, ends: Array, radius: float, material: Material, sides := 28) -> MeshInstance3D:
	var from := _at(ends[0])
	var to := _at(ends[1])
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * MM
	mesh.bottom_radius = radius * MM
	mesh.height = from.distance_to(to)
	mesh.radial_segments = sides
	mesh.rings = 1
	var part := _part(parent, part_name, mesh, material)
	part.position = (from + to) * 0.5
	part.quaternion = Quaternion(Vector3.UP, (to - from).normalized()) if absf((to - from).normalized().y) < 0.9999 else Quaternion.IDENTITY
	return part


static func _cable(parent: Node3D, part_name: String, route: Array, radius: float, material: Material) -> void:
	var points := PackedVector3Array()
	for p: Array in route:
		points.append(_at(p))
	CableMesh.add(parent, part_name, points, radius * MM, material)
