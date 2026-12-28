class_name ExhaustR6Model
extends RefCounted
# The 2017 YZF-R6 stock silencer's outer skin: the long formed silver heat shield with its oval rear end and round outlet,
# the black valve shroud over the front, and the retaining bands. The common 4-2-1 header, collector and catalyst stay as
# they are; the R6 reference photos show the tail clearly but not the bare headers. Sources: docs/exhaust_references.md.

const SEGMENTS := 28
# Scene units (1 unit = 100 mm). These were metres in the first R6 pass; the shell was ten times too small
# and sat inside the 110 mm can, so the silver heat shield and black valve shroud were invisible.
const SHIELD_RX := 0.64
const SHIELD_RY := 0.66
const SHROUD_RX := 0.75
const SHROUD_RY := 0.70
const SHIELD_FRONT := 0.05
const SHIELD_REAR := 0.995
const SHIELD_CAP_START := 0.75
const SHIELD_CAP_END := 0.80
const SHIELD_CAP_RX := 0.70
const SHIELD_CAP_RY := 0.80
const HOLE_R := 0.38


static func dress(exhaust: Exhaust, layout: ExhaustLayout, steel: Material) -> void:
	var can: ExhaustLayout.Pipe = null
	for pipe in layout.pipes:
		if pipe.kind == "muffler":
			can = pipe
	if can == null or can.pts.size() < 2:
		return
	_catalyst_box(exhaust, layout)
	_header_flanges(exhaust, layout)
	_lambda_sensors(exhaust, layout, steel)
	_exup_servo(exhaust, steel)
	var start := can.pts[0]
	var end := can.pts[-1]
	var axis := start.direction_to(end)
	var up := Vector3(0.0, -axis.z, axis.y).normalized()
	var across := Vector3.RIGHT
	var silver := Exhaust._metal(Color(0.72, 0.70, 0.66), 0.34, 0.55)
	silver.cull_mode = BaseMaterial3D.CULL_DISABLED
	var black := Exhaust._metal(Color(0.075, 0.075, 0.085), 0.58, 0.20)
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	# the formed silver heat shield
	exhaust._add_mesh(_skin(_shield_rings(start, end, axis, up, across), true, false),
		silver, "R6SilencerShield")
	# oval rear face with the round outlet
	var rear := start.lerp(end, SHIELD_REAR)
	exhaust._add_mesh(_end_ring(rear, axis, up, across, SHIELD_CAP_RX, SHIELD_CAP_RY, HOLE_R), silver, "R6SilencerEnd")
	# the black front valve shroud over the can inlet and its bend
	exhaust._add_mesh(_skin(_rings(start, end, axis, up, across, SHROUD_RX, SHROUD_RY, -0.16, 0.12, 5), true, true),
		black, "R6ValveShroud")
	# The catalyst sits low and inboard; the cast black valve housing hides the rise to the can. It is a simple box from
	# the R6 side view: the exact casting outline was not measurable.
	var cover := BoxMesh.new()
	cover.size = Vector3(0.15, 0.36, 0.23)
	exhaust._add_mesh(cover, black, "R6ValveHousing", start + Vector3(0.0, -0.18, 0.025))
	# retaining bands
	for s: float in [0.20, 0.78]:
		var band := _rings(start, end, axis, up, across, SHIELD_RX + 0.04, SHIELD_RY + 0.04, s - 0.012, s + 0.012, 2)
		exhaust._add_mesh(_skin(band, true, false), steel, "R6ShieldBand%d" % int(s * 100.0))
	# the two visible shield screws, on the outside (rider's right) face
	for s: float in [0.28, 0.70]:
		var at := start.lerp(end, s) - across * (SHIELD_RX - 0.002)
		exhaust._add_mesh(Exhaust._drum(0.04, 0.02), steel, "R6ShieldScrew%d" % int(s * 100.0), at, across)
	# the silver hanger tab on top of the heat shield, seen on the BN6 can photos (Upgarage 05). It is the can's
	# frame-side lug; the common ExhaustMounts hanger still carries the load to the subframe.
	var tab_at := start.lerp(end, 0.16) + up * (SHIELD_RY + 0.025)
	var tab := BoxMesh.new()
	tab.size = Vector3(0.05, 0.70, 0.90)
	exhaust._add_mesh(tab, silver, "R6SilencerHanger", tab_at)
	exhaust._add_mesh(Exhaust._drum(0.055, 0.060), Exhaust._metal(Color(0.035, 0.035, 0.040), 0.80, 0.10),
		"R6SilencerHangerHole", tab_at + up * 0.060, across)
	_exup_cables(exhaust, steel, start)


