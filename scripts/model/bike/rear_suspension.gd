extends RefCounted

# The frame's pivot plates, and the rear shock with whatever carries it. Layouts and link proportions were read off the
# pictures listed in docs/rear_suspension_references.md:
#   "link"                 Honda Pro-Link: rocker hung from the swingarm, rods forward to the frame
#   "frame_rocker"         Ducati V4, Kawasaki bottom-link Uni-Trak, RD350 YPVS: rocker on the frame, rods up to the swingarm
#   "horizontal_back_link" ZX-25R: shock lying above the arm, rocker bolted to the arm at its middle, tie rod to the frame
#   "twin_shock"           Sportster: a shock each side, bolted just ahead of the axle
# No maker publishes the positions: the pictures give proportions, and every length here is ESTIMATE.
# 1 unit = 100 mm. Offsets are from the swingarm pivot: y up, z forward, so rearward is negative.

const PLATE_T := 0.13
const PIVOT_HALF_MAX := 1.15
const LEG_T := 0.24 # an outboard frame leg's thickness at the pivot. ESTIMATE
const LEG_AIR := 0.05 # and its gap to the chain. ESTIMATE
# The outboard leg's side view, [height above the pivot, front edge, rear edge] from the pivot, traced off the 2015 R1 and R1M
# photos (docs/frame_references.md). The toe reaches ahead to the lower engine bolt.
const LEG := [[0.70, 0.20, -0.62], [0.35, 0.24, -0.62], [0.0, 0.30, -0.59], [-0.45, 0.30, -0.54], [-0.80, 0.45, -0.45], [-1.02, 0.56, -0.36], [-1.20, 0.44, -0.20]]
const COIL_RADIUS := 0.26
const COIL_WIRE := 0.05
const TWIN_LENGTH := 3.2 # eye to eye
const SHOULDER_RISE := 0.9 # where the frame rails stop being engine-wide and close in on the pivot
const TWIN_AT := 0.86 # how far along the arm the twin shocks bolt on (0 = pivot, 1 = axle)


# Outer half width of the frame at the swingarm pivot: the chain runs outboard of the plate.
static func pivot_half(chain_x: float) -> float:
	return clampf(absf(chain_x) - 0.14, 0.6, PIVOT_HALF_MAX)


# The same for this bike. With a windowed arm the frame's legs stand OUTBOARD of the chain, which runs between leg and arm.
static func frame_half(host: Node3D) -> float:
	if not host._running_gear.windowed_swingarm:
		return pivot_half(host._chain_x)
	var drive_half: float = 0.12 if host._belt_drive else host._dims.outer_face
	return absf(host._chain_x) + drive_half + LEG_AIR + LEG_T


# `foot_front`: how far ahead of the pivot the frame rail's foot reaches. `setback`: how far behind the pivot the plates have to stay above it, to pass behind a carburetted engine's airbox.
static func build_plates(chassis: Node3D, pivot: Vector3, half: float, frame_half_width: float, setback: float,
		steel: Material, material: Material, foot_front := 0.1) -> void:
	var inner := half - PLATE_T * 0.5
	var front := 0.1 if setback <= 0.0 else -setback
	var back := minf(-0.62, front - 0.51) # a deep casting round the pivot, not a strip
	for side in [-1.0, 1.0]:
		# rows from the frame shoulder down to the link bracket: [x centre, y, z front, z back]
		var rows := [
			[side * frame_half_width, pivot.y + SHOULDER_RISE + 0.08, pivot.z + maxf(foot_front, front + 0.25), pivot.z + back],
			[side * frame_half_width, pivot.y + SHOULDER_RISE - 0.06, pivot.z + front + (0.25 if setback <= 0.0 else 0.0), pivot.z + back],
			[side * inner, pivot.y + 0.45, pivot.z + front, pivot.z + back],
			[side * inner, pivot.y + 0.2, pivot.z + front, pivot.z + back],
			[side * inner, pivot.y + 0.17, pivot.z + 0.1, pivot.z + back],
			[side * inner, pivot.y - 0.2, pivot.z + 0.1, pivot.z + back], # no further forward: the crankcase is there
			[side * inner, pivot.y - 0.75, pivot.z + 0.08, pivot.z + back + 0.22]]
		var lower := []
		var upper := []
		for row in rows:
			lower.append(Vector3(row[0], row[1], row[2]))
			upper.append(Vector3(row[0], row[1], row[3]))
		_plate(chassis, "PivotPlate%d" % int(side), lower, upper, -PLATE_T * 0.5, PLATE_T * 0.5, material)
		# the machined boss the pivot bolt is clamped against
		BikeChassis.add_member(chassis, "PivotBoss%d" % int(side), pivot + Vector3(side * (half - 0.02), 0, 0),
			pivot + Vector3(side * (half + 0.025), 0, 0), 0.19, steel)


