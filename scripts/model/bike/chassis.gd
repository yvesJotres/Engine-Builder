class_name BikeChassis
extends RefCounted

# The frame: fork legs, rails, swingarm, shock and the foot controls.
# Every builder that adds nodes takes the node it draws into as `host`.

const SWINGARM_AXLE_OFFSET := 0.18 # where the swingarm arms clamp the rear axle
const FENDER_LIP := 0.30 # how far the front mudguard's sides reach down over the tyre, estimate
# Which foot works the rear brake: the rider's RIGHT, which is world -X (the bike faces +Z). Every road bike is built this
# way regardless of which side the rear DISC sits on, so this is deliberately NOT host._rear_brake_side: a single-sided
# swingarm carries its disc behind the arm, either side, and the pedals must not swap feet when it does. The gear lever is
# the other foot.
const ShiftLinkage := preload("res://scripts/model/bike/gearbox_linkage.gd")
const RearSuspension := preload("res://scripts/model/bike/rear_suspension.gd")
const Frames := preload("res://scripts/model/bike/frames.gd")
const Seat := preload("res://scripts/model/bike/seat.gd")
const REAR_BRAKE_PEDAL_SIDE := -1.0


# body_scene: optional authored seat and tail, origin at the tank outlet. headlight_scene: optional, origin at the headstock.
# Missing scenes fall back to the generated seat and no headlight. host.bodywork, when set, is a whole authored set on the front axle.
static func build_chassis(host: Node3D, rear: Vector3, front: Vector3, crank: Vector3, tank_bottom: Vector3, frame_half_width: float, steel: Material, dark: Material, engine_bounds: AABB, body_scene: PackedScene = null, headlight_scene: PackedScene = null) -> void:
	var chassis := Node3D.new()
	chassis.name = "Chassis"
	host.add_child(chassis)
	host._head = BikeForks.head_position(front, host._running_gear, host._front_tire_radius)
	var head: Vector3 = host._head
	var upper := crank + Vector3(0.0, 2.8, -0.55)
	var pivot := crank + Vector3(0.0, 0.15, -0.45)
	if engine_bounds.has_volume():
		# Keep the side rails outside the engine and route the rear upright behind it.
		frame_half_width = maxf(frame_half_width, maxf(absf(engine_bounds.position.x), absf(engine_bounds.end.x)) + 0.25)
		upper.y = maxf(upper.y, engine_bounds.end.y + 0.25)
		upper.z = minf(upper.z, engine_bounds.position.z - 0.25)
		pivot.z = upper.z
	Drivetrain.swingarm_pivot_z = pivot.z
	# the rails run outside the engine down to a shoulder, then close in to the pivot plates
	var shoulder_y := pivot.y + RearSuspension.SHOULDER_RISE
	var pivot_half := RearSuspension.pivot_half(host._chain_x)
	var seat := {}
	var seat_rear := Vector3.ZERO
	if tank_bottom.is_finite():
		var tank: AABB = host.tank_box if host.tank_box.has_volume() else AABB(tank_bottom + Vector3(-1.2, 0.0, -1.4), Vector3(2.4, 1.4, 3.6))
		if host.bodywork != null: # the subframe goes to the authored seat, which hangs behind the authored tank
			var shell := host.bodywork.get_node("TankShell") as MeshInstance3D
			tank = host.bodywork.transform * (shell.transform * shell.get_aabb())
		seat = Seat.plan(host.seat_id, tank, host.airbox, rear, host._rear_tire_radius)
		seat_rear = Seat.under(seat, 0.7, Seat.bottom(seat, 0.7) + 0.02, 0.0)
		host.seat = seat
	var parts: BikeRunningGear = host._running_gear
	var frame := {}
	if Frames.TYPES.has(parts.frame_style):
		frame = Frames.build(host, chassis, parts.frame_style, parts.frame_color if parts.frame_color.a > 0.0 else Frames.TYPES[parts.frame_style].color,
			pivot, pivot_half, frame_half_width, engine_bounds, tank_bottom, steel)
	var shoulder_half: float = frame.get("shoulder", frame_half_width)
	var frame_material: Material = frame.get("paint", dark)
	for side in [-1, 1]:
		BikeForks.add_leg(host, chassis, side, steel, dark)
		if not frame.is_empty():
			continue
		var frame_head := head + Vector3(side * 0.22, 0.0, 0.0) # into the head tube
		var frame_upper := upper + Vector3(side * frame_half_width, 0.0, 0.0)
		var frame_shoulder := Vector3(side * frame_half_width, shoulder_y, pivot.z)
		BikeChassis.add_member(chassis, "FrameTop%d" % side, frame_head, frame_upper, 0.13, dark, 0.09)
		BikeChassis.add_member(chassis, "FrameDown%d" % side, frame_upper, frame_shoulder, 0.13, dark, 0.11)
		# the swingarm itself is built after the loop, in one piece: see BikeSwingarm.build
		if tank_bottom.is_finite():
			var rail_x: float = side * (host.airbox.end.x + 0.13 if host.airbox.has_volume() else 0.6)
			var tank_rear := tank_bottom + Vector3(rail_x, -0.08, -0.8)
			var tank_front := tank_bottom + Vector3(rail_x, -0.08, 2.25) # level under the whole tank before the strut climbs
			var rail_end := seat_rear + Vector3(side * 0.6, 0.0, 0.0)
			BikeChassis.add_member(chassis, "TankRail%d" % side, tank_rear, tank_front, 0.09, dark)
			BikeChassis.add_member(chassis, "TankMount%d" % side, frame_upper, tank_rear, 0.09, dark)
			BikeChassis.add_member(chassis, "TankFront%d" % side, tank_front, BikeForks.steer_point(host, -0.45) + Vector3(side * 0.18, 0.0, 0.0), 0.09, dark) # low on the head tube, under the tank
			BikeChassis.add_member(chassis, "SeatRail%d" % side, tank_rear, rail_end, 0.08, dark)
			BikeChassis.add_member(chassis, "Subframe%d" % side, frame_shoulder, rail_end, 0.08, dark)
	if host.bodywork != null:
		chassis.add_child(host.bodywork)
		for part: Node in chassis.get_children(): # the rear frame under the authored seat is black
			if part is MeshInstance3D and (str(part.name).begins_with("SeatRail") or str(part.name).begins_with("Subframe")):
				(part as MeshInstance3D).material_override = Materials.black()
	else:
		add_front_fender(chassis, front, host._front_tire_radius, host._front_half, dark)
	# one casting: tapered arms, top ribs, pivot tube, cross-brace, axle blocks, chain slider
	# the drive side (the chain side: the sign of _chain_x, world +X = the rider's left by default) has to clear the
	# chain, then the sprocket, by a wheelbuilder's air gap: the arm is outboard of both
	var drive_half_width: float = 0.12 if host._belt_drive else host._dims.outer_face
	var drive_clear: float = signf(host._chain_x) * (absf(host._chain_x) + drive_half_width + 0.035 + BikeSwingarm.AXLE_W * 0.5)
	RearSuspension.build_plates(chassis, pivot, pivot_half, shoulder_half, parts.pivot_plate_setback, steel, frame_material, frame.get("foot_front", 0.1))
	BikeSwingarm.build(chassis, pivot, rear, host._rear_half, pivot_half, steel, dark,
		drive_clear, host._single_sided_arm, parts.box_section_swingarm, parts.chain_slider_on_drive_side,
		rear.z + host._rear_tire_radius)
	var rear_span: float = maxf(host._rear_axle_span, host._rear_half + 0.3)
	if host._single_sided_arm:
		# The axle is a cantilever: it leaves the one arm and ends at the wheel's open face. The hub nut on that face is drawn
		# with the other axles (BikeAxles), so there are no chassis nuts out past a second arm that does not exist.
		var arm_side: float = signf(drive_clear) if drive_clear != 0.0 else -1.0
		if arm_side < 0.0:
			host._rear_axle_span = maxf(rear_span, absf(BikeSwingarm.block_outer(host._rear_half, drive_clear, arm_side, true)))
		BikeChassis.add_member(chassis, "AxleRear", rear + Vector3(arm_side * rear_span, 0, 0), rear + Vector3(-arm_side * (host._rear_half + 0.02), 0, 0), 0.09, steel)
	else:
		# A pair: the spindle runs through both axle blocks and each nut clamps the OUTBOARD face of its own block, so the
		# hardware follows where the arms ended up instead of sitting at a fixed offset off the tyre and being swallowed by
		# the casting. The two blocks are not symmetric: the chain (the rider's LEFT, world +X, unless the preset mirrors
		# it) pushes the drive-side block further out than the disc pushes the other one.
		var blocks := {}
		var reach := 0.0
		for side in [-1.0, 1.0]:
			var face: float = absf(BikeSwingarm.block_outer(host._rear_half, drive_clear, side, false))
			blocks[str(int(side))] = face
			reach = maxf(reach, face)
		# The exhaust clears the longer of the two blocks, since the spindle
		# projects equally far on both sides. Its nut is added by the router.
		host._rear_axle_span = reach + 0.011
		var shaft_radius := parts.rear_axle_radius if parts.split_spokes else 0.09
		BikeChassis.add_member(chassis, "AxleRear", rear + Vector3(-(reach + 0.11), 0, 0), rear + Vector3(reach + 0.11, 0, 0), shaft_radius, steel)
		for side in [-1.0, 1.0]:
			var nut_at: float = float(blocks[str(int(side))]) + 0.011 # a millimetre off the block face, then 10 mm of nut
			BikeChassis.add_member(chassis, "AxleNut%s" % str(int(side)), rear + Vector3(side * nut_at, 0, 0), rear + Vector3(side * (nut_at + 0.10), 0, 0), 0.14, steel)
	# the frame's head tube between the yokes, and the stem that turns in it
	BikeChassis.add_member(chassis, "SteeringStem", BikeForks.steer_point(host, BikeForks.LOWER_YOKE), BikeForks.steer_point(host, BikeForks.TOP_YOKE), 0.13, steel)
	BikeChassis.add_member(chassis, "HeadTube", BikeForks.steer_point(host, BikeForks.LOWER_YOKE + 0.19), BikeForks.steer_point(host, BikeForks.TOP_YOKE - 0.16), 0.24, frame_material)
	var bar := BikeForks.steer_point(host, 0.62)
	BikeChassis.add_member(chassis, "Handlebar", bar - Vector3(1.3, 0.0, 0.0), bar + Vector3(1.3, 0.0, 0.0), 0.055, steel)
	if headlight_scene != null:
		var headlight := headlight_scene.instantiate() as Node3D
		headlight.name = "AuthoredHeadlight"
		headlight.position = head
		chassis.add_child(headlight)
	if tank_bottom.is_finite() and body_scene != null:
		var body := body_scene.instantiate() as Node3D
		body.name = "AuthoredBody"
		body.position = tank_bottom
		chassis.add_child(body)
	elif tank_bottom.is_finite() and host.bodywork == null:
		Seat.build(chassis, seat, rear, host._rear_tire_radius, dark, host.tank_paint if host.tank_paint != null else dark)
	if tank_bottom.is_finite():
		var spring := StandardMaterial3D.new()
		spring.albedo_color = parts.spring_color
		spring.metallic = 0.4
		spring.roughness = 0.45
		var frame_z := func(y: float) -> float:
			return lerpf(pivot.z, upper.z, clampf(inverse_lerp(shoulder_y, upper.y, y), 0.0, 1.0))
		var mount_half := frame_half_width
		if not frame.is_empty():
			frame_z = frame.z
			mount_half = frame.half
		RearSuspension.build(chassis, parts.rear_suspension, pivot, rear, pivot_half, mount_half, frame_z,
			host._rear_half, drive_clear, host._single_sided_arm, steel, dark, spring, rear.z + host._rear_tire_radius)