# The 2017 R6 has two oxygen sensors, one on each secondary just before the twin-catalyst box (Upgarage 2023 image 02;
# parts 2CR-8592A-20 and BN6-8592A-10). The 2018 USA model is called out as having one sensor in some aftermarket notes;
# the RJ27 preset is built as the two-sensor motorcycle. The lead routing is left to ExhaustMounts.
static func _lambda_sensors(exhaust: Exhaust, layout: ExhaustLayout, steel: Material) -> void:
	var secondaries: Array[ExhaustLayout.Pipe] = []
	for pipe in layout.pipes:
		if pipe.kind == "secondary":
			secondaries.append(pipe)
	if secondaries.size() < 2:
		return
	var names := ["LambdaBoss", "LambdaBoss2"]
	var sensor_mat := Exhaust._metal(Color(0.55, 0.46, 0.34), 0.36, 0.66)
	for i in 2:
		var pipe := secondaries[i]
		var station := pipe.pts[-2]
		var side := -1.0 if pipe.pts[-1].x < 0.0 else 1.0
		# the upper pipe runs just under the gearbox case, so its sensor sits level
		var out := Vector3(side, 0.0, 0.0) if i == 1 else Vector3(side * 0.55, 0.84, 0.0).normalized()
		var boss := Node3D.new()
		boss.name = names[i]
		boss.position = station + out * pipe.radii[-1] * 0.9
		boss.quaternion = Quaternion(Vector3.UP, out)
		exhaust.add_child(boss)
		var collar := MeshInstance3D.new()
		collar.name = "Collar"
		var collar_mesh := CylinderMesh.new()
		collar_mesh.top_radius = 0.07
		collar_mesh.bottom_radius = 0.07
		collar_mesh.height = 0.12
		collar_mesh.radial_segments = 6
		collar.mesh = collar_mesh
		collar.material_override = steel
		boss.add_child(collar)
		var sensor := MeshInstance3D.new()
		sensor.name = "Sensor"
		var sensor_mesh := CylinderMesh.new()
		sensor_mesh.top_radius = 0.045
		sensor_mesh.bottom_radius = 0.045
		sensor_mesh.height = 0.30
		sensor_mesh.radial_segments = 10
		sensor.mesh = sensor_mesh
		sensor.material_override = sensor_mat
		sensor.position = Vector3(0.0, 0.16, 0.0)
		boss.add_child(sensor)


