extends RefCounted

# The 2015 YZF-R1M's cockpit: clip-ons, grips, bar ends, levers, switch cubes, top yoke, ignition switch, fork caps and dash.
# Shapes follow Yamaha's 2CR1300 parts diagrams; sizes are read off photos. Sources, scales and gaps: docs/cockpit_references.md
# Places on a bar are (s, w, n) in mm: s along it from the bar end's face (minus is inboard), w ahead to the lever, n up.

const Revolved := preload("res://scripts/model/parts/revolved_mesh.gd")
const MeshFinish := preload("res://scripts/model/parts/mesh_finish.gd")
const Release := preload("res://scripts/model/bike/clutch_release.gd")
const MM := 0.01

# From the front axle, left side, scene units. The side photo gives height and fore-and-aft, the top photo the sweep.
const BAR_END := Vector3(3.45, 5.427, -3.649) # the weight's outer face: 690 mm over both, the published width
const BAR_WAY := Vector3(1.0, -0.404, -0.445) # 24 degrees back, 22 down
const BALL := Vector3(3.38, 5.270, -2.296) # the clutch lever's ball end: with the bar it fixes how far the levers point down
const JACKET := Color(0.095, 0.10, 0.11) # the cables' black, as control_lines.gd has it
const WEIGHT := 26.0
const GRIP := 115.0
const BAR_ROOT := -231.0 # where the tube runs into the clamp's cast arm

# Lever centre lines (s, w) with half the blade's depth, from the top photo; the pivots from the rider's view.
const CLUTCH_PIVOT := Vector2(-205, 38)
const BRAKE_PIVOT := Vector2(-205, 60)
const CLUTCH_BLADE := [Vector3(-205, 38, 8), Vector3(-188, 62, 11), Vector3(-171, 78, 10), Vector3(-156, 79, 8), Vector3(-140, 78, 6), Vector3(-115, 87, 5.5), Vector3(-89, 100, 5), Vector3(-68, 116, 4), Vector3(-57, 128, 3.5)]
const BRAKE_BLADE := [Vector3(-205, 60, 8), Vector3(-194, 88, 11), Vector3(-181, 101, 10), Vector3(-157, 89, 8), Vector3(-123, 77, 6), Vector3(-93, 77, 5.5), Vector3(-65, 85, 5), Vector3(-36, 97, 3.5)]
const BLADE_HALF_HEIGHT := 7.0
const BALL_RADIUS := 9.5

# The yoke seen square on, (left, ahead) of the steering axis, mm.
const YOKE_THICK := 16.0
const YOKE_BODY := [Vector2(-104, 64), Vector2(-58, 70), Vector2(58, 70), Vector2(104, 64), Vector2(98, 2), Vector2(66, 6), Vector2(40, -8), Vector2(24, -24), Vector2(-24, -24), Vector2(-40, -8), Vector2(-66, 6), Vector2(-98, 2)]
const SWITCH := Vector2(37, 67)
const SLOTS := [[33.0, 17.0, 41.0], [10.0, 33.0, 55.0], [-9.5, 34.0, 62.0], [-27.0, 18.0, 62.0], [-47.0, 24.0, 62.0]] # left, from, to
const SLOT_HALF := 4.5
const YOKE_SCREWS := [Vector2(64, 49), Vector2(-64, 49)]

# The dash, (out, up) from the middle of its face, mm. Its 4.2 inch screen (published) sets the scale.
const DASH_AT := Vector3(0.0, 6.40, -1.36) # from the front axle
const DASH_LEAN := 15.0 # degrees, its top away from the rider
const DASH := [Vector2(-80, -45), Vector2(80, -45), Vector2(88, -22), Vector2(64, 40), Vector2(56, 46), Vector2(-56, 46), Vector2(-64, 40), Vector2(-88, -22)]
const DASH_BACK := [Vector2(-66, -36), Vector2(66, -36), Vector2(72, -18), Vector2(50, 34), Vector2(-50, 34), Vector2(-72, -18)]
const SCREEN := Vector2(97.0, 45.0)
const LAMPS := [Vector2(62, -31), Vector2(73, -31), Vector2(62, -22), Vector2(73, -22), Vector2(62, -13), Vector2(71, -13)]


# The Aprilia RSV4 shares the Ohlins fork but not these bars, so the fork alone does not tell.
static func fits(gear: BikeRunningGear) -> bool:
	return gear.ohlins_fork and gear.rear.rotor == BikeRunningGear.Rotor.R1M_REAR


static func _mat(colour: Color, metallic: float, roughness: float) -> Material:
	return Materials.custom(colour, roughness, metallic)


# The bar's own axes on one side: out along it, up, ahead.
static func frame(host: Node3D, side: float) -> Dictionary:
	var out := BAR_WAY.normalized()
	var ahead := BALL - BAR_END
	ahead = (ahead - out * ahead.dot(out)).normalized()
	var up := ahead.cross(out)
	var mirror := Vector3(side, 1, 1)
	return {"at": host.front_axle + BAR_END * mirror, "out": out * mirror, "ahead": ahead * mirror, "up": up * mirror}


