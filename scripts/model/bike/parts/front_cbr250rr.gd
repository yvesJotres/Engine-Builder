class_name FrontCBR250RR
extends RefCounted

# The CBR250RR (MC51) front brake master kit: the Nissin master casting, the separate holder under its mounting ears,
# the tall lever pivot post, the cap and the oil-bolt hardware. The 2020 parts catalogue F-5-10 shows these as parts 7,
# 10, 14/15, 9 and 16/17; the shape and scale are from docs/brake_references.md.
# The lever itself is built in BikeCockpit (it has to move with the brake input); this part provides its pivot post and
# the eye it sits in. The two 6x22 holder bolts run up through the mounting ears under the master.

const MM := 0.01

# Master casting and reservoir, millimetres along the bar inboard of the grip's inner end and off the bar (+up/+forward).
const BODY_AT := 60.0
const BODY_LENGTH := 64.0
const BODY_RADIUS := 13.0
const BODY_UP := 28.0
const BODY_FORWARD := 8.0
const RESERVOIR_AT := 59.0
const RESERVOIR_LENGTH := 58.0
const RESERVOIR_WIDTH := 32.0
const RESERVOIR_HEIGHT := 16.0
const RESERVOIR_UP := 48.0
const RESERVOIR_LOWER_LENGTH := 52.0
const RESERVOIR_LOWER_WIDTH := 26.0
const RESERVOIR_BOTTOM_RADIUS := 4.0
const RESERVOIR_TOP_RADIUS := 5.0
const CAP_LENGTH := 60.0
const CAP_WIDTH := 34.0
const CAP_HEIGHT := 3.0
const CAP_UP := 57.5
const CAP_RADIUS := 5.0
const SCREW_AT := 21.2
const SCREW_RADIUS := 4.0
const SCREW_HEIGHT := 1.0
const SCREW_UP := 59.0

# The holder (part 10): a split clamp around the bar, under the two mounting ears. The open side faces down.
const HOLDER_AT := 22.5
const HOLDER_INNER := 10.1
const HOLDER_OUTER := 16.0
const HOLDER_WIDTH := 18.0
const HOLDER_GAP_DEG := 80.0
const MOUNT_EAR_AT := [15.0, 30.0]
const MOUNT_EAR_UP := 18.0
const MOUNT_EAR_FORWARD := 0.0
const MOUNT_EAR_OUTER := 7.5
const MOUNT_EAR_INNER := 3.4
const MOUNT_EAR_THICKNESS := 6.0
const MOUNT_BASE_AT := 22.5
const MOUNT_BASE_UP := 18.0
const MOUNT_BASE_FORWARD := 4.0
const MOUNT_BASE_LENGTH := 12.0
const MOUNT_BASE_HEIGHT := 6.0
const MOUNT_BASE_WIDTH := 14.0
const HOLDER_BOLT_RADIUS := 3.0
const HOLDER_BOLT_HEAD_RADIUS := 5.5
const HOLDER_BOLT_HEAD_HEIGHT := 4.0
const HOLDER_BOLT_HEAD_UP := 23.0

# The tall lever pivot post and the lever eye that sits over it (the lever is in BikeCockpit).
const PIVOT_AT := 18.0
const PIVOT_FORWARD := 26.0
const PIVOT_UP := 40.0
const PIVOT_POST_TOP := 32.0
const PIVOT_POST_BOTTOM := 15.0
const PIVOT_POST_RADIUS := 8.0
const PIVOT_INNER := 5.2
const PIVOT_OUTER := 9.0
const PIVOT_COLLAR_HEIGHT := 2.0
const PIVOT_ARM_AT := 18.0
const PIVOT_ARM_UP := 18.0
const PIVOT_ARM_FORWARD := 18.5
const PIVOT_ARM_LENGTH := 12.0
const PIVOT_ARM_HEIGHT := 6.0
const PIVOT_ARM_WIDTH := 15.0

# The inboard banjo outlet and the M10 oil bolt and its two sealing washers.
const BANJO_AT := 102.0
const BANJO_UP := 20.0
const BANJO_FORWARD := 8.0
const BANJO_NECK_RADIUS := 6.5
const BANJO_EYE_HALF := 6.5
const BANJO_WASHER_RADIUS := 10.5
const BANJO_WASHER_HEIGHT := 1.5
const BANJO_BOLT_RADIUS := 6.93
const BANJO_BOLT_HEIGHT := 5.0