# The rear leg of a cast frame whose chain runs inside it: one deep piece from the spar down past the pivot.
static func build_legs(chassis: Node3D, pivot: Vector3, half: float, frame_half_width: float, foot_front: float,
		tilt: float, steel: Material, material: Material) -> void:
	for side: int in [-1, 1]:
		var rows := [[frame_half_width, SHOULDER_RISE + 0.06, foot_front, -0.62, 0.32]] # x, height, front, rear, thickness
		for row: Array in LEG:
			var in_x := smoothstep(0.5, SHOULDER_RISE, row[0])
			rows.append([lerpf(half - LEG_T * 0.5, frame_half_width, in_x), row[0], row[1], row[2], lerpf(LEG_T, 0.32, in_x)])
		var rings := []
		for i in rows.size() - 1:
			for k in 6 + (1 if i == rows.size() - 2 else 0):
				var at := []
				for j in 5:
					at.append(cubic_interpolate(float(rows[i][j]), rows[i + 1][j], rows[maxi(i - 1, 0)][j], rows[mini(i + 2, rows.size() - 1)][j], k / 6.0))
				# the tilt fades out into the spar, so the leg stays joined to it
				var turn := Basis(Vector3.RIGHT, -tilt * (1.0 - smoothstep(0.35, SHOULDER_RISE, at[1])))
				rings.append(BikeSwingarm.ring(pivot + turn * Vector3(side * at[0], at[1], at[2]),
					pivot + turn * Vector3(side * at[0], at[1], at[3]), at[4] * 0.5, 0.07, 0.07))
		BikeSwingarm.add_loft(chassis, "PivotPlate%d" % side, [rings], material)
		BikeChassis.add_member(chassis, "PivotBoss%d" % side, pivot + Vector3(side * (half - 0.02), 0, 0),
			pivot + Vector3(side * (half + 0.025), 0, 0), 0.19, steel)


# `frame_z` is a Callable: the frame upright's z at a given height. `tyre_front` is the rear tyre's forward-most z.
static func build(chassis: Node3D, layout: String, pivot: Vector3, rear: Vector3, half: float,
		frame_half_width: float, frame_z: Callable, rear_half: float, drive_clear: float, single_sided: bool,
		steel: Material, dark: Material, spring: Material, tyre_front: float) -> void:
	if layout == "twin_shock":
		_twin(chassis, pivot, rear, frame_half_width, frame_z, rear_half, drive_clear, single_sided, steel, dark, spring)
		return
	var mount := _arm_mount(chassis, pivot, rear, tyre_front, dark)
	if layout == "horizontal_back_link":
		_back_link(chassis, pivot, mount, half, frame_half_width, frame_z, steel, dark, spring)
	elif layout == "frame_rocker":
		_frame_rocker(chassis, pivot, mount, half, frame_half_width, frame_z, steel, dark, spring)
	else:
		_pro_link(chassis, pivot, mount, half, frame_half_width, frame_z, steel, dark, spring)