static func spot(bar: Dictionary, s: float, w := 0.0, n := 0.0) -> Vector3:
	return bar.at + (bar.out * s + bar.ahead * w + bar.up * n) * MM


# start, end, direction, where the grip begins: what BikeCockpit.clip_on gives for the other bikes.
static func clip_on(host: Node3D, side: float) -> Array:
	var bar := frame(host, side)
	return [spot(bar, BAR_ROOT), spot(bar, -WEIGHT), bar.out, spot(bar, -WEIGHT - GRIP)]


# Its x runs towards the bike's left on both sides, so that it is never mirrored.
static func _basis(bar: Dictionary, side: float) -> Basis:
	return Basis(bar.out * side, bar.up, bar.ahead)


static func _lathe(parent: Node3D, part_name: String, section: Array, at: Vector3, axis: Vector3, material: Material) -> MeshInstance3D:
	var part := FrontR1M._part(parent, part_name, Revolved.build(PackedVector2Array(section.map(func(p: Vector2) -> Vector2: return p * MM)), 0.0, TAU, 32), material)
	part.position = at
	part.quaternion = Quaternion(Vector3.UP, axis)
	return part


# A slab square to the bar between two stations, its outline (ahead, up).
static func _slab(parent: Node3D, part_name: String, bar: Dictionary, side: float, outline: Array, from: float, to: float, bevel: float, material: Material) -> void:
	var part := FrontR1M._part(parent, part_name, FootrestR1M._cast(FootrestR1M._rounded(outline), [], 0.0, side * (to - from), bevel), material)
	part.transform = Transform3D(_basis(bar, side), spot(bar, from))


static func build(host: Node3D, cockpit: Node3D, steel: Material) -> void:
	var black := _mat(Color(0.05, 0.05, 0.055), 0.2, 0.55)
	var silver := _mat(Color(0.72, 0.72, 0.73), 0.85, 0.36)
	var rubber := Materials.named("rubber_grip")
	for side: float in [-1.0, 1.0]:
		var tag := BikeCockpit._rider_tag(side)
		_fork_top(host, cockpit, side, tag, silver)
		# the top clamp closes with one bolt, across the front of the tube and in from outside
		var clamp_node := cockpit.get_node("ForkClampTop" + tag)
		clamp_node.get_node("PinchBolt1").free()
		var bolt := clamp_node.get_node("PinchBolt0") as Node3D
		bolt.position = Vector3(side * 0.22, 0.0, 0.33)
		bolt.rotation = Vector3(0, 0, PI * 0.5)
		((clamp_node.get_node("Boss") as MeshInstance3D).mesh as CylinderMesh).height = YOKE_THICK * MM # no taller than the yoke: the clip-on sits right under it
		var bar := frame(host, side)
		_clip_on(host, cockpit, bar, side, tag, silver, black, steel)
		_grip(host, cockpit, bar, side, rubber, black)
		_lathe(cockpit, "BarEnd" + tag, [Vector2(0, 0), Vector2(15.5, 0), Vector2(15.5, 5), Vector2(13, WEIGHT), Vector2(5, WEIGHT), Vector2(5, WEIGHT - 5), Vector2(0, WEIGHT - 5)], spot(bar, -WEIGHT), bar.out, silver)
		Release.hex(cockpit, "BarEndScrew" + tag, spot(bar, -6), spot(bar, -3), 0.036, steel)
		_switches(cockpit, bar, side, tag, black, BikeForks.steer_point(host, 1.02)) # level with the clip-ons
		_lever(host, cockpit, bar, side, tag, steel)
	_ignition(host, cockpit, black, silver)
	var bodywork := host.get_node_or_null("Chassis/Bodywork") as Node3D
	if bodywork != null: # the nose carries the dash, so it goes when the bodywork does
		_dash(host, bodywork, black)