# Adds the master kit to `parent`; returns the top face of the hose eye for the shared brake-line builder.
static func add_master(parent: Node3D, bar: Array, steel: Material, dark: Material) -> Vector3:
	var dir: Vector3 = bar[2]
	var grip_from: Vector3 = bar[3]
	var up_perp := (Vector3.UP - dir * dir.y).normalized()
	var box_basis := Basis(dir, up_perp, dir.cross(up_perp))
	var shell := dark.duplicate() as StandardMaterial3D
	shell.cull_mode = BaseMaterial3D.CULL_DISABLED

	# The body mesh sits in a container at the body's outboard end, where the rest of the model asks for the master.
	var master := Node3D.new()
	master.name = "FrontMasterCylinder"
	master.position = _at(grip_from, dir, BODY_AT - BODY_LENGTH * 0.5, BODY_UP, BODY_FORWARD)
	parent.add_child(master)
	_add_tube(master, "Body", _at(grip_from, dir, BODY_AT, BODY_UP, BODY_FORWARD) - master.position,
		dir, BODY_RADIUS, BODY_LENGTH, dark)

	# The reservoir and its cap are rounded and tapered; a hard box was the old stand-in.
	_add_rounded_prism(parent, "FrontReservoir", _at(grip_from, dir, RESERVOIR_AT, RESERVOIR_UP, BODY_FORWARD),
		Vector2(RESERVOIR_LOWER_LENGTH, RESERVOIR_LOWER_WIDTH), Vector2(RESERVOIR_LENGTH, RESERVOIR_WIDTH),
		RESERVOIR_HEIGHT, RESERVOIR_BOTTOM_RADIUS, RESERVOIR_TOP_RADIUS, box_basis, shell)
	_add_rounded_prism(parent, "FrontReservoirCap", _at(grip_from, dir, RESERVOIR_AT, CAP_UP, BODY_FORWARD),
		Vector2(CAP_LENGTH, CAP_WIDTH), Vector2(CAP_LENGTH, CAP_WIDTH), CAP_HEIGHT, CAP_RADIUS, CAP_RADIUS, box_basis, shell)
	for sign_at: float in [-1.0, 1.0]:
		_add_tube(parent, "FrontReservoirScrew%d" % (1 if sign_at > 0.0 else 0),
			_at(grip_from, dir, RESERVOIR_AT + sign_at * SCREW_AT, SCREW_UP, BODY_FORWARD),
			Vector3.UP, SCREW_RADIUS, SCREW_HEIGHT, dark)

	# The holder is the separate split clamp; its open side is down, the mounting ears and bolts sit on top.
	var gap := deg_to_rad(HOLDER_GAP_DEG)
	_add_arc_ring(parent, "FrontMasterClamp", _at(grip_from, dir, HOLDER_AT, 0.0, 0.0),
		HOLDER_INNER, HOLDER_OUTER, HOLDER_WIDTH, PI + gap * 0.5, PI + TAU - gap * 0.5, box_basis, shell)
	for i in MOUNT_EAR_AT.size():
		var station: float = MOUNT_EAR_AT[i]
		_add_ring(parent, "FrontMasterMountEar%d" % i, _at(grip_from, dir, station, MOUNT_EAR_UP, MOUNT_EAR_FORWARD),
			MOUNT_EAR_INNER, MOUNT_EAR_OUTER, MOUNT_EAR_THICKNESS, Basis(Vector3(0.0, 0.0, 1.0), PI * 0.5), dark)
		# 96001-06022-07, BOLT, FLANGE, 6X22: visible head and the shank through the ear into the holder.
		_add_tube(parent, "FrontMasterHolderBolt%d" % i, _at(grip_from, dir, station, 17.5, MOUNT_EAR_FORWARD),
			Vector3.UP, HOLDER_BOLT_RADIUS, 7.0, steel)
		_add_hex(parent, "FrontMasterHolderBoltHead%d" % i, _at(grip_from, dir, station, HOLDER_BOLT_HEAD_UP, MOUNT_EAR_FORWARD),
			HOLDER_BOLT_HEAD_RADIUS, HOLDER_BOLT_HEAD_HEIGHT, steel)
	_add_box(parent, "FrontMasterMountBase", _at(grip_from, dir, MOUNT_BASE_AT, MOUNT_BASE_UP, MOUNT_BASE_FORWARD),
		Vector3(MOUNT_BASE_LENGTH, MOUNT_BASE_HEIGHT, MOUNT_BASE_WIDTH) * MM, box_basis, dark)

	# The tall pivot post is the lever's pivot, not the flat mounting ear. The eye above it is built with the lever.
	_add_tube(parent, "FrontMasterPivotPost", _at(grip_from, dir, PIVOT_AT, (PIVOT_POST_BOTTOM + PIVOT_POST_TOP) * 0.5, PIVOT_FORWARD),
		Vector3.UP, PIVOT_POST_RADIUS, PIVOT_POST_TOP - PIVOT_POST_BOTTOM, dark)
	_add_box(parent, "FrontMasterPivotArm", _at(grip_from, dir, PIVOT_ARM_AT, PIVOT_ARM_UP, PIVOT_ARM_FORWARD),
		Vector3(PIVOT_ARM_LENGTH, PIVOT_ARM_HEIGHT, PIVOT_ARM_WIDTH) * MM, box_basis, dark)
	var pivot := Node3D.new()
	pivot.name = "FrontMasterPivot"
	pivot.position = _at(grip_from, dir, PIVOT_AT, PIVOT_UP, PIVOT_FORWARD)
	parent.add_child(pivot)
	_add_ring(pivot, "Collar", Vector3(0.0, (PIVOT_POST_TOP - PIVOT_UP) * MM, 0.0),
		PIVOT_INNER, PIVOT_OUTER, PIVOT_COLLAR_HEIGHT, Basis(Vector3(0.0, 0.0, 1.0), PI * 0.5), dark)

	# The outlet and the oil-bolt hardware.
	var port := _at(grip_from, dir, BANJO_AT, BANJO_UP + BANJO_EYE_HALF, BANJO_FORWARD)
	_add_tube(parent, "FrontMasterBanjo", _at(grip_from, dir, (BODY_AT + BODY_LENGTH * 0.5 + BANJO_AT) * 0.5, BANJO_UP, BANJO_FORWARD),
		dir, BANJO_NECK_RADIUS, BANJO_AT - (BODY_AT + BODY_LENGTH * 0.5), dark)
	_add_tube(parent, "FrontMasterBanjoWasherTop", _at(grip_from, dir, BANJO_AT, BANJO_UP + BANJO_EYE_HALF + BANJO_WASHER_HEIGHT * 0.5, BANJO_FORWARD),
		Vector3.UP, BANJO_WASHER_RADIUS, BANJO_WASHER_HEIGHT, steel)
	_add_tube(parent, "FrontMasterBanjoWasherBottom", _at(grip_from, dir, BANJO_AT, BANJO_UP - BANJO_EYE_HALF - BANJO_WASHER_HEIGHT * 0.5, BANJO_FORWARD),
		Vector3.UP, BANJO_WASHER_RADIUS, BANJO_WASHER_HEIGHT, steel)
	_add_hex(parent, "FrontMasterBanjoBolt", _at(grip_from, dir, BANJO_AT,
		BANJO_UP + BANJO_EYE_HALF + BANJO_WASHER_HEIGHT + BANJO_BOLT_HEIGHT * 0.5, BANJO_FORWARD),
		BANJO_BOLT_RADIUS, BANJO_BOLT_HEIGHT, steel)
	return port


