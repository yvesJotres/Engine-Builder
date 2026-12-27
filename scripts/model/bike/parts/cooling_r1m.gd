extends RefCounted

# Radiator, coolant reservoir, oil cooler and their hoses of the 2015 YZF-R1/R1M, carried by the chassis.
# Millimetres [across, ahead, up] from the crank centre with the bike upright; minus is the rider's right.
# SIDE VIEW: Cycle World photo 08. ACROSS: photos 08, 09 and MCNews DET_005 solved together as three cameras, good to about 15 mm.
# ROUTES: photos in Yamaha's 2015 recall bulletin M2015-013R. Method, estimates and gaps: docs/engine_block_references.md.

const R1M := preload("res://scripts/model/engine/engine_r1m.gd")
const MM := Units.MM_TO_SCENE

# radiator, right-hand end tank from the side; the left one is mirrored
const TANK := [[274, 47], [282, 38], [302, 36], [310, 50], [357, 250], [354, 266], [340, 272], [312, 270], [305, 262]]
const TANK_OUT := 165.0
const TANK_IN := 128.0
const CORE_UP := [44.0, 262.0]
const CORE_AHEAD := [292.0, 329.0] # middle of the core at those heights, beside the tanks
const CORE_SAG := 20.0 # the middle of the core stands this far behind its ends
const CORE_DEPTH := 22.0 # ESTIMATE
const TUBE_PITCH := 6.9
const CAP := [-140, 345, 300] # filler cap, on the right tank
const RESERVOIR := [[350, 190], [337, 140], [338, 118], [352, 104], [366, 106], [470, 226], [484, 246], [480, 253], [354, 250]]
const RESERVOIR_BOLTS := [[342, 241], [326, 153]]
const FAN := [60.0, 155.0, 66.0] # across, up, radius. ESTIMATE: the photo shows one shroud, bolted to the left tank, but not its size

# oil cooler
const COOLER_HALF := 95.0 # right end measured, left end mirrored: ESTIMATE
const COOLER_TANK := 34.0 # length of one ribbed end tank
const COOLER_UP := [-154.0, -10.0]
const COOLER_AHEAD := [213.0, 208.0]
const COOLER_DEPTH := 40.0
const COOLER_PITCH := 13.0

const LOWER_HOSE := [[-179, 176, 41], [-179, 186, 46], [-177, 212, 56], [-171, 232, 72], [-168, 247, 91]] # over both pipe ends
const LOWER_ELBOW := [[-148, 300, 116], [-155, 280, 121], [-164, 262, 114], [-168, 249, 94], [-170, 240, 82]]

# oil lines, both from the front of the lower case: a steel end, hose, a steel end into the top of the cooler
const OIL_RIGHT := [[R1M.COOLER_BACK, [-112, 125, -72], [-122, 129, -72], [-146, 129, -70], [-162, 132, -58], [-167, 137, -38]],
	[[-167, 137, -40], [-169, 152, -6], [-166, 182, 16], [-150, 203, 20]], [[-152, 201, 20], [-140, 207, 18], [-112, 208, 8], [-74, 208, 5]]]
const OIL_LEFT := [[R1M.COOLER_OUT, [112, 126, -122], [150, 136, -120], [168, 150, -104]],
	[[166, 147, -106], [172, 176, -72], [168, 200, -30], [156, 208, 0]], [[158, 207, -3], [144, 209, 10], [112, 208, 8], [74, 208, 5]]]
# thermostat housing behind the head's left end, seen in photo 14 and MCNews DET_027: [ahead, up]; size and depth ESTIMATE
const THERMOSTAT := [-62, 205]
const THERMOSTAT_ELBOW := [[148, -62, 205], [164, -58, 203], [172, -44, 190], [168, -26, 170], [168, -16, 160]]
const HEAD_OUTLET := [[116, -62, 205], [60, -60, 207], [22, -50, 200], [4, -24, 188], [0, 8, 183], [0, 51, 188]]
# hot hose to the radiator's left tank, down past the block inside the frame. ESTIMATE: no photo shows it, this is the way that is clear
const UPPER_HOSE := [[168, -22, 166], [174, -2, 149], [187, 18, 133], [192, 44, 126], [192, 88, 123], [192, 122, 97], [192, 150, 73], [192, 184, 72], [186, 206, 92],
	[184, 215, 122], [182, 228, 153], [174, 238, 180], [162, 249, 208], [152, 264, 232], [150, 280, 237]]
