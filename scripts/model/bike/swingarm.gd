class_name BikeSwingarm
extends RefCounted

# The rear swingarm, modelled as a cast arm rather than a stick from the frame rail to the axle.
#
# A real arm does four things this has to reflect:
#   1. it hangs from a pivot boss inside the frame, narrower than the tyre, so it starts INBOARD of the wheel;
#   2. it holds that inboard line past the rearset, then splays outward, clearing the tyre before it reaches the tyre's
#      front edge;
#   3. from the elbow it runs straight to the axle along the chain line, tapering as the bending load falls away;
#   4. the two arms are tied by a torsion box behind the shock, and end in an axle block with a chain adjuster.
#
# The section is swept along a four-point path (pivot -> knee -> elbow -> axle), so the arm bends where a real one does, and
# each ring is tapered: deep at the pivot, shallow at the axle. Scene units, 1 unit = 100 mm; proportions are ESTIMATE.
#
# The arms are added straight to `host` (the Chassis node) under the names Swingarm-1 / Swingarm1: tests and
# tools/diagnostics/render_swingarm.gd address them at those paths.

const MeshFinish := preload("res://scripts/model/parts/mesh_finish.gd")
const PIVOT_W := 0.30 # section across the bike at the pivot
const PIVOT_H := 0.46 # and its depth: a cast arm is deepest where it meets the frame
const ELBOW_W := 0.26
const ELBOW_H := 0.34
const AXLE_W := 0.24
const AXLE_H := 0.26
const ELBOW_AT := 0.27 # where along the arm it stops splaying out and runs straight
const AXLE_SETBACK := 0.18 # the arm's centreline sits this far outboard of the tyre's half width
const BRACE_AT := 0.42
const BRACE_H := 0.24
const BRACE_W := 0.18
const SLIDER_AT := 0.62 # how far along the arm the chain slider is bolted (0 = pivot, 1 = axle): under the chain's upper
# run, on the straight leg behind where the subframe rail crosses over the casting
# The rearset sits on the outside of the frame rail, and its brace drops from there down to the peg. A pair arm's blade
# runs INBOARD of that brace, so the blade holds its inboard line until it is past the rearset (about a metre behind the
# pivot on the bikes in the preset library) and only then splays out to the axle. ESTIMATE: the fraction, not the rule.
const KNEE_AT := 0.15
# Section scale on the station sizes above (x: width across the bike, y: depth). ESTIMATE: no source gives a section.
# Sourced: a single-sided arm has to be much stiffer and more heavily built than either arm of a pair (Wikipedia, Swingarm).
const PAIR_ARM_SCALE := Vector2(1.35, 1.3)
const SINGLE_ARM_SCALE := Vector2(2.0, 1.55)
const HOUSING_THICK := 1.04 # the axle block's width across the bike, as a share of the axle-end section width
const PIVOT_CAP := 1.25 # the pivot station is not scaled by the whole arm scale: it has to fit through the frame
const FRAME_RAIL_R := 0.13 # the pivot plate's thickness (RearSuspension.PLATE_T): the arm's front fits inside the two
# How far outboard of the tyre's half width the rear disc's outboard face sits. The rear disc is on the rider's RIGHT
# (world -X; Drivetrain._rear_brake_side), its plane at rear_half + 0.06 (Drivetrain.build), and the rotor is
# BikeMeshes.ROTOR_THICKNESS (5 mm) thick, plus a 5 mm air gap - a running disc wobbles and the casting must not rub it.
# The axle block has to start outside that or the casting swallows the disc.
const DISC_REACH := 0.06 + 0.025 + 0.050
# Banana arm: the centreline arcs away from the straight pivot-to-axle line instead of running as two straight legs.
# ESTIMATE: no page found states the direction or the size. BOW_Y is in scene units (1 = 100 mm); positive bows up in the
# middle. Flip the sign if a reference photo shows it bowing down.
const BOW_Y := 0.35 # 45 mm lifts the Panigale arm into the subframe rail by 1 mm (swingarm_clearance_test); 35 mm clears it
const BANANA_STEPS := 9
const CHAMFER := 0.2 # the corners cut off a cast section, as a share of its smaller side
# How much deeper than the plain casting the middle of an arm is. ESTIMATE, by eye off photos (docs/frame_references.md).
const BRACED_DEPTH := 2.2
const BRACED_ENDS := Vector2(1.5, 1.35) # and at the pivot (x) and axle (y) ends. Both by overlaying a side photo (docs/frame_references.md).
const SINGLE_DEPTH := 1.8
const HUB_R := 0.65 # the single arm's round eccentric hub carrier, much wider than the arm's end. ESTIMATE, same photos.
# The sport arm's upper brace, a solid wall cast with the beam: [how far along the arm, how far its top stands above the
# beam's top, the window's lower and upper edge as shares of the wall's height (equal = closed)]. ESTIMATE, side photos.
const WALL := [[0.08, -0.04, 0.0, 0.0], [0.20, 0.60, 0.0, 0.0], [0.34, 1.05, 0.0, 0.0], [0.48, 0.92, 0.0, 0.0],
	[0.58, 0.78, 0.15, 0.15], [0.68, 0.58, 0.15, 0.68], [0.80, 0.30, 0.25, 0.25], [0.90, -0.04, 0.0, 0.0]]
