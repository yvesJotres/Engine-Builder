class_name BikeForks
extends RefCounted

# The telescopic fork: leg position, tubes, axle clamps and yokes. The leg slants at the bike's rake. The steering axis runs
# parallel to it, behind it by the offset that gives the bike's trail. Sources and estimates: docs/front_suspension_references.md

const TOP_ABOVE_HEAD := 0.5
const TOP_YOKE := 0.44 # yoke centres above the steering head
const LOWER_YOKE := -0.92
const BUMP_CLEARANCE := 0.22 # tyre to lower yoke centre at full travel: the mudguard, half the yoke and 10 mm of air
const FOOT_TOP := 0.92 # an inverted leg's axle casting reaches this far up the stanchion
const BOSS_HALF := 0.24 # half the width of the axle boss
const BOSS_RADIUS := 0.23


# These four are heights above the steering head, as world Y.
static func top_yoke(host: Node3D) -> float:
	return _above_head(host, FrontR1M.TOP_YOKE, TOP_YOKE)


static func lower_yoke(host: Node3D) -> float:
	return _above_head(host, FrontR1M.LOWER_YOKE, LOWER_YOKE)


static func clip_on(host: Node3D) -> float:
	return _above_head(host, FrontR1M.CLIP_ON, 0.26)


static func _above_head(host: Node3D, along_leg_mm: float, usual: float) -> float:
	var parts: BikeRunningGear = host._running_gear
	return host.front_axle.y + along_leg_mm * 0.01 * cos(deg_to_rad(parts.rake_deg)) - host._head.y if parts.ohlins_fork else usual


# How far the steering axis lies behind the legs, square to them.
static func steer_offset(parts: BikeRunningGear, tyre_radius: float) -> float:
	if parts.fork_trail <= 0.0:
		return 0.30 # estimate
	var rake := deg_to_rad(parts.rake_deg)
	return tyre_radius * sin(rake) - parts.fork_trail * cos(rake)


# A point on the steering axis at the lower yoke's height plus LOWER_YOKE: high enough for the wheel to use its whole travel.
static func head_position(front: Vector3, parts: BikeRunningGear, tyre_radius: float) -> Vector3:
	var rake := deg_to_rad(parts.rake_deg)
	var height := (tyre_radius + parts.fork_travel + BUMP_CLEARANCE) * cos(rake) - LOWER_YOKE
	return front + Vector3(0.0, height, -height * tan(rake) - steer_offset(parts, tyre_radius) / cos(rake))


# The leg's bottom (on the axle line) and top. side 0 gives the line midway between the legs.
static func leg(host: Node3D, side: float) -> PackedVector3Array:
	var parts: BikeRunningGear = host._running_gear
	var bottom: Vector3 = host.front_axle + Vector3(side * (host._front_half + parts.fork_leg_offset()), 0.0, 0.0)
	var rise: float = host._head.y + _above_head(host, FrontR1M.LEG, TOP_ABOVE_HEAD) - bottom.y
	return PackedVector3Array([bottom, bottom + Vector3(0.0, rise, -rise * tan(deg_to_rad(parts.rake_deg)))])


static func at_height(bottom: Vector3, top: Vector3, y: float) -> Vector3:
	return bottom.lerp(top, (y - bottom.y) / (top.y - bottom.y))


# Across the bike, up the leg, and forward square to the leg.
static func leg_basis(ends: PackedVector3Array) -> Basis:
	var axis := (ends[1] - ends[0]).normalized()
	return Basis(Vector3.RIGHT, axis, Vector3.RIGHT.cross(axis))


# The steering axis level with the yoke that clamps the legs at this height above the head.
static func steer_point(host: Node3D, above_head: float) -> Vector3:
	var middle := leg(host, 0.0)
	return at_height(middle[0], middle[1], host._head.y + above_head) \
		- leg_basis(middle).z * steer_offset(host._running_gear, host._front_tire_radius)