# The EXUP servo behind the rear shock: the Toce instructions place it there (two M6 bolts, one each side of the shock
# spring); the black motor/bracket shape is from the Upgarage BN6 complete-exhaust photos. The bracket is drawn from the
# shock upper eye to the servo backplate because no 2017 frame-bracket drawing was found; that joint is an ESTIMATE.
static func _exup_servo(exhaust: Exhaust, steel: Material) -> void:
	var rubber := Exhaust._metal(Color(0.10, 0.10, 0.12), 0.85, 0.0)
	var black := Exhaust._metal(Color(0.08, 0.08, 0.09), 0.62, 0.22)
	var centre := Vector3(0.0, 3.02, -4.27) # behind the shock's top seat
	exhaust._add_mesh(Exhaust._drum(0.30, 0.66), black, "R6ExupServo", centre, Vector3.RIGHT)
	exhaust._add_mesh(Exhaust._drum(0.22, 0.035), steel, "R6ExupServoCap",
		centre + Vector3(-0.34, 0.0, 0.0), Vector3.RIGHT)
	var back := BoxMesh.new()
	back.size = Vector3(0.78, 0.54, 0.10)
	exhaust._add_mesh(back, black, "R6ExupServoBracket", centre + Vector3(0.0, 0.0, -0.38))
	for side: float in [-0.21, 0.21]: # on the flanks of the shock body
		var eye := Vector3(side, 3.37, -3.68)
		var foot := Vector3(side, 3.16, -4.04)
		exhaust._add_mesh(Exhaust._drum(0.040, eye.distance_to(foot)), steel, "R6ExupServoArm",
			(eye + foot) * 0.5, eye.direction_to(foot))
	var clamp := Vector3(-1.155, 1.37, -2.051)
	for k in 2:
		var offset := Vector3(0.0, 0.070 + 0.022 * k, 0.0) # held on top of the rearset boss
		var route := PackedVector3Array([
			clamp + offset,
			Vector3(-0.92, 1.72 + 0.022 * k, -2.58),
			Vector3(-0.55, 2.50 + 0.022 * k, -3.30),
			centre + offset + Vector3(-0.10, 0.0, -0.36),
		])
		CableMesh.add(exhaust, "R6ExupServoCable%d" % k, route, 2.6 * Units.MM_TO_SCENE, rubber)


# The EXUP pulley on the valve casting and the two cables from it to the clamp on the 2017 R6 right rearset. The servo is
# behind the rear shock on the chassis, not on the exhaust; see `_exup_servo` for its estimated bracket.
static func _exup_cables(exhaust: Exhaust, steel: Material, can_front: Vector3) -> void:
	var pulley_at := can_front + Vector3(0.0, 0.12, 0.0)
	exhaust._add_mesh(Exhaust._drum(0.18, 0.045), steel, "R6ValvePulley", pulley_at, Vector3.RIGHT)
	var rubber := Exhaust._metal(Color(0.10, 0.10, 0.12), 0.85, 0.0)
	var clamp := Vector3(-1.155, 1.37, -2.051) # right rearset upper boss on the R6 chassis
	var clamp_plate := BoxMesh.new()
	clamp_plate.size = Vector3(0.075, 0.09, 0.12) # stands on the rearset boss and grips both cables
	exhaust._add_mesh(clamp_plate, steel, "R6ExupCableClamp", clamp + Vector3(0.0, 0.085, 0.0))
	for k in 2:
		var offset := Vector3(0.0, 0.070 + 0.022 * k, 0.0) # held on top of the rearset boss
		var route := PackedVector3Array([
			pulley_at + offset,
			Vector3(-1.70, 1.24 + 0.022 * k, -2.82),
			Vector3(-1.43, 1.34 + 0.022 * k, -2.36),
			clamp + offset,
		])
		CableMesh.add(exhaust, "R6ExupCable%d" % k, route, 2.6 * Units.MM_TO_SCENE, rubber)
		exhaust._add_mesh(Exhaust._drum(0.018, 0.06), steel, "R6ExupCableFerrule%d" % k, clamp + offset, Vector3.BACK)


# The four cast flanges bolted to the head: a plate with two stud holes each, as on the BN6 header photos. They sit at
# the common primary starts; the R6 head port spacing is the engine's, not a separate R6 dimension.
static func _header_flanges(exhaust: Exhaust, layout: ExhaustLayout) -> void:
	var cast := Exhaust._metal(Color(0.17, 0.15, 0.13), 0.64, 0.48)
	var hole := Exhaust._metal(Color(0.035, 0.035, 0.040), 0.80, 0.10)
	var count := 0
	for pipe in layout.pipes:
		if pipe.kind != "primary" or pipe.pts.is_empty():
			continue
		count += 1
		# square to the port, which leans with the head, and seated just proud of its face
		var out := pipe.pts[0].direction_to(pipe.pts[1])
		var lean := Quaternion(Vector3.BACK, out)
		var p := pipe.pts[0] + out * 0.0275
		var plate := BoxMesh.new()
		plate.size = Vector3(0.62, 0.46, 0.055)
		exhaust._add_mesh(plate, cast, "R6HeaderFlange%d" % count, p)
		(exhaust.get_child(-1) as Node3D).quaternion = lean
		for side: float in [-0.22, 0.22]:
			exhaust._add_mesh(Exhaust._drum(0.030, 0.008), hole, "R6HeaderFlangeHole%d" % count,
				p + lean * Vector3(side, -0.13, 0.031), out)