const WALL_W := 0.6 # as a share of the beam's width
# The single arm's hump ahead of the wheel, same columns as WALL. ESTIMATE, side photo overlays of a Panigale V4 and an H2R.
const HUMP := [[0.10, -0.04, 0.0, 0.0], [0.24, 0.70, 0.0, 0.0], [0.38, 1.25, 0.0, 0.0], [0.58, 1.22, 0.0, 0.0],
	[0.72, 0.80, 0.0, 0.0], [0.84, -0.04, 0.0, 0.0]]
# The Yamaha R1's cast arm in side view, traced off the left-side photo of the 2015 R1M (docs/frame_references.md). Everything is a
# share of the pivot-to-axle distance: [along that line, bottom edge, opening's lower edge, its upper edge, top edge], heights
# square to the line. An opening whose edges meet is closed. The first opening lets the chain through, the second lightens the arm.
# The front's lower edge is hidden behind the rearset in the photo: ESTIMATE.
const TRACE := [[-0.045, -0.030, 0.0, 0.0, 0.040], [0.0, -0.048, 0.0, 0.0, 0.070], [0.055, -0.050, 0.0, 0.0, 0.112], [0.11, -0.048, 0.0, 0.0, 0.155],
	[0.18, -0.046, 0.052, 0.052, 0.212], [0.235, -0.044, 0.062, 0.128, 0.247], [0.31, -0.040, 0.075, 0.172, 0.281], [0.40, -0.030, 0.086, 0.214, 0.309],
	[0.443, -0.026, 0.093, 0.224, 0.309], [0.485, -0.032, 0.102, 0.175, 0.304], [0.531, -0.041, 0.117, 0.117, 0.296], [0.575, -0.046, 0.12, 0.12, 0.280],
	[0.62, -0.050, 0.131, 0.131, 0.262], [0.65, -0.053, 0.105, 0.145, 0.249], [0.695, -0.058, 0.066, 0.151, 0.231], [0.74, -0.063, 0.065, 0.135, 0.216],
	[0.785, -0.067, 0.070, 0.112, 0.193], [0.815, -0.069, 0.092, 0.092, 0.178], [0.90, -0.072, 0.0, 0.0, 0.153], [1.0, -0.062, 0.0, 0.0, 0.115], [1.05, -0.040, 0.0, 0.0, 0.080]]
const TRACE_CROSS := Vector2(0.18, 0.54) # the arm steps from inside the chain to outside it over this stretch, all of it open
const TRACE_WALL := 0.22 # the walls' thickness there. ESTIMATE
const TRACE_BRIDGE := Vector2(0.335, 0.42) # the cast bridge over the top, ahead of the tyre. ESTIMATE, by eye off a loose R1 arm
const FORK_TO := 0.36 # how far back the single arm's front reaches across to the far pivot lug
const BRIDGE_L := 0.6 # the cast bridge between the blades, front to back


static func arm_scale_of(single_sided: bool) -> Vector2:
	return SINGLE_ARM_SCALE if single_sided else PAIR_ARM_SCALE


static func housing_half_thick(single_sided: bool) -> float:
	# half the axle block's width across the bike: everything placed off the block's face uses this
	return AXLE_W * HOUSING_THICK * arm_scale_of(single_sided).x * 0.5


# Where the arm's centreline sits at the axle, signed by `side` (world +X = the rider's left). Three things push it out:
# the tyre's half width (AXLE_SETBACK clears the tyre), the rear disc (DISC_REACH clears the casting from the disc), and
# on the chain side `clear_x` - the centreline a standard section needs to miss the chain and sprocket. A thicker casting
# grows outward, never into the tyre, so the last two terms carry half the extra width.
static func axle_centre(rear_half: float, clear_x: float, side: float, single_sided: bool) -> float:
	var scale := arm_scale_of(single_sided)
	var out: float = rear_half + AXLE_SETBACK + AXLE_W * 0.5 * (scale.x - 1.0)
	out = maxf(out, rear_half + DISC_REACH + housing_half_thick(single_sided))
	if side * clear_x > 0.0:
		out = maxf(out, absf(clear_x) + AXLE_W * 0.5 * (scale.x - 1.0))
	return side * out


# The outboard face of that side's axle block, signed: the spindle nut clamps here, so the axle has to reach past it.
static func block_outer(rear_half: float, clear_x: float, side: float, single_sided: bool) -> float:
	var centre := axle_centre(rear_half, clear_x, side, single_sided)
	return centre + signf(centre) * housing_half_thick(single_sided)