static func add_leg(host: Node3D, parent: Node3D, side: int, steel: Material, dark: Material) -> void:
	var parts: BikeRunningGear = host._running_gear
	if parts.ohlins_fork:
		FrontR1M.add_leg(host, parent, side, steel)
		_add_fender_stays(host, parent, side, dark)
		return
	var ends := leg(host, side)
	var bottom := ends[0]
	var top := ends[1]
	var frame := leg_basis(ends)
	var axis := frame.y
	var outer := parts.fork_outer_radius()
	var inner := parts.fork_stanchion_radius
	var seal := bottom + axis * seal_height(parts, host._front_tire_radius)
	if parts.fork == BikeRunningGear.Fork.INVERTED:
		# the outer tube is clamped in the yokes; the stanchion ends in a casting that carries the axle and the caliper
		BikeChassis.add_member(parent, "ForkLower%d" % side, bottom + axis * 0.5, seal + axis * 0.2, inner, steel)
		BikeChassis.add_member(parent, "ForkUpper%d" % side, seal, top, outer, dark)
		BikeChassis.add_member(parent, "ForkSealCollar%d" % side, seal, seal + axis * 0.34, inner * 1.5, dark, outer)
		BikeChassis.add_member(parent, "ForkDustSeal%d" % side, seal - axis * 0.05, seal, inner * 1.4, Materials.tyre())
		BikeChassis.add_member(parent, "ForkAxleCasting%d" % side, bottom + axis * 0.12, bottom + axis * FOOT_TOP, parts.fork_foot_radius(), dark, outer)
	else:
		BikeChassis.add_member(parent, "ForkLower%d" % side, bottom, seal, outer, dark)
		BikeChassis.add_member(parent, "ForkUpper%d" % side, seal, top, inner, steel)
		BikeChassis.add_member(parent, "ForkDustSeal%d" % side, seal - axis * 0.10, seal + axis * 0.05, outer * 1.12, Materials.tyre(), inner * 1.1)
	# the axle boss, split below the axle and closed by two pinch bolts
	var across := Vector3(BOSS_HALF, 0.0, 0.0)
	BikeChassis.add_member(parent, "ForkAxleBoss%d" % side, bottom - across, bottom + across, BOSS_RADIUS, dark)
	var clamp_at := bottom - axis * 0.25
	var block := MeshInstance3D.new()
	block.name = "ForkPinchBlock%d" % side
	var shape := BoxMesh.new()
	shape.size = Vector3(BOSS_HALF * 1.8, 0.22, 0.30)
	block.mesh = shape
	block.material_override = dark
	block.transform = Transform3D(frame, clamp_at)
	parent.add_child(block)
	for i in 2:
		var at := clamp_at - axis * 0.03 + Vector3((i - 0.5) * 0.22, 0.0, 0.0)
		BikeChassis.add_member(parent, "ForkPinchBolt%d_%d" % [side, i], at - frame.z * 0.17, at + frame.z * 0.20, 0.045, steel)
	_add_fender_stays(host, parent, side, dark)


# The mudguard rides with the wheel, so it hangs off the unsprung half of the leg.
static func _add_fender_stays(host: Node3D, parent: Node3D, side: int, dark: Material) -> void:
	if host.bodywork != null: # its mudguard bolts straight to the legs
		return
	var parts: BikeRunningGear = host._running_gear
	var ends := leg(host, side)
	var fender_x: float = side * (host._front_half + 0.12)
	var from := ends[0] + leg_basis(ends).y * (FOOT_TOP - 0.32 if parts.fork == BikeRunningGear.Fork.INVERTED else 2.70)
	for lean: float in [-0.70, 0.10]:
		var reach: float = host._front_tire_radius + 0.12 - BikeChassis.FENDER_LIP * 0.5 # the middle of its side
		var to: Vector3 = host.front_axle + Vector3(fender_x, reach * cos(lean), reach * sin(lean))
		BikeChassis.add_member(parent, "FenderStay%d%s" % [side, "Rear" if lean < 0.0 else "Front"], from, to, 0.045, dark, 0.03)


# Along the leg from the axle to the sliding seal. Whichever tube slides, the bare stanchion left is the bike's full travel.
static func seal_height(parts: BikeRunningGear, tyre_radius: float) -> float:
	if parts.ohlins_fork:
		return FrontR1M.SEAL * 0.01
	if parts.fork == BikeRunningGear.Fork.INVERTED:
		return FOOT_TOP + parts.fork_travel + 0.10
	return tyre_radius + BUMP_CLEARANCE - 0.18


# A yoke: one plate square to the legs, round both leg clamps and the steering stem behind them. Its origin is on the stem.
static func add_yoke(host: Node3D, parent: Node3D, yoke_name: String, above_head: float, thickness: float, material: Material) -> void:
	var offset := steer_offset(host._running_gear, host._front_tire_radius)
	var parts: BikeRunningGear = host._running_gear
	var leg_x: float = host._front_half + parts.fork_leg_offset()
	var points := PackedVector2Array()
	for circle: Vector3 in [Vector3(-leg_x, offset, parts.fork_top_radius() + 0.07), Vector3(leg_x, offset, parts.fork_top_radius() + 0.07), Vector3(0.0, 0.0, 0.26)]:
		for i in 24:
			points.append(Vector2(circle.x, circle.y) + Vector2.from_angle(TAU * i / 24.0) * circle.z)
	var outline := Geometry2D.convex_hull(points) # closed: the last point repeats the first
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	var half := thickness * 0.5
	for i in outline.size() - 1:
		var a := outline[i]
		var b := outline[i + 1]
		var a0 := Vector3(a.x, -half, a.y)
		var b0 := Vector3(b.x, -half, b.y)
		var a1 := Vector3(a.x, half, a.y)
		var b1 := Vector3(b.x, half, b.y)
		for vertex: Vector3 in [Vector3(0, half, 0), a1, b1, Vector3(0, -half, 0), b0, a0, a0, b0, b1, a0, b1, a1]:
			surface.add_vertex(vertex)
	surface.generate_normals()
	var yoke := MeshInstance3D.new()
	yoke.name = yoke_name
	yoke.mesh = preload("res://scripts/model/parts/mesh_finish.gd").commit(surface)
	yoke.material_override = material
	yoke.transform = Transform3D(leg_basis(leg(host, 0.0)), steer_point(host, above_head))
	parent.add_child(yoke)