# The wide, flat twin-catalyst box under the engine. The two catalyst pipes in the layout are the paper honeycomb; this
# shell, the silver top shield and the mounting rubbers are the outside seen on the BN6 header photos.
static func _catalyst_box(exhaust: Exhaust, layout: ExhaustLayout) -> void:
	var cats: Array[ExhaustLayout.Pipe] = []
	for pipe in layout.pipes:
		if pipe.kind == "catalyst" and pipe.pts.size() >= 2:
			cats.append(pipe)
	if cats.size() < 2:
		return
	var z_front := cats[0].pts[0].z
	var z_back := cats[0].pts[-1].z
	var y := cats[0].pts[0].y
	var hw := ExhaustR6.BOX_HALF_WIDTH * Units.MM_TO_SCENE
	var hh := ExhaustR6.BOX_HALF_HEIGHT * Units.MM_TO_SCENE
	var box := Exhaust._metal(Color(0.38, 0.32, 0.24), 0.58, 0.60)
	box.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rings: Array[PackedVector3Array] = []
	for station: Array in [[0.0, 0.82], [0.07, 1.0], [0.32, 1.0], [0.70, 1.0], [0.93, 1.0], [1.0, 0.82]]:
		var z := lerpf(z_front, z_back, float(station[0]))
		var ring := PackedVector3Array()
		for k in SEGMENTS:
			var a := TAU * float(k) / float(SEGMENTS)
			var cx := cos(a)
			var sy := sin(a)
			var px: float = signf(cx) * pow(absf(cx), 0.5) * hw * float(station[1])
			var py: float = signf(sy) * pow(absf(sy), 0.5) * hh * float(station[1])
			ring.append(Vector3(px, y + py, z))
		rings.append(ring)
	exhaust._add_mesh(_skin(rings, true, true), box, "R6CatalystBox")
	# KFM BN6-14610 shows two outlet stubs at the box rear, one per catalyst lane. Draw both here; the merged
	# flow collector and the shock-safe routing remain unchanged until the box/EXUP chamber is reworked.
	var outlet_mat := Exhaust._metal(Color(0.24, 0.20, 0.16), 0.62, 0.55)
	for side: float in [-0.55, 0.55]:
		exhaust._add_mesh(Exhaust._drum(0.36, 0.10), outlet_mat,
			"R6CatalystOutlet%d" % (1 if side < 0.0 else 2),
			Vector3(side, y + 0.25, z_back + 0.05), Vector3.BACK)
	# the silver heat shield on the top face, with four screws
	var shield := Exhaust._metal(Color(0.68, 0.66, 0.61), 0.40, 0.55)
	shield.cull_mode = BaseMaterial3D.CULL_DISABLED
	var plate := BoxMesh.new()
	plate.size = Vector3(hw * 1.55, 0.018, (z_front - z_back) * 0.58)
	var plate_z := lerpf(z_front, z_back, 0.34)
	exhaust._add_mesh(plate, shield, "R6CatalystHeatShield", Vector3(0.0, y + hh + 0.010, plate_z))
	for sx: float in [-0.66, 0.66]:
		for sz: float in [-0.22, 0.22]:
			exhaust._add_mesh(Exhaust._drum(0.010, 0.012), shield, "R6ShieldScrew",
				Vector3(sx * hw * 0.70, y + hh + 0.022, plate_z + sz * (z_front - z_back) * 0.58))
	# the two rubber locating dampers (Yamaha 4FM-24181, qty 2). ExhaustMounts hangs the anchors to the frame spars.
	for side: float in [-0.45, 0.45]:
		var bobbin_at := Vector3(side * hw, y + hh + 0.035, lerpf(z_front, z_back, 0.78))
		exhaust._add_mesh(Exhaust._drum(0.035, 0.055), Exhaust._metal(Color(0.12, 0.12, 0.13), 0.9, 0.0),
			"R6BoxRubber", bobbin_at)
		var anchor := Node3D.new()
		anchor.name = "R6BoxMount%d" % (1 if side < 0.0 else 2)
		anchor.position = bobbin_at + Vector3(0.0, 0.030, 0.0)
		exhaust.add_child(anchor)