static func add_front_fender(parent: Node3D, axle: Vector3, tire_radius: float, half_width: float, material: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radius := tire_radius + 0.12
	var width := half_width + 0.12
	for i in 16:
		var a := lerpf(-0.85, 0.85, float(i) / 16.0)
		var b := lerpf(-0.85, 0.85, float(i + 1) / 16.0)
		var left_a := axle + Vector3(-width, radius * cos(a), radius * sin(a))
		var right_a := axle + Vector3(width, radius * cos(a), radius * sin(a))
		var left_b := axle + Vector3(-width, radius * cos(b), radius * sin(b))
		var right_b := axle + Vector3(width, radius * cos(b), radius * sin(b))
		for point in [left_a, right_a, left_b, right_a, right_b, left_b]:
			surface.add_vertex(point)
	# the sides turn down over the tyre's shoulders, inboard of the fork legs
	surface.set_smooth_group(1)
	var lip := radius - FENDER_LIP
	for x: float in [-width, width]:
		for i in 16:
			var a := lerpf(-0.85, 0.85, float(i) / 16.0)
			var b := lerpf(-0.85, 0.85, float(i + 1) / 16.0)
			var top_a := axle + Vector3(x, radius * cos(a), radius * sin(a))
			var top_b := axle + Vector3(x, radius * cos(b), radius * sin(b))
			var low_a := axle + Vector3(x, lip * cos(a), lip * sin(a))
			var low_b := axle + Vector3(x, lip * cos(b), lip * sin(b))
			for point: Vector3 in ([top_a, top_b, low_a, low_a, top_b, low_b] if x > 0.0 else [top_a, low_a, top_b, low_a, low_b, top_b]):
				surface.add_vertex(point)
	surface.generate_normals()
	var fender := MeshInstance3D.new()
	fender.name = "FrontFender"
	fender.mesh = surface.commit()
	fender.material_override = material
	if material is BaseMaterial3D: # a sheet, seen from above and from under the arch
		fender.material_override = material.duplicate()
		fender.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	parent.add_child(fender)


# radius is at start; radius_end, when given, tapers the tube to that radius at end.
static func add_member(parent: Node3D, member_name: String, start: Vector3, end: Vector3, radius: float, material: Material, radius_end: float = -1.0) -> void:
	var member := MeshInstance3D.new()
	member.name = member_name
	var mesh := CylinderMesh.new()
	# the cylinder's top is at end (the quaternion below turns +Y toward end), its bottom at start
	mesh.bottom_radius = radius
	mesh.top_radius = radius if radius_end < 0.0 else radius_end
	mesh.height = start.distance_to(end)
	mesh.radial_segments = 16
	member.mesh = mesh
	member.material_override = material
	member.position = (start + end) * 0.5
	member.quaternion = Quaternion(Vector3.UP, (end - start).normalized())
	parent.add_child(member)


# crank_deg: 0..720 crank angle. wheel_rpm: from the vehicle speed, so the wheel matches the road.
# The chain moves at the rear sprocket's pitch speed, so its links travel with the wheel.
# brake, throttle and clutch are the rider's inputs, 0..1: they move the pedal, the levers and the twist grip.


static func build_foot_controls(host: Node3D, countershaft: Vector3, half_width: float, steel: Material, rubber: Material) -> void:
	var controls := Node3D.new()
	controls.name = "FootControls"
	host.add_child(controls)
	for side in [-1, 1]:
		var mount := countershaft + Vector3(side * (half_width + 0.06), 0.0, -0.7)
		var peg_base := mount + Vector3(side * 0.14, -0.38, -0.25)
		var peg_end := peg_base + Vector3(side * 0.85, 0.0, 0.0)
		var plate_x: float = side * (RearSuspension.pivot_half(host._chain_x) - 0.05)
		var upper_mount := mount + Vector3(0.0, 0.45, -0.1)
		# hanger bosses off the pivot plate, passing between the chain's two runs
		BikeChassis.add_member(controls, "RearsetBoss%d" % side, Vector3(plate_x, mount.y, mount.z), mount, 0.06, steel)
		BikeChassis.add_member(controls, "RearsetBossUpper%d" % side, Vector3(plate_x, upper_mount.y, upper_mount.z), upper_mount, 0.035, steel)
		BikeChassis.add_member(controls, "RearsetUpper%d" % side, mount, peg_base, 0.07, steel)
		BikeChassis.add_member(controls, "RearsetBrace%d" % side, upper_mount, peg_base, 0.06, steel)
		BikeChassis.add_member(controls, "Footpeg%d" % side, peg_base, peg_end, 0.11, rubber)
		BikeChassis.add_member(controls, "PegEnd%d" % side, peg_end, peg_end + Vector3(side * 0.06, 0, 0), 0.12, steel)
		var pedal := Node3D.new()
		var is_brake: bool = side == int(REAR_BRAKE_PEDAL_SIDE) # rider's right foot, whatever side the disc is on
		pedal.name = "RearBrakePedal" if is_brake else "ShiftPedal"
		pedal.position = peg_base + Vector3(side * 0.2, -0.08, 0.0)
		controls.add_child(pedal)
		BikeChassis.add_member(pedal, "Lever", Vector3.ZERO, Vector3(0, -0.04, 0.92), 0.055, steel)
		BikeChassis.add_member(pedal, "ToePad", Vector3(0, -0.04, 0.92), Vector3(side * 0.3, -0.04, 0.92), 0.09, rubber)
		BikeChassis.add_member(pedal, "Pivot", Vector3(-0.08, 0, 0), Vector3(0.08, 0, 0), 0.10, steel)
		if is_brake:
			host._brake_pedal = pedal
		else:
			host._shift_pedal = pedal
			var arm := Vector3(-side * ShiftLinkage.PEDAL_ARM_INSET, 0.0, 0.0)
			BikeChassis.add_member(pedal, "ShiftPedalArm", arm, arm + Vector3(0.0, -ShiftLinkage.ARM, 0.0), 0.022, steel)


# A disc with its axis along X at x_offset, plus a marker on its face so spin is visible.