# `frame_half_width` is the frame's outer half width AT THE PIVOT; `tyre_front` is the rear tyre's forward-most z.
static func build(host: Node3D, pivot: Vector3, rear: Vector3, rear_half: float, frame_half_width: float,
		steel: Material, dark: Material, clear_x := 0.0, single_sided := false, box_section := false,
		slider_on_drive_side := false, tyre_front := -INF, braced := false, windowed_half := 0.0,
		gull := false, paint: Material = null) -> void:
	# `clear_x` is how far out the drive-side arm has to sit so that it passes *outside* the chain and the rear sprocket,
	# which is how a real swingarm is laid out: the chain runs in the gap between the arm and the wheel, not through the arm.
	# `single_sided`: one arm only, on the chain side (the sign of clear_x, so world +X = the rider's left by default).
	# The other side of the wheel is an open hub.
	var arm_side: float = signf(clear_x) if clear_x != 0.0 else -1.0
	var arm_scale := arm_scale_of(single_sided)
	var body: Material = paint if paint != null else dark
	# CBR250RR: the right (non-drive) arm is the gull arm; the left arm is straight. `gull_side` is world -X.
	var gull_side := -1.0
	# a single arm is slimmer across at the very front, to pass outboard of a V engine's rear header
	var pivot_w := PIVOT_W if single_sided else PIVOT_W * minf(arm_scale.x, PIVOT_CAP)
	# The front of the arm fits between the two pivot plates. A single-sided arm does too: its wide front grips the pivot
	# on both sides (the yoke below) and only the blade behind it is one-sided.
	# `windowed_half`: over 0 the arm has a window for the chain and this is its front's outer half width, inside the chain;
	# the frame's legs then stand outside the chain, so `frame_half_width` is wider than the arm.
	var pivot_at: float = (windowed_half if windowed_half > 0.0 else frame_half_width) - FRAME_RAIL_R - pivot_w * 0.5
	var slider_side := arm_side if single_sided or slider_on_drive_side else -1.0
	var paths := {} # each arm's swept centreline and sections, so the bolt-on parts can be placed off the casting itself
	# a wide tyre reaches further forward: the blades have to be past its width before it starts
	var tyre_at := inverse_lerp(pivot.z, rear.z, tyre_front) if is_finite(tyre_front) else 1.0
	var elbow_at := clampf(tyre_at - 0.04, 0.2, ELBOW_AT)
	var knee_at := minf(KNEE_AT, elbow_at * 0.55)
	for side in ([arm_side] if single_sided else [-1.0, 1.0]):
		var tag := str(int(side))
		var start := Vector3(side * pivot_at, pivot.y, pivot.z)
		var axle_x: float = axle_centre(rear_half, clear_x, side, single_sided)
		# the knee: the blade keeps its inboard line until it is past the plates and rearset, then splays out to the axle
		var knee := Vector3(start.x, pivot.y - 0.03, lerpf(pivot.z, rear.z, knee_at))
		var elbow := Vector3(axle_x, pivot.y - 0.06, lerpf(pivot.z, rear.z, elbow_at))
		var end := Vector3(axle_x, rear.y, rear.z)

		var arm := MeshInstance3D.new()
		arm.name = "Swingarm%s" % tag
		var depth := SINGLE_DEPTH if single_sided else (BRACED_DEPTH if braced else 1.0)
		var bow: float = BOW_Y if (not gull or side == gull_side) else 0.0
		var stations := _arm_stations(start, knee, elbow, end, Vector2(knee_at, elbow_at), pivot_w, arm_scale, box_section, depth, bow)
		if braced:
			for i in [0, BANANA_STEPS - 1]:
				(stations[1] as Array)[i] *= Vector2(1.0, BRACED_ENDS.x if i == 0 else BRACED_ENDS.y)
		if windowed_half > 0.0:
			stations = _traced_arm(arm, start, end, pivot_w, side == arm_side)
		else:
			arm.mesh = _swept_arm(stations[0], stations[1])
		arm.material_override = body
		arm.set_meta("path", stations[0]) # the linkage finds the casting by this
		host.add_child(arm)
		paths[tag] = stations
		if braced:
			_upper_brace(host, tag, stations, dark, WALL)
		if single_sided:
			_upper_brace(host, tag, stations, dark, HUMP)
			_fork_web(host, stations, pivot_at, dark)

		# the pivot boss: the arm is a casting round a bearing, not a cut-off box
		var boss := MeshInstance3D.new()
		boss.name = "SwingarmBoss%s" % tag
		var boss_mesh := CylinderMesh.new()
		boss_mesh.top_radius = PIVOT_H * 0.42 * minf(arm_scale.y, PIVOT_CAP)
		boss_mesh.bottom_radius = PIVOT_H * 0.42 * minf(arm_scale.y, PIVOT_CAP)
		boss_mesh.height = pivot_w
		boss_mesh.radial_segments = 20
		boss.mesh = boss_mesh
		boss.position = start
		boss.rotation.z = PI * 0.5
		boss.material_override = body
		host.add_child(boss)

		# rounded axle end: a real arm closes round the spindle housing
		var housing := MeshInstance3D.new()
		housing.name = "AxleHousing%s" % tag
		var housing_mesh := CylinderMesh.new()
		housing_mesh.top_radius = HUB_R if single_sided else AXLE_H * 0.56 * arm_scale.y
		housing_mesh.bottom_radius = housing_mesh.top_radius
		housing_mesh.height = AXLE_W * HOUSING_THICK * arm_scale.x
		housing_mesh.radial_segments = 20
		housing.mesh = housing_mesh
		housing.position = end
		housing.rotation.z = PI * 0.5
		housing.material_override = steel
		host.add_child(housing)
		if single_sided: # the eccentric's centre, standing proud of the carrier that clamps it
			BikeChassis.add_member(host, "AxleHousingCore%s" % tag, end - Vector3(housing_mesh.height * 0.5 + 0.03, 0.0, 0.0),
				end + Vector3(housing_mesh.height * 0.5 + 0.03, 0.0, 0.0), HUB_R * 0.55, dark)

		var plate := MeshInstance3D.new()
		plate.name = "AxlePlate%s" % tag
		var plate_mesh := BoxMesh.new()
		plate_mesh.size = Vector3(AXLE_W * 0.96 * arm_scale.x, AXLE_H * 1.35 * arm_scale.y, 0.36)
		plate.mesh = plate_mesh
		plate.position = end + Vector3(0.0, -0.02, -0.10)
		plate.material_override = steel
		host.add_child(plate)

		var adjuster := MeshInstance3D.new()
		adjuster.name = "AxleAdjuster%s" % tag
		var adjuster_mesh := BoxMesh.new()
		adjuster_mesh.size = Vector3(AXLE_W * 0.5, AXLE_H * 0.3, 0.34)
		adjuster.mesh = adjuster_mesh
		adjuster.position = end + Vector3(0.0, AXLE_H * 0.52, -0.26)
		adjuster.material_override = steel
		host.add_child(adjuster)

	# Place the chain slider on the measured arm surface. Stock profiles use the
	# chain side, and the generic chassis keeps its original mounting position.
	var slider := MeshInstance3D.new()
	slider.name = "ChainSlider"
	var slider_mesh := BoxMesh.new()
	slider_mesh.size = Vector3(0.14, 0.09, 0.70)
	slider.mesh = slider_mesh
	var slider_leg: Array = paths[str(int(slider_side))]
	var slider_i := clampi(int(round(SLIDER_AT * float(BANANA_STEPS - 1))), 0, BANANA_STEPS - 1)
	slider.position = (slider_leg[0][slider_i] as Vector3) + Vector3(0.0, (slider_leg[1][slider_i] as Vector2).y * 0.5 + 0.045, 0.0)
	slider.material_override = steel
	host.add_child(slider)
	if windowed_half > 0.0:
		_chain_shelf(slider, host.get_node("Swingarm%d" % int(arm_side)).get_meta("trace"), clear_x)
		_top_bridge(host, dark)

	# the arm's front cross tube, filling the gap between the plates, and the bolt that goes through all of it
	BikeChassis.add_member(host, "SwingarmYoke", pivot - Vector3(frame_half_width - FRAME_RAIL_R, 0, 0),
		pivot + Vector3(frame_half_width - FRAME_RAIL_R, 0, 0), 0.2, body)
	if windowed_half > 0.0: # the collars that hold the arm central between the legs, inside the chain's loop
		for side in [-1.0, 1.0]:
			BikeChassis.add_member(host, "PivotCollar%d" % int(side), pivot + Vector3(side * (pivot_at + pivot_w * 0.5), 0, 0),
				pivot + Vector3(side * (frame_half_width - BikeChassis.RearSuspension.LEG_T), 0, 0), 0.16, steel)
	for side in [-1.0, 1.0]:
		BikeChassis.add_member(host, "PivotNut%d" % int(side), pivot + Vector3(side * frame_half_width, 0, 0),
			pivot + Vector3(side * (frame_half_width + 0.07), 0, 0), 0.14, steel)
	var pivot_tube := MeshInstance3D.new()
	pivot_tube.name = "SwingarmPivot"
	var tube_mesh := CylinderMesh.new()
	tube_mesh.top_radius = 0.085
	tube_mesh.bottom_radius = 0.085
	tube_mesh.height = (frame_half_width + 0.04) * 2.0
	tube_mesh.radial_segments = 18
	pivot_tube.mesh = tube_mesh
	pivot_tube.position = pivot
	pivot_tube.rotation.z = PI * 0.5
	pivot_tube.material_override = steel
	host.add_child(pivot_tube)

	if box_section:
		_front_gusset(host, paths, brace_z(pivot, rear, tyre_front), dark)
	if single_sided:
		return # one cast arm carries the wheel: there is no second arm to tie it to, so no torsion box across the bike
	# the torsion box behind the shock: a box section, not a rod, because that is what resists the twist. It has to reach
	# into both blades to tie them, so its span comes off the arms' own centreline at that station.
	var box_z := brace_z(pivot, rear, tyre_front)
	var at := clampf(inverse_lerp(pivot.z, rear.z, box_z), 0.0, 1.0) * float(BANANA_STEPS - 1)
	var i0 := clampi(int(at), 0, BANANA_STEPS - 2)
	var brace := MeshInstance3D.new()
	brace.name = "SwingarmBrace"
	var brace_mesh := BoxMesh.new()
	var box_reach := 0.0
	var y_lo := INF
	var y_hi := -INF
	for tag in paths:
		var blade: Vector3 = (paths[tag][0][i0] as Vector3).lerp(paths[tag][0][i0 + 1], at - i0)
		box_reach = maxf(box_reach, absf(blade.x))
		y_lo = minf(y_lo, blade.y)
		y_hi = maxf(y_hi, blade.y)
	var centre_y := (y_lo + y_hi) * 0.5
	var length := BRACE_W if box_section else BRIDGE_L
	# The left arm is straight and the right one gull-shaped on the CBR250RR, so the bridge deepens to reach both.
	brace_mesh.size = Vector3(box_reach * 2.0, maxf(BRACE_H, (y_hi - y_lo) + BRACE_H * 0.6), length)
	brace.mesh = brace_mesh
	# brace_z() only leaves BRACE_W of room behind, so the longer bridge grows forwards
	brace.position = Vector3(0.0, centre_y - ELBOW_H * 0.1, box_z + (length - BRACE_W) * 0.5)
	brace.material_override = body
	host.add_child(brace)
	if windowed_half > 0.0: # the walls run at an angle here: end the box on each one's centre line instead of square
		var rings := []
		for side: float in [-1.0, 1.0]:
			var ring_at := []
			for corner: Array in [[1, 0.5], [1, -0.5], [-1, -0.5], [-1, 0.5]]:
				var z: float = brace.position.z + corner[1] * length
				var wall: Vector3 = _on_arm(paths[str(int(side))], inverse_lerp(paths[str(int(side))][0][0].z, paths[str(int(side))][0][-1].z, z))[0]
				ring_at.append(Vector3(wall.x, corner[0] * BRACE_H * 0.5, corner[1] * length))
			rings.append(ring_at)
		add_loft(null, "", [rings], null, brace)