static func _clip_on(host: Node3D, cockpit: Node3D, bar: Dictionary, side: float, tag: String, silver: Material, black: Material, steel: Material) -> void:
	var ends := BikeForks.leg(host, side)
	var axis := (ends[1] - ends[0]).normalized()
	var root := spot(bar, BAR_ROOT)
	var centre: Vector3 = Geometry3D.get_closest_point_to_segment(root, ends[0], ends[1])
	var yoke := cockpit.get_node("ForkClampTop" + tag) as Node3D
	centre += axis * minf(0.0, (yoke.position - centre).dot(axis) - (YOKE_THICK * 0.5 + 15.0) * MM) # 1 mm under the yoke at most
	var clamp_node := Node3D.new()
	clamp_node.name = "ClipOnClamp" + tag
	clamp_node.transform = Transform3D(_across(axis), centre)
	cockpit.add_child(clamp_node)
	# the split ring, with two ears drawn together by one bolt on its inboard side
	var bore: float = host._running_gear.fork_outer_radius() / MM
	var ears := PackedVector2Array([Vector2(-side * 28, -9), Vector2(-side * 47, -9), Vector2(-side * 47, 9), Vector2(-side * 28, 9)])
	var outline: PackedVector2Array = Geometry2D.merge_polygons(FrontR1M._circle(Vector2.ZERO, bore + 7.0, 48), ears)[0]
	FrontR1M._part(clamp_node, "Ring", FootrestR1M._cast(Array(outline), [Array(FrontR1M._circle(Vector2.ZERO, bore, 48))], -14.0, 14.0, 1.5), silver)
	var split := Vector3(0, 0, -side * 47.2) * MM
	Release.bar(clamp_node, "Split", split + Vector3(-0.139, 0, 0), split + Vector3(0.139, 0, 0), 0.02, 0.006, Vector3(0, 0, 1), black)
	var bolt := Vector3(0, 9, -side * 40) * MM
	Release.member(clamp_node, "PinchBolt", bolt, bolt + Vector3(0, 0.06, 0), 0.05, steel)
	# the cast arm the tube is brazed into: from the ring's flank to the tube
	var near := root.lerp(centre, 0.55)
	BikeChassis.add_member(cockpit, "ClipOnArm" + tag, near, spot(bar, BAR_ROOT + 6.0), 0.13, silver, 0.135) # no taller than the ring
	BikeChassis.add_member(cockpit, "ClipOn" + tag, root, spot(bar, -WEIGHT), 0.111, black) # 7/8 inch


# Square to an axis that leans in the bike's own plane: x along it, y ahead, z to the bike's left.
static func _across(axis: Vector3) -> Basis:
	return Basis(axis, Vector3.RIGHT.cross(axis), Vector3.RIGHT)


static func _grip(host: Node3D, cockpit: Node3D, bar: Dictionary, side: float, rubber: Material, black: Material) -> void:
	var holder: Node3D = cockpit
	var place := Transform3D(_grip_basis(bar.out), spot(bar, -WEIGHT - GRIP))
	if side < 0.0: # the right one turns on its tube
		var tube := Node3D.new()
		tube.name = "ThrottleGrip"
		tube.transform = place
		cockpit.add_child(tube)
		holder = Node3D.new()
		holder.name = "ThrottleTube"
		tube.add_child(holder)
		host._throttle_grip = holder
		place = Transform3D.IDENTITY
	var section := [Vector2(11.1, 0.5), Vector2(23, 0.5), Vector2(23, 3), Vector2(17, 5), Vector2(17, 19), Vector2(15.4, 20.5), Vector2(16.2, 55), Vector2(15.2, 96), Vector2(15.2, 101), Vector2(17, 104), Vector2(17, 107), Vector2(15.6, 108.5), Vector2(17, 110), Vector2(17, GRIP - 1.0), Vector2(11.1, GRIP - 1.0)]
	var grip := _lathe(holder, "Grip", section, place.origin, Vector3.UP, rubber)
	grip.basis = place.basis
	var knurl := FrontR1M._part(holder, "GripKnurl", _knurl(17.2, 6.0, 18.0), rubber)
	knurl.transform = place
	# the raised lines moulded along it show the twist
	for i in 6:
		var a := TAU * i / 6.0
		var line := PackedVector3Array()
		for k in 9:
			var y := 24.0 + 9.0 * k
			var turn := a + 0.25 * sin(y * 0.05)
			line.append(place * (Vector3(cos(turn) * 15.9, y, sin(turn) * 15.9) * MM))
		CableMesh.add(holder, "GripRib" if i == 0 else "GripRib%d" % i, line, 0.007, black)


static func _grip_basis(out: Vector3) -> Basis:
	var x := out.cross(Vector3.UP).normalized()
	return Basis(x, out, x.cross(out).normalized())


