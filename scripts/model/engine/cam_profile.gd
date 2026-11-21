extends RefCounted

# Moving-face intersection, derived in docs/engine_physics/16_cam_lobe_geometry.md.
const SAMPLES := 720
const CONTACT_TOL := 0.00001 # scene units: 0.001 mm, numerical geometry tolerance
const FINGER_LENGTH := 0.24 # current illustrative hardware, not measured stock dimensions
const PAD_THICKNESS := 0.02
## Pressure-angle limit (deg). A translating flat bucket face is normal to its axis
## (PA = 0); a finger pad tilts by finger_turn, so PA = max pad tilt. 30 deg is the
## conventional generous bound for a force-closed flat-face valvetrain.
const PA_LIMIT := 30.0
## Margin (scene units) added around measured contact travel to size the follower face.
const FACE_MARGIN := 0.005


static func finger_turn(lift: float, side: float, length := FINGER_LENGTH) -> float:
	var down := lift + PAD_THICKNESS
	return atan2(-side * length, -down) + side * acos(-PAD_THICKNESS / sqrt(down * down + length * length))


## Sourced shaft-pivoted finger (brief t_45c3de4e §2.2 ESTIMATE). The valve axis sits a lever
## `pivot_valve` (b) from the pivot, NOT on the cam axis as the illustrative finger_turn assumes.
## Pad plane through the pivot holds the valve tip `PAD_THICKNESS` below it:
##   b sin(turn) + (t+s) cos(turn) = t  =>  turn = side*(asin(t/Rho) - atan2(t+s, b)),
## Rho = sqrt(b^2 + (t+s)^2). The pivot->cam lever (a) sets the pivot offset in synthesize, not
## the tilt. Opt-in: synthesize uses this only when pivot_valve > 0; default path is unchanged.
static func finger_turn_lever(lift: float, side: float, pivot_valve: float) -> float:
	var down := lift + PAD_THICKNESS
	var rho := sqrt(pivot_valve * pivot_valve + down * down)
	return side * (asin(clampf(PAD_THICKNESS / rho, -1.0, 1.0)) - atan2(down, pivot_valve))


static func from_spec(spec: EngineSpec, intake: bool, base: float, direction: float, side := 0.0, pivot_cam := FINGER_LENGTH, pivot_valve := 0.0) -> Dictionary:
	var lifts := PackedFloat64Array()
	for i in SAMPLES:
		lifts.append(Cylinder.valve_lift(spec, intake, 720.0 * i / SAMPLES) * Units.M_TO_SCENE)
	return synthesize(lifts, base, direction, side, pivot_cam, pivot_valve)