# The cross piece of the swingarm that the linkage bolts to: the torsion box of a pair, a stub off a single arm.
static func _arm_mount(chassis: Node3D, pivot: Vector3, rear: Vector3, tyre_front: float, dark: Material) -> Vector3:
	var brace := chassis.get_node_or_null("SwingarmBrace") as MeshInstance3D
	if brace != null:
		return brace.position
	var z := BikeSwingarm.brace_z(pivot, rear, tyre_front)
	for arm_name in ["Swingarm-1", "Swingarm1"]:
		var arm := chassis.get_node_or_null(arm_name) as MeshInstance3D
		if arm == null:
			continue
		var path: Array = arm.get_meta("path")
		for i in path.size() - 1:
			var a: Vector3 = path[i]
			var b: Vector3 = path[i + 1]
			if z <= a.z and z >= b.z:
				var from := a.lerp(b, inverse_lerp(a.z, b.z, z))
				var to := Vector3(-signf(from.x) * 0.26, from.y, z)
				BikeChassis.add_member(chassis, "SwingarmLinkBridge", from, to, 0.13, dark)
				return Vector3(0.0, from.y, z)
	return Vector3(0.0, pivot.y, z)


static func _arm_lugs(chassis: Node3D, mount: Vector3, eye: Vector3, dark: Material) -> void:
	for side in [-1.0, 1.0]:
		var x := Vector3(side * 0.045, 0.0, 0.0)
		_bar(chassis, "SwingarmLinkLug%d" % int(side), mount + x, eye + x, -0.03, 0.03, 0.09, dark)


# The frame end of a linkage: a cross tube between the plates, and two lugs from it to the eye.
static func _frame_lugs(chassis: Node3D, pivot: Vector3, eye: Vector3, half: float, dark: Material, lift := 0.0) -> void:
	var tube := Vector3(0.0, eye.y + lift, maxf(eye.z, pivot.z - 0.14))
	if half > PIVOT_HALF_MAX: # legs outboard of the chain: the tube has to pass between its two runs
		tube.y = pivot.y - 0.41
	var reach := Vector3(half - PLATE_T * 0.5, 0.0, 0.0)
	BikeChassis.add_member(chassis, "LinkCrossmember", tube - reach, tube + reach, 0.07, dark)
	for side in [-1.0, 1.0]:
		var x := Vector3(side * 0.045, 0.0, 0.0)
		_bar(chassis, "LinkLug%d" % int(side), tube + x, eye + x, -0.03, 0.03, 0.08, dark)


# Read off Honda's Pro-Link drawing (CB500X). As shares of the pivot-to-rocker-bolt distance the rods meet the frame at 0.37,
# the shock foot is at 0.62, the shock top at 0.80 and the rod bolt at 0.86; heights are scaled the same way.
static func _pro_link(chassis: Node3D, pivot: Vector3, mount: Vector3, half: float, frame_half_width: float, frame_z: Callable,
		steel: Material, dark: Material, spring: Material) -> void:
	var reach := mount.z - pivot.z
	var arm_eye := Vector3(0.0, pivot.y - 0.23, mount.z)
	var shock_eye := pivot + Vector3(0.0, -0.44, reach * 0.62)
	var rod_eye := pivot + Vector3(0.0, -0.64, reach * 0.86)
	var frame_eye := pivot + Vector3(0.0, -0.6, maxf(reach * 0.37, -0.6))
	var top := pivot + Vector3(0.0, 2.3, reach * 0.8)
	_arm_lugs(chassis, mount, arm_eye, dark)
	_frame_lugs(chassis, pivot, frame_eye, half, dark)
	_rocker(chassis, [arm_eye, shock_eye, rod_eye], false, steel)
	_rods(chassis, rod_eye, frame_eye, steel)
	_top_mount(chassis, top, frame_half_width, frame_z, dark)
	_shock(chassis, "", top, shock_eye, steel, dark, spring)