# A band of raised diamonds round the grip.
static func _knurl(radius: float, from: float, to: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var round_count := 24
	var rows := 4
	var tall := (to - from) / rows
	for row in rows:
		for i in round_count:
			var a := TAU * (i + 0.5 * (row % 2)) / round_count
			var half := TAU * 0.46 / round_count
			var y := from + tall * (row + 0.5)
			var at := func(turn: float, up: float, r: float) -> Vector3: return Vector3(cos(turn) * r, up, sin(turn) * r) * MM
			var tip: Vector3 = at.call(a, y, radius + 0.7)
			var rim := [at.call(a - half, y, radius - 0.4), at.call(a, y + tall * 0.7, radius - 0.4), at.call(a + half, y, radius - 0.4), at.call(a, y - tall * 0.7, radius - 0.4)]
			for k in 4:
				FrontR1M._triangle(surface, [tip, rim[k], rim[(k + 1) % 4]], Vector3(cos(a), 0, sin(a)))
	return MeshFinish.commit(surface, 40.0)


static func _lever(host: Node3D, cockpit: Node3D, bar: Dictionary, side: float, tag: String, steel: Material) -> void:
	var brake := side < 0.0
	var pivot: Vector2 = BRAKE_PIVOT if brake else CLUTCH_PIVOT
	var blade: Array = BRAKE_BLADE if brake else CLUTCH_BLADE
	var perch := Node3D.new()
	perch.name = "LeverPerch" + tag
	perch.position = spot(bar, pivot.x, pivot.y)
	cockpit.add_child(perch)
	var lever := Node3D.new()
	lever.name = "FrontBrakeLever" if brake else "ClutchLever"
	lever.position = perch.position
	# the bolt leans with the bar. rotation.y swings the lever, so the lean goes into the two turns applied after it
	var up: Vector3 = bar.up
	lever.rotation_order = EULER_ORDER_XZY
	lever.rotation = Vector3(atan2(up.z, up.y), 0.0, -asin(up.x))
	cockpit.add_child(lever)
	var into := lever.basis.inverse()
	var out: Vector3 = into * bar.out
	var ahead: Vector3 = into * bar.ahead
	var polished := _mat(Color(0.80, 0.80, 0.81), 0.9, 0.24)
	FrontR1M._part(lever, "Blade", _blade(blade, pivot, out, ahead), polished)
	var ball := SphereMesh.new()
	ball.radius = BALL_RADIUS * MM
	ball.height = ball.radius * 2.0
	var end: Vector3 = blade[-1]
	FrontR1M._part(lever, "Ball", ball, polished).position = (out * (end.x - pivot.x) + ahead * (end.y - pivot.y)) * MM
	if brake:
		# the reach adjuster: a notched wheel in the lever's root
		var wheel := (out * 13.0 + ahead * 26.0) * MM
		Release.member(lever, "ReachAdjuster", wheel + Vector3(0, 0.05, 0), wheel + Vector3(0, 0.105, 0), 0.115, Materials.steel())
		for i in 10:
			var a := TAU * i / 10.0
			var tooth := wheel + Vector3(cos(a), 0, sin(a)) * 0.115
			Release.member(lever, "ReachNotch%d" % i, tooth + Vector3(0, 0.055, 0), tooth + Vector3(0, 0.10, 0), 0.018, Materials.steel())
		Release.member(lever, "LeverBoss", Vector3(0, -0.07, 0), Vector3(0, 0.07, 0), 0.085, polished)
		host._brake_lever = lever
	else:
		host._clutch_lever = lever


# The lever forging: rounded in section, swept along its traced centre line.
static func _blade(line: Array, pivot: Vector2, out: Vector3, ahead: Vector3) -> ArrayMesh:
	var path := Curve3D.new()
	for i in line.size():
		var turn: Vector3 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]) / 6.0
		path.add_point(line[i], -turn, turn)
	var points := path.tessellate_even_length(4, 4.0)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := []
	for i in points.size():
		var p := points[i]
		var way := points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
		var across := Vector2(way.x, way.y).normalized().orthogonal()
		var tall := BLADE_HALF_HEIGHT * lerpf(1.0, 0.62, clampf(float(i) / points.size(), 0.0, 1.0))
		var ring := PackedVector3Array()
		for k in 16:
			var a := TAU * k / 16.0
			var c := signf(cos(a)) * pow(absf(cos(a)), 0.7) # a rounded rectangle
			var s := signf(sin(a)) * pow(absf(sin(a)), 0.7)
			var flat := Vector2(p.x, p.y) - pivot + across * c * p.z
			ring.append((out * flat.x + ahead * flat.y) * MM + Vector3(0, s * tall * MM, 0))
		rings.append(ring)
	var middle := func(ring: PackedVector3Array) -> Vector3: return (ring[0] + ring[8]) * 0.5
	for i in rings.size() - 1:
		var heart: Vector3 = (middle.call(rings[i]) + middle.call(rings[i + 1])) * 0.5
		for k in 16:
			var q := [rings[i][k], rings[i][(k + 1) % 16], rings[i + 1][(k + 1) % 16], rings[i + 1][k]]
			var normal: Vector3 = (q[0] + q[1] + q[2] + q[3]) * 0.25 - heart
			FrontR1M._triangle(surface, [q[0], q[1], q[2]], normal)
			FrontR1M._triangle(surface, [q[0], q[2], q[3]], normal)
	for end: int in [0, rings.size() - 1]:
		var here: Vector3 = middle.call(rings[end])
		var normal: Vector3 = here - middle.call(rings[1 if end == 0 else end - 1])
		for k in 16:
			FrontR1M._triangle(surface, [here, rings[end][k], rings[end][(k + 1) % 16]], normal)
	return MeshFinish.commit(surface, 40.0)