static func _at(grip_from: Vector3, dir: Vector3, along: float, up: float, forward: float) -> Vector3:
	return grip_from - dir * (along * MM) + Vector3.UP * (up * MM) + Vector3.BACK * (forward * MM)


static func _add_tube(parent: Node3D, tube_name: String, centre: Vector3, axis: Vector3,
		radius: float, length: float, material: Material) -> void:
	var tube := MeshInstance3D.new()
	tube.name = tube_name
	var shape := CylinderMesh.new()
	shape.top_radius = radius * MM
	shape.bottom_radius = radius * MM
	shape.height = length * MM
	tube.mesh = shape
	tube.material_override = material
	tube.position = centre
	tube.quaternion = Quaternion(Vector3.UP, axis.normalized())
	parent.add_child(tube)


static func _add_hex(parent: Node3D, hex_name: String, centre: Vector3, radius: float, height: float, material: Material) -> void:
	var hex := MeshInstance3D.new()
	hex.name = hex_name
	var shape := CylinderMesh.new()
	shape.top_radius = radius * MM
	shape.bottom_radius = radius * MM
	shape.height = height * MM
	shape.radial_segments = 6
	hex.mesh = shape
	hex.material_override = material
	hex.position = centre
	parent.add_child(hex)


static func _add_box(parent: Node3D, box_name: String, centre: Vector3, size: Vector3,
		basis: Basis, material: Material) -> void:
	var box := MeshInstance3D.new()
	box.name = box_name
	var shape := BoxMesh.new()
	shape.size = size
	box.mesh = shape
	box.material_override = material
	box.position = centre
	box.basis = basis
	parent.add_child(box)