# Read off the Panigale V4 link photo and parts diagram, and the Ninja H2 close-up: the rocker's front bolt is on the frame,
# the rods leave its lowest corner and climb rearward to the arm, and the shock stands on its rear end.
static func _frame_rocker(chassis: Node3D, pivot: Vector3, mount: Vector3, half: float, frame_half_width: float, frame_z: Callable,
		steel: Material, dark: Material, spring: Material) -> void:
	var frame_eye := pivot + Vector3(0.0, -0.37, -0.12)
	var arm_eye := Vector3(0.0, mount.y - 0.26, mount.z)
	var reach := mount.z - frame_eye.z
	var rod_eye := frame_eye + Vector3(0.0, -0.21, reach * 0.2)
	var shock_eye := frame_eye + Vector3(0.0, -0.1, reach * 0.63)
	# the top leans no further forward than the foot, so the spring stays off the swingarm's front tube
	var top := pivot + Vector3(0.0, 2.3, minf(-0.8, shock_eye.z - pivot.z))
	_arm_lugs(chassis, mount, arm_eye, dark)
	_frame_lugs(chassis, pivot, frame_eye, half, dark, 0.15) # the tube passes above the Panigale's exhaust valve motor
	_rocker(chassis, [frame_eye, shock_eye, rod_eye], false, steel)
	_rods(chassis, rod_eye, arm_eye, steel)
	_top_mount(chassis, top, frame_half_width, frame_z, dark)
	_shock(chassis, "", top, shock_eye, steel, dark, spring)


# Read off the ZX-25R linkage photo: a bowed rocker with three bolts. The middle, lowest one is on the swingarm, the front one
# carries a tie rod down to the frame, and the rear, highest one pushes the shock forward.
static func _back_link(chassis: Node3D, pivot: Vector3, mount: Vector3, half: float, frame_half_width: float, frame_z: Callable,
		steel: Material, dark: Material, spring: Material) -> void:
	# the bracket on the arm leans forward off the torsion box, which keeps the shock's end ahead of the tyre
	var arm_eye := Vector3(0.0, pivot.y + 0.72, mount.z + 0.8)
	var tie_eye := arm_eye + Vector3(0.0, 0.18, 0.62)
	var shock_eye := arm_eye + Vector3(0.0, 0.5, -0.6)
	var frame_eye := pivot + Vector3(0.0, 0.42, -0.45)
	var front := Vector3(0.0, shock_eye.y + 0.2, pivot.z - 0.12)
	_arm_lugs(chassis, mount, arm_eye, dark)
	_frame_lugs(chassis, pivot, frame_eye, half, dark)
	_rocker(chassis, [arm_eye, shock_eye, tie_eye], true, steel)
	_rods(chassis, tie_eye, frame_eye, steel)
	_top_mount(chassis, front, frame_half_width, frame_z, dark)
	_shock(chassis, "", front, shock_eye, steel, dark, spring)


static func _twin(chassis: Node3D, pivot: Vector3, rear: Vector3, frame_half_width: float, frame_z: Callable, rear_half: float,
		drive_clear: float, single_sided: bool, steel: Material, dark: Material, spring: Material) -> void:
	var arm_side := signf(drive_clear) if drive_clear != 0.0 else -1.0
	for side in ([arm_side] if single_sided else [-1.0, 1.0]):
		var tag := str(int(side))
		var arm_x := BikeSwingarm.axle_centre(rear_half, drive_clear, side, single_sided)
		var x: float = arm_x + side * (BikeSwingarm.AXLE_W * BikeSwingarm.arm_scale_of(single_sided).x * 0.5 + COIL_RADIUS + COIL_WIRE)
		var top := twin_top(pivot, rear) + Vector3(x, 0.0, 0.0)
		var bottom := top - Vector3(0.0, cos(0.5), sin(0.5)) * TWIN_LENGTH
		BikeChassis.add_member(chassis, "ShockStudLower" + tag, Vector3(arm_x, bottom.y - 0.12, bottom.z), bottom, 0.07, steel)
		BikeChassis.add_member(chassis, "ShockStudUpper" + tag, Vector3(side * frame_half_width, top.y, frame_z.call(top.y)), top, 0.1, dark)
		_shock(chassis, tag, top, bottom, steel, dark, spring)


# The twin shocks' upper eyes, at x 0: they lean forward from the arm, as on the Sportster.
static func twin_top(pivot: Vector3, rear: Vector3) -> Vector3:
	return Vector3(0.0, lerpf(pivot.y, rear.y, TWIN_AT) + 0.2, lerpf(pivot.z, rear.z, TWIN_AT)) + Vector3(0.0, cos(0.5), sin(0.5)) * TWIN_LENGTH