static func _rings(start: Vector3, end: Vector3, axis: Vector3, up: Vector3, across: Vector3,
		rx: float, ry: float, s0: float, s1: float, stations: int) -> Array[PackedVector3Array]:
	var length := start.distance_to(end)
	var rings: Array[PackedVector3Array] = []
	for i in stations:
		var s := lerpf(s0, s1, float(i) / float(maxi(stations - 1, 1)))
		var c := start + axis * (s * length)
		var ring := PackedVector3Array()
		for k in SEGMENTS:
			var a := TAU * float(k) / float(SEGMENTS)
			ring.append(c + across * (rx * cos(a)) + up * (ry * sin(a)))
		rings.append(ring)
	return rings


# The formed heat shield flares into its oval rear end cap; the body from the front to just behind the hanger stays
# at the measured 128 x 152 mm section, then the last 14% grows to the 148 x 190 mm cap. ESTIMATE from R6_2017_28.
static func _shield_rings(start: Vector3, end: Vector3, axis: Vector3, up: Vector3, across: Vector3) -> Array[PackedVector3Array]:
	var length := start.distance_to(end)
	var rings: Array[PackedVector3Array] = []
	for i in 14:
		var s := lerpf(SHIELD_FRONT, SHIELD_REAR, float(i) / 13.0)
		var t := clampf((s - SHIELD_CAP_START) / (SHIELD_CAP_END - SHIELD_CAP_START), 0.0, 1.0)
		t = t * t
		var rx := lerpf(SHIELD_RX, SHIELD_CAP_RX, t)
		var ry := lerpf(SHIELD_RY, SHIELD_CAP_RY, t)
		var c := start + axis * (s * length)
		var ring := PackedVector3Array()
		for k in SEGMENTS:
			var a := TAU * float(k) / float(SEGMENTS)
			ring.append(c + across * (rx * cos(a)) + up * (ry * sin(a)))
		rings.append(ring)
	return rings


static func _skin(rings: Array[PackedVector3Array], closed: bool, capped: bool) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := rings[0].size()
	for i in range(1, rings.size()):
		for k in (n if closed else n - 1):
			var m := (k + 1) % n
			for v in [rings[i - 1][k], rings[i - 1][m], rings[i][k], rings[i][k], rings[i - 1][m], rings[i][m]]:
				surface.add_vertex(v)
	if capped:
		for ring in [rings[0], rings[-1]]:
			var centre := Vector3.ZERO
			for v: Vector3 in ring:
				centre += v / n
			for k in n:
				for v: Vector3 in ([ring[k], centre, ring[(k + 1) % n]] if ring == rings[0] else [ring[k], ring[(k + 1) % n], centre]):
					surface.add_vertex(v)
	surface.index()
	surface.generate_normals()
	return surface.commit()


static func _end_ring(centre: Vector3, axis: Vector3, up: Vector3, across: Vector3, rx: float, ry: float,
		hole_r: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var normal := axis.normalized()
	for k in SEGMENTS:
		var a0 := TAU * float(k) / float(SEGMENTS)
		var a1 := TAU * float(k + 1) / float(SEGMENTS)
		var o0 := centre + across * (rx * cos(a0)) + up * (ry * sin(a0))
		var o1 := centre + across * (rx * cos(a1)) + up * (ry * sin(a1))
		var i0 := centre + across * (hole_r * cos(a0)) + up * (hole_r * sin(a0))
		var i1 := centre + across * (hole_r * cos(a1)) + up * (hole_r * sin(a1))
		for v in [o0, o1, i0, o1, i1, i0]:
			surface.set_normal(normal)
			surface.add_vertex(v)
	return surface.commit()