static func synthesize(lifts: PackedFloat64Array, base: float, direction: float, side := 0.0, pivot_cam := FINGER_LENGTH, pivot_valve := 0.0) -> Dictionary:
	assert(lifts.size() >= 4 and base > 0.0 and absf(direction) == 1.0)
	assert(side == 0.0 or absf(side) == 1.0)
	var lever := side != 0.0 and pivot_valve > 0.0
	var normals := PackedVector2Array()
	var distances := PackedFloat64Array()
	var turns := PackedFloat64Array()
	var piv := Vector2(-side * pivot_cam, -base)
	var peak := 0.0
	for lift in lifts:
		assert(is_finite(lift) and lift >= 0.0)
		peak = maxf(peak, lift)
	var extent := 2.0 * (base + peak + pivot_cam)
	var polygon := PackedVector2Array([Vector2(-extent,-extent),Vector2(extent,-extent),Vector2(extent,extent),Vector2(-extent,extent)])
	for i in lifts.size():
		var angle := direction * TAU * i / lifts.size()
		var turn := 0.0
		if side != 0.0:
			turn = finger_turn_lever(lifts[i], side, pivot_valve) if lever else finger_turn(lifts[i], side)
		var face := Vector2.UP.rotated(turn) # UV maps to (x=shaft, y=v, z=-u).
		var normal := face.rotated(-angle)
		var distance := face.dot(piv) if side != 0.0 else base + lifts[i]
		normals.append(normal)
		distances.append(distance)
		turns.append(turn)
		var clipped := PackedVector2Array()
		for j in polygon.size():
			var a := polygon[j]
			var b := polygon[(j+1) % polygon.size()]
			var da := normal.dot(a) - distance
			var db := normal.dot(b) - distance
			if da <= 0.0:
				clipped.append(a)
			if (da <= 0.0) != (db <= 0.0):
				clipped.append(a + (b-a) * (da / (da-db)))
		polygon = clipped
	# Split the reconstruction error into two physically distinct quantities:
	#   gap      = max(support - distance)+  -> construction OVERSHOOT. A correct convex
	#              envelope lies inside every prescribed face half-plane, so this is ~0;
	#              a positive value means the polygon bulges past a face (broken build).
	#   undercut = max(distance - support)+  -> the lift the motion program requests beyond
	#              the convex envelope. A flat-faced follower cannot deliver it (rho<0);
	#              this is the textbook undercut, reported as a spec diagnostic, NOT a
	#              construction failure. Breathing (Cylinder.valve_lift) is untouched.
	var gap := 0.0
	var undercut := 0.0
	var first := -1
	var min_contact := INF
	var max_contact := -INF
	var supports := PackedFloat64Array()
	var h0 := distances[0]
	var hmax := -INF
	var nose_idx := 0
	for i in lifts.size():
		var support := -INF
		var contact := Vector2.ZERO
		for point in polygon:
			var projection := normals[i].dot(point)
			if projection > support:
				support = projection
				contact = point
		supports.append(support)
		if distances[i] > hmax:
			hmax = distances[i]
			nose_idx = i
		var error := distances[i] - support
		if error > CONTACT_TOL and first == -1:
			first = i
		gap = maxf(gap, support - distances[i])
		undercut = maxf(undercut, error)
		var local := contact.rotated(direction * TAU * i / lifts.size())
		if side != 0.0:
			local = (local - piv).rotated(-turns[i])
		min_contact = minf(min_contact, local.x)
		max_contact = maxf(max_contact, local.x)
	# Program flank radius rho = Rb + s + s'' (cam-rad). Negative => undercut. Central
	# difference on the lift table; dtheta is one sample in CAM radians.
	var n := lifts.size()
	var dtheta := TAU / n
	var min_rho := INF
	for i in n:
		var second := (lifts[(i - 1 + n) % n] - 2.0 * lifts[i] + lifts[(i + 1) % n]) / (dtheta * dtheta)
		min_rho = minf(min_rho, base + lifts[i] + second)
	# Metric split (kanban t_a7926a97): "envelope constructible" (valid) != "engine breathes
	# the programmed lift". The DRAWN lobe delivers env_peak_lift; the SIM breathes peak_lift.
	# Report the delivered peak, the program peak (pad displacement for a finger, valve lift
	# for a bucket), the pad-lift-area fraction lost to convexification, and the REALIZED
	# envelope curvature rho_env = h_env + h_env'' (Hertz contact needs rho_nose > 0) —
	# distinct from the program min_rho above, whose negativity drives the undercut.
	var env_peak := 0.0
	var loss_area := 0.0
	var prog_area := 0.0
	var min_rho_env := INF
	var max_loss_deg := 0.0
	for i in n:
		env_peak = maxf(env_peak, supports[i] - h0)
		var loss := distances[i] - supports[i]
		loss_area += maxf(loss, 0.0)
		prog_area += distances[i] - h0
		if loss >= undercut - 1e-12:
			max_loss_deg = 720.0 * i / n
		var second_env := (supports[(i - 1 + n) % n] - 2.0 * supports[i] + supports[(i + 1) % n]) / (dtheta * dtheta)
		min_rho_env = minf(min_rho_env, supports[i] + second_env)
	var nose_second := (supports[(nose_idx - 1 + n) % n] - 2.0 * supports[nose_idx] + supports[(nose_idx + 1) % n]) / (dtheta * dtheta)
	var rho_nose := supports[nose_idx] + nose_second
	var area_loss_frac := loss_area / prog_area if prog_area > 1e-9 else 0.0
	# Pressure angle: flat bucket face is axial (0); finger pad tilts by finger_turn.
	var pa_deg := 0.0
	if side != 0.0:
		for t in turns:
			pa_deg = maxf(pa_deg, absf(t) * 180.0 / PI)
	var face_min := min_contact - FACE_MARGIN
	var face_max := max_contact + FACE_MARGIN
	var valid := gap <= CONTACT_TOL and pa_deg <= PA_LIMIT and polygon.size() >= 3
	return {"polygon":polygon, "gap":gap, "undercut":undercut, "min_rho":min_rho,
		"pressure_angle_deg":pa_deg, "face_min":face_min, "face_max":face_max,
		"peak_lift":peak, "base_radius":base, "valid":valid,
		"first_crank_deg":720.0 * first / n if first >= 0 else -1.0,
		"min_contact":min_contact, "max_contact":max_contact,
		"env_peak_lift":env_peak, "prog_peak_lift":hmax - h0,
		"lift_area_loss_frac":area_loss_frac, "rho_nose":rho_nose,
		"min_rho_env":min_rho_env, "max_loss_crank_deg":max_loss_deg}