# The R1's arm: TRACE laid on the line from pivot to axle. `window` opens it for the chain. Returns [path, sections] like
# _arm_stations, with the path down the lower beam, where the cross piece and the linkage bolt on.
static func _traced_arm(arm: MeshInstance3D, start: Vector3, end: Vector3, pivot_w: float, window: bool) -> Array:
	var along := Vector3(0.0, end.y - start.y, end.z - start.z)
	var up := Vector3(0.0, -along.z, along.y) # as long as the arm, square to it
	var rows := []
	for i in TRACE.size() - 1:
		for k in 4 + (1 if i == TRACE.size() - 2 else 0):
			var row := []
			for j in 5:
				var before: float = TRACE[maxi(i - 1, 0)][j]
				var after: float = TRACE[mini(i + 2, TRACE.size() - 1)][j]
				row.append(cubic_interpolate(TRACE[i][j], TRACE[i + 1][j], before, after, k / 4.0) if j == 1 or j == 4 else lerpf(TRACE[i][j], TRACE[i + 1][j], k / 4.0))
			rows.append(row)
	var at := func(s: float, v: float) -> Vector3:
		var x := lerpf(start.x, end.x, smoothstep(TRACE_CROSS.x, TRACE_CROSS.y, s))
		return Vector3(x, start.y, start.z) + along * s + up * v
	var half := func(s: float) -> float:
		var front := lerpf(pivot_w, TRACE_WALL, smoothstep(0.08, 0.2, s))
		return lerpf(front, AXLE_W * PAIR_ARM_SCALE.x, smoothstep(0.5, 0.62, s)) * 0.5
	var lofts := []
	var open := false
	for i in rows.size():
		var row: Array = rows[i]
		var s: float = row[0]
		var h: float = half.call(s)
		var gap: float = (row[3] - row[2]) * along.length()
		var is_open: bool = gap > 0.001 and (window or s > 0.55)
		var next_open: bool = i + 1 < rows.size() and (rows[i + 1][3] - rows[i + 1][2]) * along.length() > 0.001 and (window or rows[i + 1][0] > 0.55)
		var whole := ring(at.call(s, row[4]), at.call(s, row[1]), h, 0.07, 0.07)
		if is_open or next_open or open:
			var cut := minf(0.05, gap * 0.4)
			var upper := ring(at.call(s, row[4]), at.call(s, row[3]), h, 0.07, cut)
			var lower := ring(at.call(s, row[2]), at.call(s, row[1]), h, cut, 0.07)
			if not is_open: # the opening's pointed end: the casting is whole on one side of it
				if open:
					lofts[-2].append(upper)
					lofts[-1].append(lower)
					lofts.append([whole])
				elif lofts.is_empty():
					lofts.append([whole])
				else:
					lofts[-1].append(whole)
				if next_open:
					lofts.append([upper])
					lofts.append([lower])
			else:
				lofts[-2].append(upper)
				lofts[-1].append(lower)
			open = is_open or next_open
		else:
			if lofts.is_empty():
				lofts.append([])
			lofts[-1].append(whole)
	add_loft(null, "", lofts, null, arm)
	var trace := []
	for row: Array in rows:
		trace.append([at.call(row[0], row[1]), at.call(row[0], row[2]), at.call(row[0], row[3]), at.call(row[0], row[4]), half.call(row[0]), row[0]])
	arm.set_meta("trace", trace)
	var path := []
	var sections := []
	for i in BANANA_STEPS:
		var s := i / float(BANANA_STEPS - 1)
		path.append(at.call(s, 0.03 * sin(PI * s)))
		sections.append(Vector2(half.call(s) * 2.0, PIVOT_H))
	return [path, sections]