# The switch cubes. Their faces look back and up at the rider.
static func _switches(cockpit: Node3D, bar: Dictionary, side: float, tag: String, black: Material, tube: Vector3) -> void:
	var outer := -159.0 if side < 0.0 else -143.0
	var shell := [Vector2(27, 20), Vector2(14, 32), Vector2(-18, 32), Vector2(-34, 20), Vector2(-34, -16), Vector2(-22, -28), Vector2(12, -28), Vector2(27, -14)]
	_slab(cockpit, "SwitchCube" + tag, bar, side, shell, -166, outer, 2.0, black)
	var neck := [Vector2(22, 16), Vector2(12, 26), Vector2(-16, 26), Vector2(-28, 16), Vector2(-28, -12), Vector2(-18, -23), Vector2(10, -23), Vector2(22, -12)]
	_slab(cockpit, "SwitchCubeInner" + tag, bar, side, neck, -186, -166, 1.5, black)
	var grey := _mat(Color(0.34, 0.35, 0.36), 0.1, 0.5)
	var red := _mat(Color(0.72, 0.04, 0.04), 0.0, 0.4)
	# name, along, up the face, length along, height, how proud, colour
	var keys: Array
	if side < 0.0:
		keys = [["StopRunStart", -168.0, 10.0, 15.0, 21.0, 3.0, red], ["MenuWheel", -174.0, -13.0, 7.0, 12.0, 4.0, grey]]
	else:
		keys = [["Dimmer", -154.0, 11.0, 13.0, 17.0, 2.5, grey], ["ModeUpDown", -176.0, 8.0, 12.0, 20.0, 3.0, grey],
			["Indicator", -155.0, -6.0, 12.0, 7.0, 7.0, black], ["Horn", -157.0, -16.0, 13.0, 7.0, 5.0, black], ["Hazard", -177.0, -11.0, 9.0, 6.0, 3.0, red]]
	for key: Array in keys:
		var face := -34.0 if key[1] > -166.0 else -28.0
		var mesh := BoxMesh.new()
		mesh.size = Vector3(key[3], key[4], key[5] + 4.0) * MM
		var part := FrontR1M._part(cockpit, key[0] + "Switch", mesh, key[6])
		part.transform = Transform3D(_basis(bar, side), spot(bar, key[1], face - key[5] * 0.5 + 2.0, key[2]))
	# the harness leaves the cube's underside and runs in behind the fork leg to the head tube, above the frame's spars
	var leave := spot(bar, -178, -8, -21)
	CableMesh.add(cockpit, "SwitchHarness" + tag, _ease_line([leave, leave - bar.up * 0.12, Vector3(side * 1.25, tube.y - 0.06, tube.z - 0.38), Vector3(side * 0.60, tube.y, tube.z - 0.40), tube + Vector3(side * 0.12, 0, -0.18)]), 0.035, _mat(JACKET, 0.0, 0.54))


static func _ease_line(points: Array) -> PackedVector3Array:
	return BikeControlLines._ease(PackedVector3Array(points))


# The gold Ohlins cap in its silver collar, with the electronic adjuster's boot and lead.
static func _fork_top(host: Node3D, cockpit: Node3D, side: float, tag: String, silver: Material) -> void:
	var ends := BikeForks.leg(host, side)
	var axis := (ends[1] - ends[0]).normalized()
	var top := ends[1]
	var gold := _mat(Color(0.80, 0.52, 0.12), 0.85, 0.32)
	var rubber := Materials.rubber()
	_lathe(cockpit, "ForkCap" + tag, [Vector2(0, -2), Vector2(26, -2), Vector2(26, 5), Vector2(24, 7), Vector2(20, 7), Vector2(20, 5), Vector2(0, 5)], top, axis, silver)
	for i in 8:
		var a := TAU * i / 8.0
		var dot := top + _across(axis) * Vector3(0.0705, cos(a) * 0.235, sin(a) * 0.235)
		Release.member(cockpit, "ForkCapDot%s%d" % [tag, i], dot - axis * 0.01, dot + axis * 0.002, 0.008, Materials.black())
	Release.hex(cockpit, "ForkCapHex" + tag, top + axis * 0.04, top + axis * 0.13, 0.205, gold)
	var boot := [Vector2(0, 12), Vector2(13, 12), Vector2(12, 18)]
	for i in 5:
		var y := 20.0 + 6.0 * i
		boot.append_array([Vector2(8.5 - 0.4 * i, y), Vector2(11.5 - 0.6 * i, y + 3.0)])
	boot.append_array([Vector2(5.5, 50), Vector2(4.5, 56), Vector2(0, 56)])
	_lathe(cockpit, "DampingBoot" + tag, boot, top, axis, rubber)
	var tip := top + axis * 0.55
	# over the front of the yoke and down to the head tube
	var clear := 0.32 if side < 0.0 else 0.66 # inboard of the fluid cup on the right, outboard of the ignition switch on the left
	CableMesh.add(cockpit, "DampingLead" + tag, _ease_line([tip, tip + axis * 0.22, Vector3(side * (clear + 0.12), tip.y + 0.12, tip.z + 0.22), Vector3(side * clear, top.y - 0.10, top.z + 0.95), Vector3(side * clear, top.y - 1.00, top.z + 1.05), Vector3(side * 0.18, top.y - 1.65, top.z + 0.62)]), 0.028, _mat(JACKET, 0.0, 0.54))