const STAYS := [[[150, 309, 262], [150, 303, 291], [148, 264, 292]]] # radiator to the front of the spars, both sides. ESTIMATE


static func build(bike: Node3D, engine: Node3D) -> void:
	var frame := Node3D.new()
	frame.name = "R1MCooling"
	frame.position = engine.crank_position()
	bike.add_child(frame)
	var alu := Materials.alu()
	var steel := Materials.steel()
	var dark := Materials.dark()
	var rubber := Materials.rubber()
	_build_radiator(frame, alu, steel, dark, rubber)
	_build_reservoir(frame, steel, dark, rubber)
	_build_oil_cooler(frame, alu, steel, dark, rubber)


static func _build_radiator(frame: Node3D, alu: Material, steel: Material, dark: Material, rubber: Material) -> void:
	for side: float in [-1.0, 1.0]:
		var name_end := "Right" if side < 0.0 else "Left"
		R1M._part(frame, "RadiatorTank" + name_end, R1M.slab(TANK, minf(side * TANK_IN, side * TANK_OUT), maxf(side * TANK_IN, side * TANK_OUT), 5.0), alu)
	R1M._part(frame, "RadiatorCore", _core(TANK_IN + 2.0, CORE_UP, CORE_AHEAD, CORE_SAG, CORE_DEPTH, TUBE_PITCH, 2.0, 4.0), Materials.named("canister"))
	# filler neck and pressure cap
	R1M._tube(frame, "RadiatorNeck", [[CAP[0], CAP[1] - 8, 264], [CAP[0], CAP[1], CAP[2]]], 12.0, alu)
	R1M._tube(frame, "RadiatorNeckRim", [[CAP[0], CAP[1] - 1, CAP[2] - 6], [CAP[0], CAP[1], CAP[2]]], 19.0, alu)
	R1M._tube(frame, "RadiatorCap", [[CAP[0], CAP[1], CAP[2]], [CAP[0], CAP[1] + 1, CAP[2] + 9]], 20.0, steel)
	R1M._part(frame, "RadiatorCapEars", R1M.slab([[CAP[1] - 8, CAP[2] + 9], [CAP[1] + 9, CAP[2] + 9], [CAP[1] + 9, CAP[2] + 12], [CAP[1] - 8, CAP[2] + 12]], CAP[0] - 27.0, CAP[0] + 27.0, 1.0, 0), steel)
	# return to the water pump, low on the right
	R1M._cable(frame, "RadiatorOutlet", LOWER_ELBOW, 13.0, alu)
	R1M._cable(frame, "RadiatorLowerHose", LOWER_HOSE, 17.0, rubber)
	R1M._tube(frame, "RadiatorHoseClamp0", [[-179, 182, 44], [-179, 192, 48]], 18.5, steel)
	R1M._tube(frame, "RadiatorHoseClamp1", [[-170, 239, 80], [-169, 245, 88]], 18.5, steel)
	_build_fan(frame, steel, dark)
	# hot side: head, thermostat, radiator's left tank
	R1M._cable(frame, "ThermostatFeed", HEAD_OUTLET, 12.0, dark)
	R1M._tube(frame, "ThermostatFeedFlange", [[0, 40, 187], [0, 51, 188]], 15.0, dark)
	R1M._tube(frame, "ThermostatHousing", [[112, THERMOSTAT[0], THERMOSTAT[1]], [138, THERMOSTAT[0], THERMOSTAT[1]]], 28.0, dark)
	R1M._tube(frame, "ThermostatCover", [[138, THERMOSTAT[0], THERMOSTAT[1]], [145, THERMOSTAT[0], THERMOSTAT[1]]], 31.0, dark)
	R1M._part(frame, "ThermostatDome", _dome(Vector3(145, THERMOSTAT[0], THERMOSTAT[1]), 20.0), dark)
	for angle: float in [150.0, 330.0]: # two bolts across the cover
		var ear := Vector2.from_angle(deg_to_rad(angle)) * 34.0 + Vector2(THERMOSTAT[0], THERMOSTAT[1])
		R1M._tube(frame, "ThermostatEar%d" % int(angle), [[120, ear.x, ear.y], [145, ear.x, ear.y]], 8.0, dark)
		R1M._tube(frame, "ThermostatBolt%d" % int(angle), [[145, ear.x, ear.y], [150, ear.x, ear.y]], 5.5, steel, 6)
	R1M._cable(frame, "ThermostatElbow", THERMOSTAT_ELBOW, 10.5, dark)
	R1M._cable(frame, "RadiatorUpperHose", UPPER_HOSE, 12.5, rubber)
	R1M._tube(frame, "RadiatorInlet", [[149, 308, 239], [150, 274, 236]], 10.5, alu)
	R1M._tube(frame, "UpperHoseClamp0", [[170, -16, 161], [172, -10, 156]], 13.8, steel)
	R1M._tube(frame, "UpperHoseClamp1", [[151, 270, 234], [150, 277, 236]], 13.8, steel)
	for side: float in [-1.0, 1.0]:
		for stay: Array in STAYS:
			var way := stay.map(func(p: Array) -> Array: return [side * p[0], p[1], p[2]])
			R1M._cable(frame, "RadiatorStayRight" if side < 0.0 else "RadiatorStayLeft", way, 5.0, steel)
			R1M._tube(frame, "RadiatorStayRubber", [way[0], [way[0][0], way[0][1] - 1.5, way[0][2] + 12.0]], 11.0, rubber)