# The chain slider on a windowed arm: a rubber shelf on the arm's outer face, just under the chain's upper run.
static func _chain_shelf(slider: MeshInstance3D, trace: Array, clear_x: float) -> void:
	var side := signf(clear_x)
	var outer := absf(clear_x) - AXLE_W * 0.5 - 0.035
	var level := INF
	for row: Array in trace:
		if row[5] >= TRACE_CROSS.x - 0.001:
			level = row[1].y
			break
	var rings := []
	for row: Array in trace:
		if row[5] < 0.03 or row[5] > TRACE_CROSS.y - 0.06:
			continue
		var top: Vector3 = row[1]
		if row[5] < TRACE_CROSS.x: # level, ahead of the opening
			top = Vector3(row[0].x, level, row[0].z)
		var inner: float = minf(absf(top.x) + row[4] - 0.03, outer - 0.2)
		var centre := Vector3(side * (inner + outer) * 0.5, top.y, top.z)
		rings.append(ring(centre, centre - Vector3(0, 0.08, 0), (outer - inner) * 0.5, 0.02, 0.02))
	slider.position = Vector3.ZERO
	add_loft(null, "", [rings], null, slider)


# The bridge cast across the top of the arms, behind the shock and ahead of the tyre.
static func _top_bridge(host: Node3D, material: Material) -> void:
	var left: Array = host.get_node("Swingarm1").get_meta("trace")
	var right: Array = host.get_node("Swingarm-1").get_meta("trace")
	var ends := []
	for trace: Array in [right, left]:
		var span := trace.filter(func(row: Array) -> bool: return row[5] >= TRACE_BRIDGE.x and row[5] <= TRACE_BRIDGE.y)
		ends.append([(span[0][3] as Vector3) - Vector3(0, 0.05, 0), (span[-1][3] as Vector3) - Vector3(0, 0.05, 0)])
	var rings := []
	for i in 7:
		var front: Vector3 = (ends[0][0] as Vector3).lerp(ends[1][0], i / 6.0)
		var back: Vector3 = (ends[0][1] as Vector3).lerp(ends[1][1], i / 6.0)
		var down := Vector3(0, -0.3, 0)
		rings.append([front, back, back + down, front + down])
	add_loft(host, "SwingarmBridge", [rings], material)