# A slab square to the steering axis: outline (left, ahead), between two heights along the axis.
static func add_yoke(host: Node3D, cockpit: Node3D, material: Material) -> void:
	var at := BikeForks.steer_point(host, BikeForks.top_yoke(host))
	var axis := _axis(host)
	var offset := BikeForks.steer_offset(host._running_gear, host._front_tire_radius) / MM
	var leg_x: float = (host._front_half + host._running_gear.fork_leg_offset()) / MM
	var bore: float = host._running_gear.fork_outer_radius() / MM
	var outline := PackedVector2Array(FootrestR1M._rounded(YOKE_BODY))
	for round: Vector3 in [Vector3(leg_x, offset, bore + 9.0), Vector3(-leg_x, offset, bore + 9.0), Vector3(0, 0, 31), Vector3(SWITCH.x, SWITCH.y, 27)]:
		outline = Geometry2D.merge_polygons(outline, FrontR1M._circle(Vector2(round.x, round.y), round.z, 48))[0]
	var holes := [Array(FrontR1M._circle(Vector2(leg_x, offset), bore, 40)), Array(FrontR1M._circle(Vector2(-leg_x, offset), bore, 40))]
	for slot: Array in SLOTS:
		var hole := []
		for k in 9:
			hole.append(Vector2(slot[0], slot[1] + SLOT_HALF) + Vector2.from_angle(PI + PI * k / 8.0) * SLOT_HALF)
		for k in 9:
			hole.append(Vector2(slot[0], slot[2] - SLOT_HALF) + Vector2.from_angle(PI * k / 8.0) * SLOT_HALF)
		holes.append(hole)
	var yoke := FrontR1M._part(cockpit, "TopYoke", FootrestR1M._cast(Array(outline), holes, -YOKE_THICK * 0.5, YOKE_THICK * 0.5, 1.5), material)
	# turned so that its own y is the steering axis, as every yoke's is
	yoke.mesh = _turn(yoke.mesh, Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0))) # (up, ahead, left) to (left, up, ahead)
	yoke.transform = Transform3D(BikeForks.leg_basis(BikeForks.leg(host, 0.0)), at)
	for i in 2:
		var screw := at + _across(axis) * (Vector3(YOKE_THICK * 0.5, YOKE_SCREWS[i].y, YOKE_SCREWS[i].x) * MM)
		_lathe(cockpit, "YokeScrew%d" % i, [Vector2(0, -2), Vector2(5, -2), Vector2(5, 1), Vector2(3.5, 2.5), Vector2(2, 2.5), Vector2(2, 0.5), Vector2(0, 0.5)], screw, axis, Materials.steel())


static func _turn(mesh: Mesh, basis: Basis) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.append_from(mesh, 0, Transform3D(basis, Vector3.ZERO))
	return surface.commit()


static func _axis(host: Node3D) -> Vector3:
	var ends := BikeForks.leg(host, 0.0)
	return (ends[1] - ends[0]).normalized()