static func _top_mount(chassis: Node3D, eye: Vector3, frame_half_width: float, frame_z: Callable, material: Material) -> void:
	var z: float = frame_z.call(eye.y)
	BikeChassis.add_member(chassis, "ShockCrossmember", Vector3(-frame_half_width, eye.y, z), Vector3(frame_half_width, eye.y, z), 0.09, material)
	for side in [-1.0, 1.0]:
		var lug := Vector3(eye.x + side * 0.11, eye.y, eye.z)
		BikeChassis.add_member(chassis, "ShockLug%d" % int(side), Vector3(lug.x, eye.y, z), lug, 0.06, material)


# holes: [the bolt it turns on, shock eye, rod eye]. A pair of cheek plates with a round eye and a bolt at each hole.
# `bowed` runs the plate rod eye -> first bolt -> shock eye, like the ZX-25R's; otherwise it is a triangle.
static func _rocker(chassis: Node3D, holes: Array, bowed: bool, steel: Material) -> void:
	var lower := []
	var upper := []
	if bowed:
		var line := [holes[2], holes[0], holes[1]]
		for i in line.size():
			var along: Vector3 = (line[mini(i + 1, 2)] - line[maxi(i - 1, 0)]).normalized()
			var across := Vector3(0.0, -along.z, along.y) * 0.1
			lower.append(line[i] + across)
			upper.append(line[i] - across)
	else:
		var centre: Vector3 = (holes[0] + holes[1] + holes[2]) / 3.0
		var out := []
		for hole in holes:
			out.append(hole + (hole - centre).normalized() * 0.07)
		lower = [out[0], out[2]]
		upper = [out[1], out[1]]
	for side in [-1.0, 1.0]:
		var x0 := minf(side * 0.09, side * 0.14)
		var plate := _plate(chassis, "Rocker%d" % int(side), lower, upper, x0, x0 + 0.05, steel)
		plate.set_meta("holes", holes)
	for i in holes.size():
		var eye := Vector3(0.145, 0.0, 0.0)
		var bolt := Vector3(0.24, 0.0, 0.0)
		for side in [-1.0, 1.0]:
			BikeChassis.add_member(chassis, "RockerEye%d_%d" % [i + 1, int(side)], holes[i] + eye * side * 0.6, holes[i] + eye * side, 0.1, steel)
		BikeChassis.add_member(chassis, "RockerBolt%d" % (i + 1), holes[i] - bolt, holes[i] + bolt, 0.05, steel)


# Flat forged bars with a round eye at each end, either side of the rocker.
static func _rods(chassis: Node3D, from: Vector3, to: Vector3, steel: Material) -> void:
	for side in [-1.0, 1.0]:
		var x := Vector3(side * 0.185, 0.0, 0.0)
		_bar(chassis, "LinkRod%d" % int(side), from + x, to + x, -0.025, 0.025, 0.09, steel)
		for end in [["A", from], ["B", to]]:
			var at: Vector3 = end[1] + x
			BikeChassis.add_member(chassis, "LinkRodEye%s%d" % [end[0], int(side)], at - Vector3(0.03, 0, 0), at + Vector3(0.03, 0, 0), 0.08, steel)
	BikeChassis.add_member(chassis, "LinkRodBolt", to - Vector3(0.24, 0, 0), to + Vector3(0.24, 0, 0), 0.05, steel)


# A flat bar from a to b, `height` deep, lying between x0 and x1 beside that line.
static func _bar(chassis: Node3D, part: String, a: Vector3, b: Vector3, x0: float, x1: float, height: float, material: Material) -> void:
	var along := (b - a).normalized()
	if along == Vector3.ZERO:
		return
	var across := Vector3(0.0, -along.z, along.y).normalized() * height * 0.5
	_plate(chassis, part, [a + across, b + across], [a - across, b - across], x0, x1, material)


