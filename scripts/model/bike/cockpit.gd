class_name BikeCockpit
extends RefCounted

const CockpitR1M := preload("res://scripts/model/bike/parts/cockpit_r1m.gd")

# The steering head and the rider's controls: yokes, stem nut, clip-ons, grips, levers and the lever perch.
# Every builder that adds nodes takes the node it draws into as `host`.

const BAR_END_X := 3.75 # where the bar ends, out from the centre line: about 610 mm between grip centres; the lever tips still reach past the 694-850 mm published overall widths
const BAR_END_Z := -1.90 # and this far behind the steering head, swept back over the tank as clip-ons are
const BAR_RADIUS := 0.10 # 20 mm tube
const GRIP_LENGTH := 1.20 # 120 mm of grip
const GRIP_RADIUS := 0.15 # 30 mm across, the usual grip size
const LEVER_LENGTH := 1.70 # 170 mm lever
const LEVER_PIVOT_ALONG := 0.12 # inboard of the grip's inner end, along the bar
const LEVER_PIVOT_OFFSET := Vector3(0.0, 0.0, 0.26) # far enough ahead that a lever pulled right in still clears the grip


# Every side word in the model is the RIDER's side, and the bike faces +Z, so world -X is the rider's RIGHT and world +X
# the rider's LEFT (BikeChassis.REAR_BRAKE_PEDAL_SIDE is the same rule for the feet). This is the one place the bar-end
# names get their Left/Right tag: it is the inverse of the builder's `side` sign, and every ForkCap / ClipOn / LeverPerch /
# ForkClamp name below is built from it.
static func _rider_tag(side: float) -> String:
	return "Right" if side < 0.0 else "Left"


# shortcut: the Aprilia RSV4's bars still stand where the R1M's old ones did, replace them when an RSV4 reference is measured
const RSV4_BAR_END_X := 3.38
const RSV4_LEVER := 1.25


static func clip_on(host: Node3D, head: Vector3, side: float) -> Array:
	if CockpitR1M.fits(host._running_gear):
		return CockpitR1M.clip_on(host, side)
	var ends := BikeForks.leg(host, side)
	var start := BikeForks.at_height(ends[0], ends[1], head.y + BikeForks.clip_on(host)) # on the fork tube, where the clamp is
	var finish := head + Vector3(side * BAR_END_X, 0.14, BAR_END_Z)
	if host._running_gear.ohlins_fork:
		finish = host.front_axle + Vector3(side * RSV4_BAR_END_X, 5.46, -3.58)
	var dir := (finish - start).normalized()
	return [start, finish, dir, finish - dir * GRIP_LENGTH] # start, end, direction, where the grip begins


# The steering head: top and bottom yokes clamping the fork tubes, the stem nut between them, and the clip-ons those
# yokes carry. Levers and a twisting throttle live here too, because that is where the rider's hands are.
#   head  the steering head the chassis was built around