# An eight-cornered ring round a section from `top` to `bottom`, `half` wide either way in x, with its own corner cut at each end.
static func ring(top: Vector3, bottom: Vector3, half: float, cut_top: float, cut_bottom: float) -> Array:
	var down := (bottom - top).normalized()
	var room := top.distance_to(bottom) * 0.45
	var a := down * minf(cut_top, room)
	var b := down * minf(cut_bottom, room)
	var x := Vector3(half, 0, 0)
	var top_x := Vector3(half - a.length(), 0, 0)
	var bottom_x := Vector3(half - b.length(), 0, 0)
	return [top + top_x, top + x + a, bottom + x - b, bottom + bottom_x, bottom - bottom_x, bottom - x - b, top - x + a, top - top_x]


# Skins each list of rings into one closed casting. Fills `into` when given, otherwise adds a new part to `parent`.
static func add_loft(parent: Node3D, part: String, lofts: Array, material: Material, into: MeshInstance3D = null) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for rings: Array in lofts:
		if rings.size() < 2:
			continue
		var count: int = rings[0].size()
		var middle := Vector3.ZERO
		for point: Vector3 in rings[0]:
			middle += point / count
		var ahead := Vector3.ZERO
		for point: Vector3 in rings[1]:
			ahead += point / count
		# every face looks out, whichever way round the ring runs; off the whole ring, since corners may coincide
		var area := Vector3.ZERO
		for k in count:
			area += ((rings[0][k] as Vector3) - middle).cross((rings[0][(k + 1) % count] as Vector3) - middle)
		var flip := area.dot(ahead - middle) > 0.0
		for i in rings.size() - 1:
			for k in count:
				var k2 := (k + 1) % count
				_add_face(verts, normals, indices, [rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]], flip)
		for end: Array in [[rings[0], flip], [rings[-1], not flip]]:
			for k in count / 2 - 1:
				_add_face(verts, normals, indices, [end[0][k], end[0][count - 1 - k], end[0][count - 2 - k], end[0][k + 1]], end[1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, MeshFinish.smooth(arrays))
	var node := into if into != null else MeshInstance3D.new()
	node.mesh = mesh
	if into == null:
		node.name = part
		node.material_override = material
		parent.add_child(node)
	return node


static func _add_face(verts: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array, quad: Array, flip: bool) -> void:
	if flip:
		quad.reverse()
	# Godot draws the side whose corners run clockwise, so the outward normal is the cross product's other way; the diagonals
	# still give one where two corners coincide
	var n := ((quad[3] - quad[1]) as Vector3).cross(quad[2] - quad[0]).normalized()
	for i: int in [0, 1, 2, 0, 2, 3]:
		verts.append(quad[i])
		normals.append(n)
		indices.append(verts.size() - 1)


# The brace arching over the front of a sport arm: one solid wall standing on the beam, with a window through it.
static func _upper_brace(host: Node3D, tag: String, stations: Array, material: Material, profile: Array) -> void:
	var rings := [] # per station: centre x, half width, bottom, window bottom, window top, top, z
	for point in profile:
		var at := _on_arm(stations, point[0])
		var centre: Vector3 = at[0]
		var section: Vector2 = at[1]
		var low: float = centre.y + section.y * 0.4
		var high: float = centre.y + section.y * 0.5 + float(point[1])
		rings.append([centre.x, section.x * WALL_W * 0.5, low, lerpf(low, high, point[2]), lerpf(low, high, point[3]), high, centre.z])
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		var open: bool = a[4] - a[3] > 0.001 or b[4] - b[3] > 0.001
		for span in ([[2, 3], [4, 5]] if open else [[2, 5]]):
			var ra := _wall_ring(a, span)
			var rb := _wall_ring(b, span)
			for k in 4:
				_add_quad(verts, normals, indices, ra[k], ra[(k + 1) % 4], rb[(k + 1) % 4], rb[k])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, MeshFinish.smooth(arrays))
	var wall := MeshInstance3D.new()
	wall.name = "SwingarmRib%s" % tag
	wall.mesh = mesh
	wall.material_override = material
	host.add_child(wall)