static func _add_ring(parent: Node3D, ring_name: String, centre: Vector3, inner: float, outer: float,
		thickness: float, basis: Basis, material: Material) -> void:
	var ring := MeshInstance3D.new()
	ring.name = ring_name
	ring.mesh = BikeMeshes.annulus_mesh(inner * MM, outer * MM, thickness * MM)
	ring.material_override = material
	ring.position = centre
	ring.basis = basis
	parent.add_child(ring)


static func _add_arc_ring(parent: Node3D, ring_name: String, centre: Vector3, inner: float, outer: float,
		thickness: float, start_angle: float, end_angle: float, basis: Basis, material: Material) -> void:
	var ring := MeshInstance3D.new()
	ring.name = ring_name
	ring.mesh = BikeMeshes.arc_annulus_mesh(inner * MM, outer * MM, thickness * MM, start_angle, end_angle)
	ring.material_override = material
	ring.position = centre
	ring.basis = basis
	parent.add_child(ring)


# A rounded-rectangle prism in local X/Z, centred in Y. The lower and upper outlines can differ, so the reservoir
# tapers into the body; the cap is a straight rounded slab.
static func _add_rounded_prism(parent: Node3D, node_name: String, centre: Vector3, lower_size: Vector2,
		upper_size: Vector2, height: float, lower_radius: float, upper_radius: float, basis: Basis, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = node_name
	mesh.mesh = _rounded_prism_mesh(lower_size, upper_size, height, lower_radius, upper_radius)
	mesh.material_override = material
	mesh.position = centre
	mesh.basis = basis
	parent.add_child(mesh)


static func _rounded_prism_mesh(lower_size: Vector2, upper_size: Vector2, height: float,
		lower_radius: float, upper_radius: float, corner_segments := 3) -> ArrayMesh:
	var low := _rounded_rect_points(lower_size.x * MM, lower_size.y * MM, lower_radius * MM, corner_segments)
	var high := _rounded_rect_points(upper_size.x * MM, upper_size.y * MM, upper_radius * MM, corner_segments)
	var half := height * MM * 0.5
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Top and bottom faces (a fan; both shapes are convex and have the same point count).
	var count := low.size()
	for i in count:
		var j := (i + 1) % count
		_face_triangle(surface, Vector3(0.0, half, 0.0), Vector3(high[j].x, half, high[j].y), Vector3(high[i].x, half, high[i].y), Vector3.UP)
		_face_triangle(surface, Vector3(0.0, -half, 0.0), Vector3(low[i].x, -half, low[i].y), Vector3(low[j].x, -half, low[j].y), Vector3.DOWN)
	# Side wall, with a radial normal; the rounded outline keeps the corners soft and the taper visible.
	for i in count:
		var j := (i + 1) % count
		var b0 := Vector3(low[i].x, -half, low[i].y)
		var b1 := Vector3(low[j].x, -half, low[j].y)
		var t0 := Vector3(high[i].x, half, high[i].y)
		var t1 := Vector3(high[j].x, half, high[j].y)
		var mid := (b0 + b1 + t0 + t1) * 0.25
		var normal := Vector3(mid.x, 0.0, mid.z).normalized()
		for item in [[b0, normal], [t0, normal], [b1, normal], [b1, normal], [t0, normal], [t1, normal]]:
			surface.set_normal(item[1])
			surface.add_vertex(item[0])
	return surface.commit()


static func _face_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	for p in [a, b, c]:
		surface.set_normal(normal)
		surface.add_vertex(p)


static func _rounded_rect_points(length: float, width: float, radius: float, segments: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	var half_l := length * 0.5
	var half_w := width * 0.5
	var r := minf(radius, minf(half_l, half_w))
	var centres := [Vector2(half_l - r, half_w - r), Vector2(-half_l + r, half_w - r),
		Vector2(-half_l + r, -half_w + r), Vector2(half_l - r, -half_w + r)]
	var starts := [0.0, PI * 0.5, PI, PI * 1.5]
	for corner in centres.size():
		for step in segments + 1:
			var angle: float = starts[corner] + (PI * 0.5) * float(step) / float(segments)
			points.append(centres[corner] + Vector2(cos(angle), sin(angle)) * r)
	return points