static func build_cockpit(host: Node3D, head: Vector3, steel: Material, alu: Material, rubber: Material) -> void:
	var cockpit := Node3D.new()
	cockpit.name = "Cockpit"
	host.add_child(cockpit)
	var parts: BikeRunningGear = host._running_gear
	var top_radius := parts.fork_top_radius()
	if CockpitR1M.fits(parts):
		alu = Materials.custom(Color(0.13, 0.13, 0.14), 0.55, 0.5) # its yokes are dark grey
		CockpitR1M.add_yoke(host, cockpit, alu)
	else:
		BikeForks.add_yoke(host, cockpit, "TopYoke", BikeForks.top_yoke(host), 0.16, alu)
	BikeForks.add_yoke(host, cockpit, "BottomYoke", BikeForks.lower_yoke(host), 0.14, alu)
	# The fork clamps: the bosses each tube actually passes through, with pinch bolts on the front face. A yoke slab on
	# its own grips nothing - a real triple clamp has a bored boss per leg with a bolt through the split.
	for item in [["Top", BikeForks.top_yoke(host), 0.30], ["Bottom", BikeForks.lower_yoke(host), 0.26]]:
		for side in [-1.0, 1.0]:
			var tag := _rider_tag(side)
			var ends := BikeForks.leg(host, side)
			var leg_axis := (ends[1] - ends[0]).normalized()
			var clamp_node := Node3D.new()
			clamp_node.name = "ForkClamp%s%s" % [item[0], tag]
			clamp_node.position = BikeForks.at_height(ends[0], ends[1], head.y + item[1])
			clamp_node.quaternion = Quaternion(Vector3.UP, leg_axis) # bored along the leg, not along world up
			cockpit.add_child(clamp_node)
			var bore_radius := top_radius
			var boss := MeshInstance3D.new()
			boss.name = "Boss"
			var boss_mesh := CylinderMesh.new()
			boss_mesh.top_radius = bore_radius + 0.10
			boss_mesh.bottom_radius = bore_radius + 0.10
			boss_mesh.height = item[2]
			boss_mesh.radial_segments = 16
			boss.mesh = boss_mesh
			boss.material_override = alu
			clamp_node.add_child(boss)
			# two pinch bolts through the split, on the front of the clamp, as a real one has
			for bolt_index in 2:
				var bolt := MeshInstance3D.new()
				bolt.name = "PinchBolt%d" % bolt_index
				var bolt_mesh := CylinderMesh.new()
				bolt_mesh.top_radius = 0.045
				bolt_mesh.bottom_radius = 0.045
				bolt_mesh.height = 0.24
				bolt_mesh.radial_segments = 6
				bolt.mesh = bolt_mesh
				bolt.material_override = steel
				bolt.rotation.x = PI * 0.5 # the bolt runs through the clamp face, across the leg
				bolt.position = Vector3(0.0, (0.5 - float(bolt_index)) * item[2] * 0.28, bore_radius + 0.11)
				clamp_node.add_child(bolt)
	if CockpitR1M.fits(parts):
		CockpitR1M.build(host, cockpit, steel)
		return
	# the steering stem nut, sitting proud in the middle of the top yoke
	var stem := MeshInstance3D.new()
	stem.name = "SteeringStemNut"
	var stem_mesh := CylinderMesh.new()
	stem_mesh.top_radius = 0.17
	stem_mesh.bottom_radius = 0.17
	stem_mesh.radial_segments = 6
	stem_mesh.height = 0.10
	stem.mesh = stem_mesh
	stem.material_override = steel
	stem.transform = Transform3D(BikeForks.leg_basis(BikeForks.leg(host, 0.0)), BikeForks.steer_point(host, BikeForks.top_yoke(host) + 0.11))
	cockpit.add_child(stem)
	# one clip-on per fork tube: a clamp round the tube, a bar swept back and in, a grip on the end and a lever perch
	for side in [-1.0, 1.0]:
		var tag := _rider_tag(side)
		var bar := clip_on(host, head, side)
		var ends := BikeForks.leg(host, side)
		var fork_axis := (ends[1] - ends[0]).normalized()
		var cap := MeshInstance3D.new()
		cap.name = "ForkCap" + tag
		var cap_mesh := CylinderMesh.new()
		cap_mesh.top_radius = top_radius + 0.03
		cap_mesh.bottom_radius = top_radius + 0.03
		cap_mesh.height = 0.08
		cap.mesh = cap_mesh
		cap.material_override = steel
		cap.position = ends[1] + fork_axis * 0.05
		cap.quaternion = Quaternion(Vector3.UP, fork_axis)
		cockpit.add_child(cap)
		var clip_clamp := MeshInstance3D.new()
		clip_clamp.name = "ClipOnClamp" + tag
		var clamp_mesh := CylinderMesh.new()
		clamp_mesh.top_radius = top_radius + 0.07
		clamp_mesh.bottom_radius = top_radius + 0.07
		clamp_mesh.height = 0.16
		clip_clamp.mesh = clamp_mesh
		clip_clamp.material_override = steel
		clip_clamp.position = bar[0]
		clip_clamp.quaternion = Quaternion(Vector3.UP, fork_axis)
		cockpit.add_child(clip_clamp)
		var bar_start: Vector3 = bar[0]
		var bar_end: Vector3 = bar[1]
		var bar_dir: Vector3 = bar[2]
		var grip_from: Vector3 = bar[3]
		BikeChassis.add_member(cockpit, "ClipOn" + tag, bar_start, bar_end, BAR_RADIUS, steel)
		var grip_length := GRIP_LENGTH
		# the grip: rubber round the bar, the world -X one (the rider's RIGHT, as a real bike's throttle is) on a tube
		# that twists with the throttle
		if side < 0.0:
			# the grip is held on the bar by an outer node lined up with the bar, and the tube inside it turns: twisting
			# the aligned node itself would throw its alignment away the moment the throttle moved
			var tube := Node3D.new()
			tube.name = "ThrottleGrip"
			tube.position = grip_from
			var up := Vector3.UP
			var x_axis := bar_dir.cross(up).normalized()
			tube.basis = Basis(x_axis, bar_dir, x_axis.cross(bar_dir).normalized())
			cockpit.add_child(tube)
			var twist := Node3D.new()
			twist.name = "ThrottleTube"
			tube.add_child(twist)
			var grip := MeshInstance3D.new()
			grip.name = "Grip"
			var grip_mesh := CylinderMesh.new()
			grip_mesh.top_radius = GRIP_RADIUS
			grip_mesh.bottom_radius = GRIP_RADIUS
			grip_mesh.height = grip_length
			grip.mesh = grip_mesh
			grip.material_override = rubber
			grip.position = Vector3(0.0, grip_length * 0.5, 0.0) # local Y is the bar axis
			twist.add_child(grip)
			# a raised rib, so the twist is readable instead of being an invisible rotation of a smooth cylinder
			var rib := MeshInstance3D.new()
			rib.name = "GripRib"
			var rib_mesh := BoxMesh.new()
			rib_mesh.size = Vector3(0.26, 0.04, 0.07)
			rib.mesh = rib_mesh
			rib.material_override = rubber
			rib.position = Vector3(0.0, grip_length * 0.85, 0.0)
			twist.add_child(rib)
			host._throttle_grip = twist
		else:
			var grip := MeshInstance3D.new()
			grip.name = "Grip"
			var grip_mesh := CylinderMesh.new()
			grip_mesh.top_radius = GRIP_RADIUS
			grip_mesh.bottom_radius = GRIP_RADIUS
			grip_mesh.height = grip_length
			grip.mesh = grip_mesh
			grip.material_override = rubber
			grip.position = (grip_from + bar_end) * 0.5
			grip.quaternion = Quaternion(Vector3.UP, bar_dir)
			cockpit.add_child(grip)
		# The perch and the lever. A lever runs ALONGSIDE the bar, from a pivot about 20 mm forward of the bar out towards
		# the end of the grip, and it swings back towards the bar when it is pulled - that is the movement a rider makes.
		# The front brake lever sits on the master's tall pivot boss when the bike has one; the clutch stays on its perch.
		var lever_along := LEVER_PIVOT_ALONG
		var lever_rise := 0.0
		if side < 0.0:
			lever_along += parts.front_lever_pivot_along
			lever_rise = parts.front_lever_pivot_up
		var pivot_position := grip_from - bar_dir * lever_along + LEVER_PIVOT_OFFSET + Vector3.UP * lever_rise
		var perch := Node3D.new()
		perch.name = "LeverPerch" + tag
		perch.position = pivot_position
		cockpit.add_child(perch)
		# the pivot bolt itself, so the lever visibly hangs off something (the clutch lever's comes with its perch, in control_lines.gd)
		var bolt := MeshInstance3D.new()
		bolt.name = "PivotBolt"
		var bolt_mesh := CylinderMesh.new()
		bolt_mesh.top_radius = 0.05
		bolt_mesh.bottom_radius = 0.05
		bolt_mesh.height = 0.12
		bolt.mesh = bolt_mesh
		bolt.material_override = steel
		bolt.position = perch.position
		if side < 0.0:
			cockpit.add_child(bolt)
		else:
			bolt.free()
		var pivot := Node3D.new()
		pivot.name = ("FrontBrakeLever" if side < 0.0 else "ClutchLever")
		pivot.position = perch.position
		cockpit.add_child(pivot)
		# at rest the blade stands open by the whole swing, so that pulled right in it lies along the bar, not through the grip
		var open_dir := bar_dir.rotated(Vector3.UP, -side * host.LEVER_TRAVEL)
		var base_length: float = RSV4_LEVER if host._running_gear.ohlins_fork else LEVER_LENGTH
		var blade_end: Vector3
		if lever_rise > 0.001:
			# The lever eye reaches down to the top of the master's pivot collar; the blade drops to the grip.
			BikeChassis.add_member(pivot, "LeverEye", Vector3(0.0, parts.front_lever_pivot_post_up - lever_rise, 0.0),
				Vector3.ZERO, 0.045, steel)
			var horizontal := sqrt(maxf(0.0, base_length * base_length - lever_rise * lever_rise))
			blade_end = open_dir * horizontal + Vector3(0.0, -lever_rise, 0.0)
		else:
			blade_end = open_dir * base_length + Vector3(0.0, -0.02, 0.0)
		BikeChassis.add_member(pivot, "Blade", Vector3.ZERO, blade_end, 0.035, steel)
		BikeChassis.add_member(pivot, "Ball", blade_end, blade_end + open_dir * 0.10, 0.06, steel)
		if side < 0.0:
			host._brake_lever = pivot
		else:
			host._clutch_lever = pivot


# A wheel spindle: a shaft through the hub, a nut on one end and the hollow bore showing at both ends. It is drawn at the
# axle height and across the bike, because that is the line the wheel actually turns on.
#   span  half the distance between the fork legs (or swingarm arms) it is clamped in
#   side  +1 puts the nut on the world +X end (the rider's left), -1 on -X (the rider's right)