static func _dome(centre: Vector3, radius: float) -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radius = radius * MM
	ball.height = radius * MM * 2.0
	var surface := SurfaceTool.new()
	surface.append_from(ball, 0, Transform3D(Basis(), R1M._at([centre.x, centre.y, centre.z])))
	return surface.commit()


static func _core_ahead(up: float, ups: Array, aheads: Array) -> float:
	return remap(up, ups[0], ups[1], aheads[0], aheads[1])


# Flat tubes across the bike with folded fins between them, one mesh. half: half its width.
static func _core(half: float, ups: Array, aheads: Array, sag: float, depth: float, pitch: float, tube: float, fold: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := roundi((ups[1] - ups[0]) / pitch)
	var step: float = (ups[1] - ups[0]) / rows
	var at := func(x: float, up: float, z: float) -> Vector3:
		return R1M._at([x, _core_ahead(up, ups, aheads) - sag * (1.0 - x * x / (half * half)) + z * depth * 0.5, up])
	var spans := 10 if sag > 0.0 else 1
	for row in rows + 1:
		var up: float = ups[0] + row * step
		var thick := tube * (2.0 if row == 0 or row == rows else 1.0) * 0.5 # the outer two are the core's end plates
		for i in spans:
			var a := lerpf(-half, half, float(i) / spans)
			var b := lerpf(-half, half, float(i + 1) / spans)
			for z: float in [-1.0, 1.0]:
				_quad(surface, [at.call(a, up - thick, z), at.call(b, up - thick, z), at.call(b, up + thick, z), at.call(a, up + thick, z)], Vector3(0, 0, z))
				_quad(surface, [at.call(a, up + z * thick, -1.0), at.call(b, up + z * thick, -1.0), at.call(b, up + z * thick, 1.0), at.call(a, up + z * thick, 1.0)], Vector3(0, z, 0))
	var folds := roundi(half * 2.0 / fold)
	for row in rows:
		var low: float = ups[0] + row * step + tube * 0.5
		var high := low + step - tube
		for i in folds:
			var a := lerpf(-half, half, float(i) / folds)
			var b := lerpf(-half, half, float(i + 1) / folds)
			var from := low if i % 2 == 0 else high
			var to := high if i % 2 == 0 else low
			var corners := [at.call(a, from, -0.9), at.call(b, to, -0.9), at.call(b, to, 0.9), at.call(a, from, 0.9)]
			var normal: Vector3 = (corners[1] - corners[0]).cross(corners[3] - corners[0]).normalized()
			_quad(surface, corners, normal)
			_quad(surface, corners, -normal)
	return surface.commit()


static func _quad(surface: SurfaceTool, corners: Array, normal: Vector3) -> void:
	R1M._face(surface, [corners[0], corners[1], corners[2]], normal)
	R1M._face(surface, [corners[0], corners[2], corners[3]], normal)


# Electric fan behind the left half of the core. It stands still: nothing in the simulation switches it on.
static func _build_fan(frame: Node3D, steel: Material, dark: Material) -> void:
	var x: float = FAN[0]
	var up: float = FAN[1]
	var r: float = FAN[2]
	var hub := _core_ahead(up, CORE_UP, CORE_AHEAD) - CORE_SAG * (1.0 - x * x / (TANK_IN * TANK_IN)) - CORE_DEPTH * 0.5 - 20.0
	var lean := atan2(CORE_AHEAD[1] - CORE_AHEAD[0], CORE_UP[1] - CORE_UP[0])
	var fan := Node3D.new()
	fan.name = "RadiatorFan"
	fan.position = R1M._at([x, hub, up])
	fan.basis = Basis(Vector3.RIGHT, lean)
	frame.add_child(fan)
	var plastic := Materials.custom(Color(0.08, 0.09, 0.11), 0.55)
	plastic.cull_mode = BaseMaterial3D.CULL_DISABLED # the shroud is an open ring
	var ring := R1M._tube(fan, "FanShroud", [[0, -13, 0], [0, 13, 0]], r, plastic, 48)
	(ring.mesh as CylinderMesh).cap_top = false
	(ring.mesh as CylinderMesh).cap_bottom = false
	R1M._tube(fan, "FanMotor", [[0, -22, 0], [0, 2, 0]], 21.0, dark)
	R1M._tube(fan, "FanHub", [[0, 2, 0], [0, 11, 0]], 24.0, dark)
	for i in 7: # ESTIMATE
		var blade := BoxMesh.new()
		blade.size = Vector3(22, r - 24.0, 1.8) * MM
		var part := R1M._part(fan, "FanBlade", blade, dark)
		var turn := Basis(Vector3.BACK, TAU * i / 7.0)
		part.transform = Transform3D(turn * Basis(Vector3.UP, deg_to_rad(28.0)), turn * Vector3(0, 0.5 * (r + 20.0), 6.0) * MM)
	for i in 3: # motor carrier
		var out := Vector2.from_angle(PI * 0.5 + TAU * i / 3.0)
		R1M._tube(fan, "FanStrut", [[out.x * 18.0, -14, out.y * 18.0], [out.x * r, -12, out.y * r]], 3.0, dark)
	# two arms to bolts on the left tank, and two feet on the core's right side
	for tier: float in [-1.0, 1.0]:
		var height := tier * 42.0
		var edge := sqrt(r * r - height * height)
		R1M._tube(fan, "FanArm", [[edge - 2.0, 0, height], [TANK_IN - x + 10.0, 0, height]], 4.0, dark)
		R1M._tube(fan, "FanArmBolt", [[TANK_IN - x + 10.0, -6, height], [TANK_IN - x + 10.0, 16, height]], 5.0, steel, 6)
		R1M._tube(fan, "FanFoot", [[-edge + 1.0, 0, height], [-edge - 6.0, 12, height]], 4.0, dark)


static func _build_reservoir(frame: Node3D, steel: Material, dark: Material, rubber: Material) -> void:
	var cloudy := Materials.custom(Color(0.86, 0.88, 0.88), 0.5)
	R1M._part(frame, "CoolantReservoir", R1M.slab(RESERVOIR, -TANK_OUT - 26.0, -TANK_OUT - 1.0, 3.0), cloudy)
	R1M._tube(frame, "CoolantReservoirCap", [[-TANK_OUT - 13.0, 410, 250], [-TANK_OUT - 13.0, 410, 268]], 11.0, dark)
	for i in RESERVOIR_BOLTS.size():
		var at: Array = RESERVOIR_BOLTS[i]
		R1M._tube(frame, "ReservoirTab%d" % i, [[-TANK_OUT - 9.0, at[0], at[1]], [-TANK_OUT + 1.0, at[0], at[1]]], 11.0, cloudy)
		R1M._tube(frame, "ReservoirBolt%d" % i, [[-TANK_OUT - 14.0, at[0], at[1]], [-TANK_OUT - 8.0, at[0], at[1]]], 6.5, steel, 6)
	R1M._cable(frame, "OverflowHose", [[-140, 356, 290], [-150, 376, 291], [-172, 398, 288], [-178, 410, 280], [-178, 410, 266]], 4.0, rubber)


static func _build_oil_cooler(frame: Node3D, alu: Material, steel: Material, dark: Material, rubber: Material) -> void:
	var core := COOLER_HALF - COOLER_TANK
	R1M._part(frame, "OilCoolerCore", _core(core + 1.0, COOLER_UP, COOLER_AHEAD, 0.0, COOLER_DEPTH, COOLER_PITCH, 4.5, 4.0), Materials.named("canister"))
	for side: float in [-1.0, 1.0]:
		var x := side * 74.0
		var name_end := "Right" if side < 0.0 else "Left"
		var body := []
		for p: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			var up: float = COOLER_UP[int(p.y)]
			body.append([_core_ahead(up, COOLER_UP, COOLER_AHEAD) + p.x * COOLER_DEPTH * 0.42, up])
		R1M._part(frame, "OilCoolerTank" + name_end, R1M.slab(body, minf(side * core, side * COOLER_HALF) + 2.0, maxf(side * core, side * COOLER_HALF) - 2.0, 6.0, 0), alu)
		var ribs := roundi((COOLER_UP[1] - COOLER_UP[0]) / COOLER_PITCH)
		for i in ribs: # one bead for each oil passage
			var up: float = lerpf(COOLER_UP[0], COOLER_UP[1], (i + 0.5) / ribs)
			var a := _core_ahead(up, COOLER_UP, COOLER_AHEAD)
			var half := COOLER_DEPTH * 0.5
			var outline := [[a - half, up - 4], [a + half, up - 4], [a + half, up + 4], [a - half, up + 4]]
			R1M._part(frame, "OilCoolerRib" + name_end, R1M.slab(outline, minf(side * core, side * COOLER_HALF), maxf(side * core, side * COOLER_HALF), 3.0, 0), alu)
		R1M._tube(frame, "OilCoolerFitting" + name_end, [[x, 208, COOLER_UP[1] - 3.0], [x, 208, 12]], 11.0, alu)
		R1M._tube(frame, "OilCoolerFittingBolt" + name_end, [[x, 208, 12], [x, 208, 17]], 6.0, steel, 6)
		# hung from the radiator's lower edge
		R1M._part(frame, "OilCoolerHanger" + name_end, R1M.slab([[276, 46], [276, 34], [224, -2], [208, -8], [208, -14], [228, -8], [287, 30], [287, 46]],
			minf(side * 86.0, side * 92.0), maxf(side * 86.0, side * 92.0), 1.0, 0), steel)
	# lower bracket, between the two middle headers to the front of the sump. ESTIMATE: only its front end shows in the bulletin
	R1M._part(frame, "OilCoolerBracket", R1M.slab([[66, -173], [220, -173], [220, -155], [206, -155], [206, -170], [66, -170], [66, -160], [62, -160], [59, -172]], -14.0, 6.0, 0.8, 0), steel)
	R1M._tube(frame, "OilCoolerBracketBolt", [[-4, 66, -165], [-4, 71, -165]], 5.5, steel, 6)
	R1M._tube(frame, "OilCoolerBracketNut", [[-4, 213, -178], [-4, 213, -173]], 5.5, steel, 6)
	for line: Array in [["OilCoolerReturn", OIL_RIGHT], ["OilCoolerFeed", OIL_LEFT]]:
		for i in 3:
			R1M._cable(frame, "%s%d" % [line[0], i], line[1][i], 10.0 if i == 1 else 7.5, rubber if i == 1 else steel)
		for end: Array in [[line[1][1][0], line[1][1][1]], [line[1][1][3], line[1][1][2]]]: # crimped sleeves on the hose ends
			var from := Vector3(end[0][0], end[0][1], end[0][2])
			var to := from.move_toward(Vector3(end[1][0], end[1][1], end[1][2]), 16.0)
			R1M._tube(frame, "%sSleeve" % line[0], [[from.x, from.y, from.z], [to.x, to.y, to.z]], 11.5, dark)
		var union: Array = line[1][0][0]
		R1M._tube(frame, "%sUnion" % line[0], [[union[0], union[1], union[2]], [union[0], union[1] + 12, union[2]]], 12.0, alu)