# The single arm's front seen from above: one solid casting from the blade across to the far pivot lug, low enough to
# pass under the shock. Its far edge runs diagonally back into the blade.
static func _fork_web(host: Node3D, stations: Array, pivot_at: float, material: Material) -> void:
	var rings := []
	for i in 5:
		var share := FORK_TO * float(i) / 4.0
		var at := _on_arm(stations, share)
		var centre: Vector3 = at[0]
		var far := lerpf(-signf(centre.x) * pivot_at, centre.x, share / FORK_TO)
		var top: float = centre.y - (at[1] as Vector2).y * 0.2
		var low: float = centre.y - (at[1] as Vector2).y * 0.5
		rings.append([Vector3(minf(far, centre.x), low, centre.z), Vector3(maxf(far, centre.x), low, centre.z),
			Vector3(maxf(far, centre.x), top, centre.z), Vector3(minf(far, centre.x), top, centre.z)])
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in rings.size() - 1:
		for k in 4:
			_add_quad(verts, normals, indices, rings[i][k], rings[i][(k + 1) % 4], rings[i + 1][(k + 1) % 4], rings[i + 1][k])
	_add_quad(verts, normals, indices, rings[0][3], rings[0][2], rings[0][1], rings[0][0])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var web := MeshInstance3D.new()
	web.name = "SwingarmFork"
	web.mesh = ArrayMesh.new()
	(web.mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, MeshFinish.smooth(arrays))
	web.material_override = material
	host.add_child(web)


static func _wall_ring(at: Array, span: Array) -> Array:
	return [Vector3(at[0] - at[1], at[span[0]], at[6]), Vector3(at[0] + at[1], at[span[0]], at[6]),
		Vector3(at[0] + at[1], at[span[1]], at[6]), Vector3(at[0] - at[1], at[span[1]], at[6])]


# [centre, section] of the arm at that share of the way from the pivot to the axle.
static func _on_arm(stations: Array, share: float) -> Array:
	var at := share * float(BANANA_STEPS - 1)
	var i := clampi(int(at), 0, BANANA_STEPS - 2)
	return [(stations[0][i] as Vector3).lerp(stations[0][i + 1], at - i), (stations[1][i] as Vector2).lerp(stations[1][i + 1], at - i)]


# The pressed-steel arm's front: a solid web between the blades, from the knee back to the cross member.
static func _front_gusset(host: Node3D, paths: Dictionary, box_z: float, material: Material) -> void:
	var front := []
	var back := []
	for tag in paths:
		var knee: Vector3 = _on_arm(paths[tag], KNEE_AT)[0]
		var path: Array = paths[tag][0]
		front.append(knee)
		back.append(_on_arm(paths[tag], inverse_lerp(path[0].z, path[path.size() - 1].z, box_z))[0])
	var web := MeshInstance3D.new()
	web.name = "SwingarmGusset"
	var from := Vector3(0.0, front[0].y, front[0].z)
	var to := Vector3(0.0, back[0].y, back[0].z)
	web.mesh = _swept_arm([from, to], [Vector2(absf(front[0].x - front[1].x), 0.08), Vector2(absf(back[0].x - back[1].x), 0.08)])
	web.material_override = material
	host.add_child(web)