static func _ignition(host: Node3D, cockpit: Node3D, black: Material, silver: Material) -> void:
	var axis := _axis(host)
	var turned := _across(axis)
	var stem := BikeForks.steer_point(host, BikeForks.top_yoke(host))
	var up := YOKE_THICK * 0.5
	# the stem nut: a hollow silver hexagon with a ring of dots
	Release.hex(cockpit, "SteeringStemNut", stem + axis * up * MM, stem + axis * (up + 9.0) * MM, 0.21, silver)
	_lathe(cockpit, "StemNutCollar", [Vector2(6, 0), Vector2(17, 0), Vector2(15.5, 3), Vector2(8, 3), Vector2(6, 1.5), Vector2(6, 0)], stem + axis * (up + 8.8) * MM, axis, silver)
	_lathe(cockpit, "StemBore", [Vector2(0, 0), Vector2(6.2, 0), Vector2(6.2, 0.4), Vector2(0, 0.4)], stem + axis * (up + 9.0) * MM, axis, Materials.soot())
	for i in 12:
		var a := TAU * i / 12.0
		var dot := stem + turned * (Vector3(up + 11.85, cos(a) * 11.5, sin(a) * 11.5) * MM)
		Release.member(cockpit, "StemNutDot%d" % i, dot - axis * 0.01, dot + axis * 0.002, 0.007, Materials.black())
	# the ignition switch hangs under the yoke and shows through it
	var at := stem + turned * (Vector3(0, SWITCH.y, SWITCH.x) * MM)
	Release.member(cockpit, "IgnitionSwitch", at - axis * 0.62, at - axis * 0.07, 0.19, black)
	_lathe(cockpit, "IgnitionRing", [Vector2(0, 7), Vector2(26, 7), Vector2(26, 15), Vector2(24, 17), Vector2(21, 17), Vector2(20, 15), Vector2(9, 15), Vector2(9, 11), Vector2(0, 11)], at, axis, black)
	_lathe(cockpit, "IgnitionBarrel", [Vector2(0, 11), Vector2(6.5, 11), Vector2(6.5, 14), Vector2(0, 14)], at, axis, silver)
	Release.bar(cockpit, "KeySlot", at + axis * 0.1405 - turned.y * 0.04, at + axis * 0.1405 + turned.y * 0.04, 0.012, 0.003, axis, Materials.soot())
	for word: Array in [["ON", 20.0], ["OFF", 65.0], ["LOCK", 130.0], ["IGNITION", -80.0]]:
		var a := deg_to_rad(word[1])
		var label := Label3D.new()
		label.name = "Ignition" + String(word[0]).capitalize()
		label.text = word[0]
		label.font = preload("res://assets/fonts/BarlowCondensed-Bold.ttf")
		label.font_size = 64
		label.pixel_size = 0.0006
		label.outline_size = 0
		label.modulate = Color(0.85, 0.85, 0.85)
		label.double_sided = false
		var way := turned.y * cos(a) + turned.z * sin(a)
		label.transform = Transform3D(Basis(way.cross(axis).normalized(), way, axis), at + axis * 0.154 + way * 0.147)
		cockpit.add_child(label)


# The dash hangs behind the screen on the nose's inner face, by the three rubber pegs on its back.
static func _dash(host: Node3D, bodywork: Node3D, black: Material) -> void:
	var dash := Node3D.new()
	dash.name = "Dash"
	bodywork.add_child(dash)
	# a casting faces along its own x, so x looks back at the rider
	var lean := deg_to_rad(DASH_LEAN)
	var up := Vector3(0, cos(lean), sin(lean))
	var back := Vector3(0, sin(lean), -cos(lean))
	var face := Basis(back, up, back.cross(up))
	dash.transform = Transform3D(face, host.front_axle + DASH_AT - bodywork.position)
	FrontR1M._part(dash, "Housing", FootrestR1M._cast(FootrestR1M._rounded(DASH), [], -20.0, 4.0, 3.0), black)
	FrontR1M._part(dash, "HousingBack", FootrestR1M._cast(FootrestR1M._rounded(DASH_BACK), [], -19.0, -48.0, 8.0), black)
	var glass := _mat(Color(0.012, 0.013, 0.016), 0.1, 0.06)
	FrontR1M._part(dash, "Glass", FootrestR1M._cast(FootrestR1M._rounded(DASH.map(func(p: Vector2) -> Vector2: return p * 0.92)), [], 3.0, 4.6, 0.4), glass)
	var screen := BoxMesh.new()
	screen.size = Vector3(0.2, SCREEN.y, SCREEN.x) * MM
	FrontR1M._part(dash, "Screen", screen, _mat(Color(0.03, 0.034, 0.042), 0.0, 0.12)).position = Vector3(4.7, 0, 0) * MM
	# the lamps: six in two columns on the left, the shift light and six on the right
	var lamp := _mat(Color(0.075, 0.08, 0.088), 0.0, 0.25)
	for side: float in [-1.0, 1.0]:
		for i in LAMPS.size():
			var spot_at := Vector3(4.4, LAMPS[i].y, side * LAMPS[i].x) * MM
			Release.member(dash, "Lamp%d_%d" % [side, i], spot_at, spot_at + Vector3(0.006, 0, 0), 0.033, lamp)
	var logo := Vector3(4.4, 5, -signf(face.z.x) * 63.0) * MM # on the rider's right
	Release.member(dash, "ShiftLamp", logo, logo + Vector3(0.006, 0, 0), 0.06, lamp)
	# the pegs and the stay that carries them to the nose's inner face
	var world := bodywork.transform * dash.transform
	for i in 3:
		var foot: Vector2 = [Vector2(-52, 12), Vector2(52, 12), Vector2(0, -26)][i]
		var peg := Vector3(-47, foot.y, foot.x) * MM
		Release.member(dash, "Peg%d" % i, peg, peg - Vector3(0.10, 0, 0), 0.05, Materials.rubber())
		var from := peg - Vector3(0.09, 0, 0)
		var x := (world * from).x
		var nose: Vector3 = world.affine_inverse() * Vector3(x, [7.28, 7.28, 6.85][i], [5.60, 5.60, 5.96][i])
		Release.bar(dash, "Stay%d" % i, from, nose, 0.16, 0.03, Vector3(0, 1, 0), black)