# A flat plate standing in the yz plane between two edge lines, x0..x1 thick about each point's own x.
static func _plate(chassis: Node3D, part: String, lower: Array, upper: Array, x0: float, x1: float, material: Material) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var a := Vector3(x0, 0, 0)
	var b := Vector3(x1, 0, 0)
	var rings := []
	for i in lower.size():
		rings.append([lower[i] + a, lower[i] + b, upper[i] + b, upper[i] + a])
	for i in rings.size() - 1:
		for k in 4:
			var k2 := (k + 1) % 4
			BikeSwingarm._add_quad(verts, normals, indices, rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k])
	var last: Array = rings[rings.size() - 1]
	BikeSwingarm._add_quad(verts, normals, indices, rings[0][3], rings[0][2], rings[0][1], rings[0][0])
	BikeSwingarm._add_quad(verts, normals, indices, last[0], last[1], last[2], last[3])
	return _mesh(chassis, part, verts, normals, indices, material)


static func _shock(chassis: Node3D, tag: String, top: Vector3, bottom: Vector3, steel: Material, dark: Material, spring: Material) -> void:
	var axis := bottom - top
	# damper body inside the coil, its rod, and the solid foot below the spring that carries the lower eye
	BikeChassis.add_member(chassis, "ShockBody" + tag, top, top + axis * 0.5, 0.17, dark)
	BikeChassis.add_member(chassis, "ShockRod" + tag, top + axis * 0.5, top + axis * 0.8, 0.07, steel)
	BikeChassis.add_member(chassis, "ShockFoot" + tag, top + axis * 0.77, bottom - axis.normalized() * 0.06, 0.16, dark, 0.09)
	for eye in [["ShockEyeTop", top], ["ShockEyeBottom", bottom]]:
		BikeChassis.add_member(chassis, eye[0] + tag, eye[1] - Vector3(0.07, 0, 0), eye[1] + Vector3(0.07, 0, 0), 0.09, steel)
	for seat in [["ShockSeatTop", 0.12], ["ShockSeatBottom", 0.77]]:
		var at: Vector3 = top + axis * float(seat[1])
		var half := axis.normalized() * 0.03
		BikeChassis.add_member(chassis, seat[0] + tag, at - half, at + half, COIL_RADIUS + COIL_WIRE, steel)
	var coil := _coil(chassis, "ShockSpring" + tag, top + axis * 0.14, top + axis * 0.75, spring)
	coil.set_meta("eyes", [top, bottom])


static func _coil(chassis: Node3D, part: String, from: Vector3, to: Vector3, material: Material) -> MeshInstance3D:
	var axis := to - from
	var dir := axis.normalized()
	var u := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.UP).normalized()
	var v := dir.cross(u)
	var turns := maxi(4, roundi(axis.length() / 0.27))
	var steps := turns * 16
	var rings := []
	for i in steps + 1:
		var angle := TAU * turns * i / steps
		var out := u * cos(angle) + v * sin(angle)
		var centre := from + axis * (float(i) / steps) + out * COIL_RADIUS
		var ring := []
		for k in 6:
			var a := TAU * k / 6.0
			ring.append(centre + (out * cos(a) + dir * sin(a)) * COIL_WIRE)
		rings.append(ring)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in steps:
		for k in 6:
			var k2 := (k + 1) % 6
			BikeSwingarm._add_quad(verts, normals, indices, rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k])
	return _mesh(chassis, part, verts, normals, indices, material)


static func _mesh(parent: Node3D, part: String, verts: PackedVector3Array, normals: PackedVector3Array,
		indices: PackedInt32Array, material: Material) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, preload("res://scripts/model/parts/mesh_finish.gd").smooth(arrays, 70.0 if part.begins_with("ShockSpring") else 40.0))
	var node := MeshInstance3D.new()
	node.name = part
	node.mesh = mesh
	var two_sided := (material as StandardMaterial3D).duplicate() as StandardMaterial3D if material is StandardMaterial3D else null
	if two_sided != null:
		two_sided.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = two_sided if two_sided != null else material
	parent.add_child(node)
	return node