# Where the torsion box (and the rear suspension's bolt on the arm) goes: never so far back that it meets the tyre's front.
static func brace_z(pivot: Vector3, rear: Vector3, tyre_front: float) -> float:
	return maxf(lerpf(pivot.z, rear.z, BRACE_AT), tyre_front + BRACE_W * 0.5 + 0.25)


# The banana arm: BANANA_STEPS stations along pivot -> knee -> elbow -> axle, each lifted by BOW_Y * sin(pi t) so the
# centreline arcs, with the section interpolated between the station sizes. Returns [path, sections] for _swept_arm.
static func _arm_stations(start: Vector3, knee: Vector3, elbow: Vector3, end: Vector3, bends: Vector2, pivot_w: float,
		arm_scale: Vector2, box_section: bool, depth: float, bow: float = BOW_Y) -> Array:
	# The pivot end sits inside the frame, so its width is capped: a full-width casting there would run through the subframe
	# rail. Between the pivot and the knee the blade holds its inboard line, so the section does not change there.
	var pivot_section := Vector2(pivot_w, PIVOT_H * arm_scale.y)
	var axle_section := Vector2(AXLE_W, AXLE_H) * arm_scale
	var elbow_section := axle_section if box_section else Vector2(ELBOW_W, ELBOW_H * depth) * arm_scale
	var legs := [[0.0, start, pivot_section], [bends.x, knee, Vector2(pivot_section.x, pivot_section.y * depth)],
		[bends.y, elbow, elbow_section], [1.0, end, axle_section]]
	var path := []
	var sections := []
	for i in BANANA_STEPS:
		var t := float(i) / float(BANANA_STEPS - 1)
		var k := 0
		while k + 2 < legs.size() and t > float(legs[k + 1][0]):
			k += 1
		var a: Array = legs[k]
		var b: Array = legs[k + 1]
		var span: float = float(b[0]) - float(a[0])
		var u := 0.0 if span <= 0.0001 else clampf((t - float(a[0])) / span, 0.0, 1.0)
		var p: Vector3 = (a[1] as Vector3).lerp(b[1] as Vector3, u)
		var s: Vector2 = (a[2] as Vector2).lerp(b[2] as Vector2, u)
		if not box_section:
			p.y += bow * pow(sin(PI * t), 2.0)
		path.append(p)
		sections.append(s)
	return [path, sections]


# Sweeps a tapered rectangular section along a polyline. Each ring is perpendicular to the path, so the arm bends like a
# real one instead of shearing along z, and the section is interpolated between the stations given.
static func _swept_arm(path: Array, sections: Array) -> ArrayMesh:
	var points := PackedVector3Array()
	for p in path:
		points.append(p)
	var rings := []
	for i in points.size():
		var tangent: Vector3
		if i == 0:
			tangent = (points[1] - points[0]).normalized()
		elif i == points.size() - 1:
			tangent = (points[i] - points[i - 1]).normalized()
		else:
			tangent = ((points[i + 1] - points[i]).normalized() + (points[i] - points[i - 1]).normalized()).normalized()
		var up := Vector3.UP - tangent * tangent.dot(Vector3.UP)
		up = up.normalized() if up.length() > 1e-4 else Vector3.FORWARD
		var side := tangent.cross(up).normalized()
		var w: float = sections[i].x
		var h: float = sections[i].y
		var cut := minf(w, h) * CHAMFER
		var x := side * w * 0.5
		var y := up * h * 0.5
		var in_x := side * (w * 0.5 - cut)
		var in_y := up * (h * 0.5 - cut)
		rings.append([points[i] - in_x - y, points[i] + in_x - y, points[i] + x - in_y, points[i] + x + in_y,
			points[i] + in_x + y, points[i] - in_x + y, points[i] - x + in_y, points[i] - x - in_y])
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		for k in 8:
			var k2 := (k + 1) % 8
			_add_quad(verts, normals, indices, a[k], a[k2], b[k2], b[k])
	for k in 3: # the two eight-cornered ends, in strips
		_add_quad(verts, normals, indices, rings[0][7 - k], rings[0][6 - k], rings[0][k + 1], rings[0][k])
		var last: Array = rings[rings.size() - 1]
		_add_quad(verts, normals, indices, last[k], last[k + 1], last[6 - k], last[7 - k])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, MeshFinish.smooth(arrays))
	return mesh


static func _add_quad(verts: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array,
		p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> void:
	var n := (p2 - p0).cross(p1 - p0).normalized() # Godot draws the side whose corners run clockwise
	for p in [p0, p1, p2, p0, p2, p3]:
		verts.append(p)
		normals.append(n)
		indices.append(verts.size() - 1)