# The radial front master (2KS3110-P370): its bore square to the bar ahead of the clamp, the lever between its jaws, and the
# round cup on a stay off the yoke. Returns the middle of the feed's banjo, which BikeBrakes draws with the hose.
static func add_master(parent: Node3D, host: Node3D, steel: Material, dark: Material, cup_plastic: Material) -> Vector3:
	var bar := frame(host, -1.0)
	var at := func(s: float, w: float, n: float) -> Vector3: return spot(bar, s, w, n)
	var bore := BRAKE_PIVOT.x - 19.0
	var up: Vector3 = bar.up
	Release.member(parent, "FrontMasterClamp", at.call(-216, 0, 0), at.call(-194, 0, 0), 0.165, dark)
	for i in 2:
		var n: float = [17.0, -17.0][i]
		Release.bar(parent, "FrontMasterLug%d" % i, at.call(-205, -11, n), at.call(-205, 11, n), 0.15, 0.10, up, dark)
		Release.bolt(parent, "FrontMasterClampBolt%d" % i, at.call(-205, -11, n), -bar.ahead, 0.18, steel)
		# the jaws the lever turns between
		Release.bar(parent, "FrontMasterJaw%d" % i, at.call(-206, 10, signf(n) * 9.5), at.call(-205, BRAKE_PIVOT.y + 7.0, signf(n) * 9.5), 0.17, 0.04, up, dark)
	Release.member(parent, "FrontMasterPivot", at.call(-205, 60, -13), at.call(-205, 60, 12), 0.035, steel)
	Release.hex(parent, "FrontMasterPivotHead", at.call(-205, 60, 11.5), at.call(-205, 60, 15), 0.058, steel)
	Release.hex(parent, "FrontMasterPivotNut", at.call(-205, 60, -16), at.call(-205, 60, -11.5), 0.055, steel)
	Release.bar(parent, "FrontMasterBody", at.call(-212, 14, 0), at.call(bore, 66, 0), 0.20, 0.15, up, dark)
	Release.member(parent, "FrontMasterCylinder", at.call(bore, 62, 0), at.call(bore, 112, 0), 0.125, dark)
	Release.member(parent, "FrontMasterEnd", at.call(bore, 112, 0), at.call(bore, 116, 0), 0.10, dark)
	Release.member(parent, "FrontMasterInlet", at.call(bore, 88, 8), at.call(bore, 88, 21), 0.055, dark)
	var seat: Vector3 = at.call(bore, 100, -12)
	# the cup
	var turned := _across(_axis(host))
	var stem := BikeForks.steer_point(host, BikeForks.top_yoke(host))
	var foot := stem + turned * (Vector3(YOKE_THICK * 0.5, 60, -70) * MM)
	var base := stem + turned * (Vector3(14, 84, -72) * MM)
	_lathe(parent, "FrontReservoir", [Vector2(0, 0), Vector2(21, 0), Vector2(24, 4), Vector2(24.5, 38), Vector2(0, 38)], base, Vector3.UP, cup_plastic)
	_lathe(parent, "FrontReservoirCap", [Vector2(0, 36), Vector2(27.5, 36), Vector2(27.5, 50), Vector2(25, 53), Vector2(20, 53), Vector2(19, 52), Vector2(0, 52)], base, Vector3.UP, dark)
	for i in 20:
		var way := Vector3(cos(TAU * i / 20.0), 0, sin(TAU * i / 20.0))
		Release.member(parent, "FrontReservoirRib%d" % i, base + way * 0.274 + Vector3(0, 0.37, 0), base + way * 0.274 + Vector3(0, 0.50, 0), 0.016, dark)
	# the stay: from the yoke's front ear up behind the cup to its lug
	var lug := base + Vector3(-0.22, 0.12, 0.13)
	Release.bar(parent, "FrontReservoirStay", foot + turned.x * 0.015, base + Vector3(0, -0.02, 0), 0.16, 0.03, turned.x, dark)
	Release.bar(parent, "FrontReservoirBracket", base + Vector3(-0.12, -0.02, 0.10), lug + Vector3(0, 0.10, 0.02), 0.12, 0.03, Vector3(-0.85, 0, 0.5).normalized(), dark)
	Release.member(parent, "FrontReservoirScrew", lug, lug + Vector3(-0.06, 0, 0.035), 0.04, steel)
	var spout := base + Vector3(-0.23, 0.07, -0.02)
	Release.member(parent, "FrontReservoirSpout", base + Vector3(-0.18, 0.07, -0.015), spout + Vector3(-0.08, 0, -0.005), 0.04, cup_plastic)
	var inlet: Vector3 = at.call(bore, 88, 19)
	CableMesh.add(parent, "FrontReservoirHose", _ease_line([spout, spout + Vector3(-0.20, 0, 0), inlet + up * 0.22, inlet]), 0.055, _mat(JACKET, 0.0, 0.54))
	return seat - up * 0.022
