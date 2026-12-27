class_name GearboxModel
extends Node3D

const Selector := preload("res://scripts/model/bike/gearbox_selector.gd")
const Linkage := preload("res://scripts/model/bike/gearbox_linkage.gd")
const Revolved := preload("res://scripts/model/parts/revolved_mesh.gd")

# Drawn gearbox: the primary drive from the crank, then mainshaft and countershaft with every gear pair, tooth counts from Gearbox.
# The primary drive has the spec reduction (EngineSpec.primary_ratio) and sets how far the clutch sits behind the crank; the
# gearbox shafts follow behind it, and the countershaft carries the front sprocket, so the chain leaves toward the rear wheel.
# Module (tooth size) is an estimate; the tooth counts are from the catalogue.

const MODULE := 0.015 # scene units, 1.5 mm tooth module, estimate
const GEAR_WIDTH := 0.035 # scene units, estimate
const PAIR_SPACING := 0.12 # scene units between gear pairs along the shafts, estimate
const SHAFT_RADIUS := 0.03 # scene units, estimate
const SHAFT_GAP := 0.375 # scene units, centre distance = module × (main + counter) / 2, unless the spec places the shafts
const PRIMARY_DRIVE_TEETH := 23 # crank gear, estimate; the driven gear on the clutch has teeth × primary ratio
const FIRST_PAIR_X := -0.3 # scene units, where the first gear pair's face ends along the shafts
const HUB_RADIUS := SHAFT_RADIUS * 1.6 # hub the gear is keyed to, estimate
const HUB_LENGTH := GEAR_WIDTH + 0.01 # the hub stands 5 mm proud of each gear face
const BEARING_RADIUS := 0.06 # scene units, ball bearing either side of the gear stack, estimate
const BEARING_LENGTH := 0.035
const DRUM_RADIUS := Selector.DRUM_RADIUS
const DRUM_RISE := Selector.DRUM_RISE
const GUIDE_RADIUS := Selector.GUIDE_RADIUS
# Presets whose drawn case would pass through another part of the bike, so the case is left off them. Measured by
# tests/unit/drivetrain/gearbox_case_fit_test.gd, which checks both ways: a preset listed here must still clash, and every
# other preset must be clear. Fixing one means moving that engine's cylinder bank or its exhaust routing, not the gearbox.
const CASE_CONFLICTS := {}
const CASE_GAP := 0.03 # scene units, clearance from the gear tips and the drum to the case walls, estimate
const CASE_WALL := 0.012 # scene units, wall thickness, estimate
var _primary_crank: CSGPolygon3D
var _primary_clutch: CSGPolygon3D
var _primary_crank_angle := 0.0
var _primary_clutch_angle := 0.0
var _gear_pairs: Array[Dictionary] = []
var _selector: Selector
var _linkage: Linkage
var _case_parts: Array[Node3D] = []
var _case_material: StandardMaterial3D
var _mainshaft_angle := 0.0
var _countershaft_angle := 0.0


# Teeth on the crank gear and on the clutch gear, giving the spec primary reduction.
static func primary_teeth(spec: EngineSpec) -> Vector2i:
	var crank_teeth := maxi(1, spec.primary_crank_teeth)
	return Vector2i(crank_teeth, roundi(crank_teeth * spec.primary_ratio))


# Teeth on the input (mainshaft) and output (countershaft) gear of gear pair i. Other vehicles do not necessarily use the K45R
# tooth counts: the known ratio gives a same-centre-distance pair for display only, unless the spec states the counts.
static func pair_teeth(spec: EngineSpec, i: int) -> Vector2i:
	var main_teeth := clampi(roundi(50.0 / (1.0 + float(spec.gear_ratios[i]))), 8, 42)
	var counter_teeth := 50 - main_teeth
	if i < Gearbox.MAIN_TEETH.size() and is_equal_approx(float(spec.gear_ratios[i]), float(Gearbox.COUNTER_TEETH[i]) / Gearbox.MAIN_TEETH[i]):
		main_teeth = Gearbox.MAIN_TEETH[i]
		counter_teeth = Gearbox.COUNTER_TEETH[i]
	if i < spec.gearbox_main_tooth_counts.size() and i < spec.gearbox_counter_tooth_counts.size():
		var input: int = spec.gearbox_main_tooth_counts[i]
		var output: int = spec.gearbox_counter_tooth_counts[i]
		if input > 0 and output > 0 and absf(float(output) / input - float(spec.gear_ratios[i])) < 0.002:
			main_teeth = input
			counter_teeth = output
	return Vector2i(main_teeth, counter_teeth)


# A spec that states where its shafts sit has them stacked, the clutch above the output shaft (2015 YZF-R1, docs/engine_block_references.md).
static func stacked(spec: EngineSpec) -> bool:
	return spec.mainshaft_back_mm > 0.0 and spec.output_shaft_back_mm > 0.0


static func shaft_gap(spec: EngineSpec) -> float:
	return mainshaft_position(Vector3.ZERO, spec).distance_to(countershaft_position(Vector3.ZERO, spec)) if stacked(spec) else SHAFT_GAP


# Tip radius of the biggest gear on the countershaft, scene units (the same pairs, the output side).
static func counter_tip_radius(spec: EngineSpec) -> float:
	var tip := 0.12
	for i in spec.gear_ratios.size():
		var teeth := pair_teeth(spec, i)
		var pair_module := shaft_gap(spec) * 2.0 / (teeth.x + teeth.y)
		tip = maxf(tip, pair_module * (teeth.y * 0.5 + 1.0))
	return tip


# Tip radius of the biggest gear on the mainshaft, scene units. Each pair shares a module and reaches both shaft centres.
static func main_tip_radius(spec: EngineSpec) -> float:
	var tip := 0.12
	for i in spec.gear_ratios.size():
		var teeth := pair_teeth(spec, i)
		var pair_module := shaft_gap(spec) * 2.0 / (teeth.x + teeth.y)
		tip = maxf(tip, pair_module * (teeth.x * 0.5 + 1.0))
	return tip


# Centre distance of the primary gears, scene units: how far the mainshaft sits behind the crank. At least what the 1.5 mm
# estimated module gives, and far enough that the gear stack and the case round it (CASE_GAP and CASE_WALL either side of the
# biggest main gear) stand behind the crankcase, counterweights and cast bosses included.
static func primary_distance(spec: EngineSpec) -> float:
	if stacked(spec):
		return Vector2(spec.mainshaft_rise_mm, spec.mainshaft_back_mm).length() * Units.MM_TO_SCENE
	var t := primary_teeth(spec)
	var by_module := MODULE * (t.x + t.y) * 0.5
	var clear_of_crankcase := EngineModel.crankcase_reach(spec) + main_tip_radius(spec) + CASE_GAP + CASE_WALL
	# The forward wrap of the chain also has to clear the alternator shell.
	# Keep both gear pairs on their pitch circles when moving the shafts.
	var rotor := maxf(spec.rotor_radius_m() * Units.M_TO_SCENE, 0.05) + 0.13
	var chain_limit := rotor + Drivetrain.drive_sweep(spec) + CASE_GAP - SHAFT_GAP
	return maxf(maxf(by_module, clear_of_crankcase), chain_limit) + maxf(0.0, spec.gearbox_setback_mm) * Units.MM_TO_SCENE


# Module of the primary gears: they mesh at the primary centre distance, so a longer distance means bigger teeth.
static func primary_module(spec: EngineSpec) -> float:
	var t := primary_teeth(spec)
	return primary_distance(spec) * 2.0 / (t.x + t.y)


# Mainshaft position behind the crank, where the clutch sits. centre: crank centre in world space.
static func mainshaft_position(centre: Vector3, spec: EngineSpec) -> Vector3:
	if stacked(spec):
		return centre + Vector3(-centre.x, spec.mainshaft_rise_mm, -spec.mainshaft_back_mm) * Vector3(1, Units.MM_TO_SCENE, Units.MM_TO_SCENE)
	return Vector3(0.0, centre.y, centre.z - primary_distance(spec))


# Countershaft position, further back again, where the front sprocket sits. centre: crank centre in world space.
static func countershaft_position(centre: Vector3, spec: EngineSpec) -> Vector3:
	if stacked(spec):
		return centre + Vector3(-centre.x, spec.output_shaft_rise_mm, -spec.output_shaft_back_mm) * Vector3(1, Units.MM_TO_SCENE, Units.MM_TO_SCENE)
	return mainshaft_position(centre, spec) + Vector3(0.0, 0.0, -SHAFT_GAP)


# Centres of the bearings either side of the gear stack, along the shafts.
static func bearing_xs(spec: EngineSpec) -> Vector2:
	var count := spec.gear_ratios.size()
	var last := _gear_x(maxi(count - 1, 0)) + BEARING_LENGTH * 0.5 + 0.01
	if count == 1:
		last += PAIR_SPACING * 0.67
	return Vector2(_gear_x(0) - GEAR_WIDTH - BEARING_LENGTH * 0.5 - 0.01, last)


# Outer radius of the clutch basket's boss over its needle bearing; 0 where no bearing size is sourced.
static func clutch_boss_radius(spec: EngineSpec) -> float:
	if spec.clutch_bearing_mm.size() < 3:
		return 0.0
	return spec.clutch_bearing_mm[1] * 0.5 * Units.MM_TO_SCENE + 0.025 # 2.5 mm boss wall, estimate


# The mainshaft's two ends: one inside the clutch hub, the other past the far bearing, where a long push rod comes out.
static func mainshaft_span(spec: EngineSpec, primary_x: float) -> Vector2:
	var clutch_end := primary_x + (0.25 if primary_x >= 0.0 else -0.25)
	var bearings := bearing_xs(spec)
	return Vector2(minf(minf(-0.45, clutch_end), bearings.x - BEARING_LENGTH), maxf(maxf(0.45, clutch_end), bearings.y + BEARING_LENGTH))


# Rear edge and underside of the case, including the selector below the gears.
static func lower_rear_corner(centre: Vector3, spec: EngineSpec) -> Vector2:
	var tip := counter_tip_radius(spec)
	if stacked(spec): # the selector is above the gears
		var output := countershaft_position(centre, spec)
		return Vector2(output.y, output.z) - Vector2.ONE * (tip + CASE_GAP + CASE_WALL)
	var drop := maxf(maxf(main_tip_radius(spec), tip) + CASE_GAP, DRUM_RISE + DRUM_RADIUS + 0.03 + CASE_GAP * 0.5)
	var counter := countershaft_position(centre, spec)
	drop = maxf(drop, Linkage.spindle_drop(Drivetrain.drive_sweep(spec)) + 0.046)
	return Vector2(counter.y - drop - CASE_WALL, counter.z - tip - CASE_GAP - CASE_WALL)


# Stacked shafts only: the case's inner top and front walls about the crank (y, z), and how far each runs before the corner between
# them, which leans with the cylinder deck, is cut off: [top y, front z, front edge of the top wall, top edge of the front wall].
static func stacked_case(spec: EngineSpec) -> Array[float]:
	var main := yz(mainshaft_position(Vector3.ZERO, spec))
	var counter := yz(countershaft_position(Vector3.ZERO, spec))
	var top := Selector.drum_yz(main, counter).x + DRUM_RADIUS + CASE_GAP
	var front := main.y + main_tip_radius(spec) + CASE_GAP
	var lean := deg_to_rad(spec.slant_deg)
	var deck := EngineModel.crankcase_radius(spec) - 0.05 # under the cylinder deck, with the casting's own wall between
	return [top, front, minf(front, (deck - top * cos(lean)) / sin(lean)), minf(top, (deck - front * sin(lean)) / cos(lean))]


static func yz(at: Vector3) -> Vector2:
	return Vector2(at.y, at.z)


# Builds the primary drive and the gearbox behind the crank. centre: crank centre in world space.
# primary_x: where the primary gear sits along the crank (the clutch is just outboard of it).
# with_case: draw the case round the gears (callers pass false for a preset in CASE_CONFLICTS).
func build(centre: Vector3, spec: EngineSpec, primary_x: float, drive_x := NAN, with_case := true) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var steel := Materials.steel()
	var gear_mat := Materials.named("gear")
	var main := mainshaft_position(centre, spec)
	var counter := countershaft_position(centre, spec)

	# primary drive: the crank gear drives the gear on the clutch, in one plane
	var teeth := primary_teeth(spec)
	var primary_mod := primary_module(spec)
	_primary_crank = _gear(teeth.x, Vector3(primary_x, centre.y, centre.z), gear_mat, primary_mod)
	_primary_clutch = _gear(teeth.y, Vector3(primary_x, main.y, main.z), gear_mat, primary_mod)
	if clutch_boss_radius(spec) > 0.0:
		var bore := CSGCylinder3D.new() # the gear is riveted round the boss that holds the clutch bearing
		bore.operation = CSGShape3D.OPERATION_SUBTRACTION
		bore.radius = clutch_boss_radius(spec)
		bore.height = GEAR_WIDTH * 3.0
		bore.sides = 48
		bore.rotation.x = PI / 2.0
		_primary_clutch.add_child(bore)
	_primary_crank_angle = 0.0
	_primary_clutch_angle = 0.0
	_mainshaft_angle = 0.0
	_countershaft_angle = 0.0
	_gear_pairs.clear()

	# Both shafts extend to their attached clutch or front sprocket, and past the bearings either side of the gear stack.
	var gear_count := spec.gear_ratios.size()
	var bearings := bearing_xs(spec)
	var bearing_first := bearings.x
	var bearing_last := bearings.y
	var main_span := mainshaft_span(spec, primary_x)
	var main_min := main_span.x
	var main_max := main_span.y
	_shaft(Vector3((main_min + main_max) * 0.5, main.y, main.z), main_max - main_min, steel)
	var drive_end := drive_x if is_finite(drive_x) else Drivetrain.drive_plane(spec)
	var shaft_min := minf(minf(-0.4, drive_end - 0.15), bearing_first - BEARING_LENGTH)
	var shaft_max := maxf(maxf(0.4, drive_end + 0.15), bearing_last + BEARING_LENGTH)
	_shaft_named("Countershaft", Vector3((shaft_min + shaft_max) * 0.5, counter.y, counter.z), shaft_max - shaft_min, SHAFT_RADIUS, steel)
	# Other vehicles do not necessarily use the K45R tooth counts. Use the
	# known ratio to estimate a same-centre-distance pair for display only.
	for i in spec.gear_ratios.size():
		# Keep logical gear indices stable for the simulation and HUD.
		var x := _gear_x(Selector.station(i, gear_count, drive_end < 0.0))
		var teeth_of_pair := pair_teeth(spec, i)
		var main_teeth := teeth_of_pair.x
		var counter_teeth := teeth_of_pair.y
		# Each pair shares a module and reaches the same two shaft centres.
		var pair_module := shaft_gap(spec) * 2.0 / (main_teeth + counter_teeth)
		var input_gear := _gear(main_teeth, Vector3(x, main.y, main.z), gear_mat, pair_module)
		var output_gear := _gear(counter_teeth, Vector3(x, counter.y, counter.z), gear_mat, pair_module)
		_gear_pairs.append({"input": input_gear, "output": output_gear, "ratio": float(counter_teeth) / main_teeth,
			"input_angle": 0.0, "output_angle": 0.0, "free_on_counter": true, "receiver": null})
		_gear_pairs[i].input_hub = _hub(x, main.y, main.z, steel)
		_gear_pairs[i].output_hub = _hub(x, counter.y, counter.z, steel)
	var race_mat := _mat(Color(0.34, 0.36, 0.40), 0.27)
	var ball := SphereMesh.new()
	ball.radial_segments = 12
	ball.rings = 6
	ball.radius = (BEARING_RADIUS - SHAFT_RADIUS) * 0.29
	ball.height = ball.radius * 2.0
	for shaft: Vector3 in [main, counter]:
		_bearing(Vector3(bearing_first, shaft.y, shaft.z), race_mat, steel, ball)
		_bearing(Vector3(bearing_last, shaft.y, shaft.z), race_mat, steel, ball)
	# the end walls hold the bearings: the case's inner faces are the bearings' inner faces
	var inner_min := bearing_first + BEARING_LENGTH * 0.5
	var inner_max := bearing_last - BEARING_LENGTH * 0.5
	_selector = Selector.new()
	_selector.build(self, _gear_pairs, main, counter,
		inner_min, inner_max, GEAR_WIDTH, SHAFT_RADIUS, BEARING_LENGTH, steel, gear_mat)
	_linkage = null
	if gear_count > 0:
		_linkage = Linkage.new()
		_linkage.build(self, _selector, main, counter,
			inner_min, inner_max, BEARING_LENGTH, steel, gear_mat, Drivetrain.drive_sweep(spec))
	_case_parts.clear()
	if with_case:
		_build_case(centre, main, counter, bearing_first, bearing_last, spec)
	_apply_primary_angles()
	advance_transmission(0.0, 0.0, 0, spec.final_drive)


# The gearbox case: two end walls that hold the bearings (a hole each for the mainshaft and the countershaft, the bearing seated
# in it), and a top, bottom, front and back wall around the gears, drum and guide rod with CASE_GAP to spare. Sized from the
# gears actually built, so a wider-ratio box gets a bigger case. Translucent so the gears can be inspected; set_case_visible()
# hides it. Estimate: wall thicknesses and clearances are not measured casting values.
func _build_case(centre: Vector3, main: Vector3, counter: Vector3, bearing_first: float, bearing_last: float, spec: EngineSpec) -> void:
	_case_parts.clear()
	var main_tip := 0.12
	var counter_tip := 0.12
	for pair in _gear_pairs:
		main_tip = maxf(main_tip, float(pair.input.get_meta("tip_radius")))
		counter_tip = maxf(counter_tip, float(pair.output.get_meta("tip_radius")))
	var drum_z := (main.z + counter.z) * 0.5
	var guide_z := drum_z + 0.22
	var corner := lower_rear_corner(centre, spec)
	var y_max := centre.y + maxf(main_tip, counter_tip) + CASE_GAP
	var y_min := corner.x + CASE_WALL
	var z_min := corner.y + CASE_WALL
	var z_max := maxf(main.z + main_tip, guide_z + GUIDE_RADIUS * 1.7 + 0.03) + CASE_GAP
	var top_front := z_max
	var front_top := y_max
	var top_back := z_min
	var back_top := y_max
	if stacked(spec):
		var walls := stacked_case(spec)
		y_max = centre.y + walls[0]
		z_max = centre.z + walls[1]
		top_front = centre.z + walls[2]
		front_top = centre.y + walls[3]
		# above the gears the case only has to hold the selector, so its back leans in over them
		top_back = counter.z - Selector.DRUM_RADIUS - CASE_GAP - 0.08
		back_top = counter.y + counter_tip + CASE_GAP
	var x_min := bearing_first + BEARING_LENGTH * 0.5
	var x_max := bearing_last - BEARING_LENGTH * 0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.52, 0.56, 0.3)
	mat.roughness = 0.5
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_case_material = mat
	var w := CASE_WALL
	var inner_x := x_max - x_min
	var height := y_max - y_min + 2.0 * w
	var depth := z_max - z_min + 2.0 * w
	for wall in [
			["CaseTop", Vector3((x_min + x_max) * 0.5, y_max + w * 0.5, (top_back + top_front) * 0.5), Vector3(inner_x, w, top_front - top_back)],
			["CaseBottom", Vector3((x_min + x_max) * 0.5, y_min - w * 0.5, (z_min + z_max) * 0.5), Vector3(inner_x, w, z_max - z_min)],
			["CaseFront", Vector3((x_min + x_max) * 0.5, (y_min + front_top) * 0.5, z_max + w * 0.5), Vector3(inner_x, front_top - y_min + 2.0 * w, w)],
			["CaseBack", Vector3((x_min + x_max) * 0.5, (y_min + back_top) * 0.5, z_min - w * 0.5), Vector3(inner_x, back_top - y_min + 2.0 * w, w)]]:
		var box := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = wall[2]
		box.mesh = mesh
		box.material_override = mat
		box.position = wall[1]
		box.set_meta("part", wall[0])
		add_child(box)
		_case_parts.append(box)
	for end_x in [bearing_first, bearing_last]:
		var end := CSGCombiner3D.new()
		end.name = "CaseEnd"
		end.set_meta("part", "CaseEnd")
		end.position = Vector3(end_x, (y_min + y_max) * 0.5, (z_min + z_max) * 0.5)
		var plate := CSGBox3D.new()
		plate.size = Vector3(BEARING_LENGTH, height, depth)
		plate.material = mat
		end.add_child(plate)
		var seats: Array[Vector3] = [
			Vector3(main.y, main.z, BEARING_RADIUS),
			Vector3(counter.y, counter.z, BEARING_RADIUS),
		]
		if is_instance_valid(_selector.drum):
			seats.append(Vector3(_selector.drum.position.y, _selector.drum.position.z, Selector.DRUM_JOURNAL_RADIUS))
			seats.append(Vector3(_selector.guide.position.y, _selector.guide.position.z, GUIDE_RADIUS))
			var spindle_at := Linkage.spindle_yz(yz(main), yz(counter), Drivetrain.drive_sweep(spec))
			seats.append(Vector3(spindle_at.x, spindle_at.y, Linkage.SPINDLE_RADIUS))
		for seat in seats:
			var hole := CSGCylinder3D.new()
			hole.operation = CSGShape3D.OPERATION_SUBTRACTION
			hole.radius = seat.z + 0.0005
			hole.height = BEARING_LENGTH + 0.02
			hole.sides = 24
			hole.rotation.z = PI / 2.0 # along X
			hole.position = Vector3(0.0, seat.x - end.position.y, seat.y - end.position.z)
			end.add_child(hole)
		var cuts := [] # the corners the walls stop short of
		if top_front < z_max:
			cuts.append(PackedVector2Array([Vector2(-top_front - w, y_max + w), Vector2(-z_max - w, front_top + w), Vector2(-z_max - 1.0, y_max + 1.0)]))
		if top_back > z_min:
			cuts.append(PackedVector2Array([Vector2(-top_back + w, y_max + w), Vector2(-z_min + 1.0, y_max + 1.0), Vector2(-z_min + w, back_top + w)]))
		for cut: PackedVector2Array in cuts:
			var corner_cut := CSGPolygon3D.new()
			corner_cut.operation = CSGShape3D.OPERATION_SUBTRACTION
			corner_cut.polygon = cut
			corner_cut.depth = BEARING_LENGTH + 0.02
			corner_cut.rotation.y = PI / 2.0 # its x runs back along the bike, its depth along X
			corner_cut.position = Vector3(-corner_cut.depth * 0.5, 0, 0) - Vector3(0, end.position.y, end.position.z)
			end.add_child(corner_cut)
		add_child(end)
		_case_parts.append(end)


func set_case_visible(shown: bool) -> void:
	for part in _case_parts:
		if is_instance_valid(part):
			part.visible = shown


# A gear with its axis along X. Teeth are cut from the pitch circle, module × teeth / 2.
func _gear(teeth: int, at: Vector3, mat: Material, tooth_module := MODULE) -> CSGPolygon3D:
	var pitch := tooth_module * teeth * 0.5
	var pts := gear_outline(teeth, tooth_module)
	var csg := CSGPolygon3D.new()
	csg.polygon = pts
	csg.mode = CSGPolygon3D.MODE_DEPTH
	csg.depth = GEAR_WIDTH
	csg.material = mat
	csg.rotation.y = PI / 2.0 # extrude along X
	csg.position = at
	csg.set_meta("teeth", teeth)
	csg.set_meta("pitch_radius", pitch)
	csg.set_meta("tip_radius", pitch + tooth_module)
	add_child(csg)
	return csg


# shortcut: 20-degree spur profiles with straight root transitions; use measured helix and root fillets when available.
static func gear_outline(teeth: int, tooth_module: float) -> PackedVector2Array:
	var pitch := tooth_module * teeth * 0.5
	var root := pitch - 1.25 * tooth_module
	var tip := pitch + tooth_module
	var pressure := deg_to_rad(20.0)
	var base := pitch * cos(pressure)
	var start := maxf(root, base)
	var pitch_involute := tan(pressure) - pressure
	var half_tooth := PI / (2.0 * teeth)
	var points := PackedVector2Array()
	for tooth in teeth:
		var angle := TAU * tooth / teeth
		points.append(Vector2.from_angle(angle - PI / teeth) * root)
		var widths := PackedFloat32Array()
		for sample in 9:
			var radius := lerpf(start, tip, sample / 8.0)
			var alpha := acos(clampf(base / radius, -1.0, 1.0))
			var width := half_tooth + pitch_involute - (tan(alpha) - alpha)
			widths.append(width)
			if sample == 0:
				points.append(Vector2.from_angle(angle - width) * root)
			points.append(Vector2.from_angle(angle - width) * radius)
		for sample in range(8, -1, -1):
			var radius := lerpf(start, tip, sample / 8.0)
			points.append(Vector2.from_angle(angle + widths[sample]) * radius)
		points.append(Vector2.from_angle(angle + widths[0]) * root)
	return points


static func _driven_tooth_phase(teeth: int) -> float:
	return 180.0 / teeth if teeth % 2 == 0 else 0.0


func advance_primary(rpm: float, delta: float, ratio: float, crank_direction := -1.0) -> float:
	if not is_instance_valid(_primary_crank) or not is_instance_valid(_primary_clutch) or ratio <= 0.0:
		return 0.0
	ratio = _mesh_ratio()
	var crank_step := rpm * 6.0 * maxf(delta, 0.0)
	_primary_crank_angle = fposmod(_primary_crank_angle + crank_direction * crank_step, 360.0)
	_primary_clutch_angle = fposmod(_primary_clutch_angle - crank_direction * crank_step / ratio, 360.0)
	_apply_primary_angles()
	return _primary_clutch_angle


func synchronize_primary(crank_deg: float, ratio: float, crank_direction: float) -> void:
	if ratio <= 0.0 or not is_instance_valid(_primary_crank) or not is_instance_valid(_primary_clutch):
		return
	ratio = _mesh_ratio()
	_primary_crank_angle = fposmod(crank_direction * crank_deg, 360.0)
	_primary_clutch_angle = fposmod(-crank_direction * crank_deg / ratio, 360.0)
	_apply_primary_angles()


# The drawn teeth must roll together; the preset ratio can be half a tooth off them.
func _mesh_ratio() -> float:
	return float(_primary_clutch.get_meta("teeth")) / float(_primary_crank.get_meta("teeth"))


func _apply_primary_angles() -> void:
	_primary_crank.basis = Basis(Vector3.RIGHT, deg_to_rad(_primary_crank_angle)) * Basis(Vector3.UP, PI / 2.0)
	_primary_clutch.basis = Basis(Vector3.RIGHT, deg_to_rad(_primary_clutch_angle + _driven_tooth_phase(int(_primary_clutch.get_meta("teeth"))))) * Basis(Vector3.UP, PI / 2.0)


# Put the selector at a detent for tests and still views.
func snap_selector(selected_gear: int) -> void:
	if _selector:
		_selector.update(selected_gear, 0.0, _gear_pairs, _mainshaft_angle, _countershaft_angle)
	if _linkage:
		_linkage.follow_drum()


# The arm and rod from the shift spindle to the pedal; call after build() once the pedal exists.
func build_shift_linkage(pedal: Node3D) -> void:
	if _linkage:
		_linkage.connect_pedal(pedal.position, pedal.get_meta("ball", Vector3.ZERO))
	preload("res://scripts/model/parts/mesh_finish.gd").apply(self)


# The pedal's angle about its pivot, which the linkage passes to the spindle.
func set_shift_angle(angle: float) -> void:
	if _linkage:
		_linkage.set_angle(angle)


func advance_transmission(wheel_rpm: float, delta: float, selected_gear: int, final_ratio: float, neutral_input_rpm := 0.0, input_direction := -1.0) -> void:
	var counter_step := wheel_rpm * 6.0 * maxf(delta, 0.0) * final_ratio
	_countershaft_angle = fposmod(_countershaft_angle + counter_step, 360.0)
	var main_step := neutral_input_rpm * 6.0 * maxf(delta, 0.0) * input_direction
	var engaged := selected_gear
	if _selector and is_instance_valid(_selector.drum):
		engaged = _selector.engaged_gear(_selector.next_angle(selected_gear, delta))
	if engaged > 0 and engaged <= _gear_pairs.size():
		main_step = -counter_step * float(_gear_pairs[engaged - 1].ratio)
	_mainshaft_angle = fposmod(_mainshaft_angle + main_step, 360.0)
	for pair in _gear_pairs:
		var ratio: float = pair.ratio
		if pair.free_on_counter:
			pair.input_angle = _mainshaft_angle
			pair.output_angle = fposmod(float(pair.output_angle) - main_step / ratio, 360.0)
		else:
			pair.input_angle = fposmod(float(pair.input_angle) - counter_step * ratio, 360.0)
			pair.output_angle = _countershaft_angle
		pair.input.basis = Basis(Vector3.RIGHT, deg_to_rad(pair.input_angle)) * Basis(Vector3.UP, PI / 2.0)
		pair.output.basis = Basis(Vector3.RIGHT, deg_to_rad(pair.output_angle + _driven_tooth_phase(int(pair.output.get_meta("teeth"))))) * Basis(Vector3.UP, PI / 2.0)
		if is_instance_valid(pair.receiver):
			pair.receiver.rotation.x = deg_to_rad(pair.output_angle if pair.free_on_counter else pair.input_angle)
	if _selector:
		_selector.update(selected_gear, delta, _gear_pairs, _mainshaft_angle, _countershaft_angle)
	if _linkage:
		_linkage.follow_drum()


# Where a gear pair's face ends along the shafts (the gear spans back from here by GEAR_WIDTH).
static func _gear_x(pair: int) -> float:
	return FIRST_PAIR_X + float(pair) * PAIR_SPACING


# Axial collars and thrust faces on the gears. All the shafts and bearing seats keep their original datums.
func _hub(x: float, y: float, z: float, mat: Material) -> MeshInstance3D:
	var mesh := Revolved.build(PackedVector2Array([
		Vector2(SHAFT_RADIUS, -HUB_LENGTH * 0.5), Vector2(HUB_RADIUS * 0.87, -HUB_LENGTH * 0.5),
		Vector2(HUB_RADIUS, -GEAR_WIDTH * 0.5), Vector2(HUB_RADIUS, GEAR_WIDTH * 0.5),
		Vector2(HUB_RADIUS * 0.87, HUB_LENGTH * 0.5), Vector2(SHAFT_RADIUS, HUB_LENGTH * 0.5),
		Vector2(SHAFT_RADIUS, -HUB_LENGTH * 0.5),
	]))
	return Selector._round_part(self, "GearHub", mesh, Vector3(x - GEAR_WIDTH * 0.5, y, z), mat)


func _bearing(at: Vector3, mat: Material, steel: Material, ball: SphereMesh) -> void:
	var race_inner := BEARING_RADIUS - 0.007
	var race := Selector._round_part(self, "Bearing", Revolved.ring(BEARING_RADIUS, race_inner, BEARING_LENGTH), at, mat)
	var inner_outer := SHAFT_RADIUS + 0.007
	var inner_mesh := Revolved.ring(inner_outer, SHAFT_RADIUS - 0.0002, BEARING_LENGTH)
	Selector._round_part(self, "BearingInnerRace", inner_mesh, at, mat)
	var cage := MultiMesh.new()
	cage.transform_format = MultiMesh.TRANSFORM_3D
	cage.mesh = ball
	cage.instance_count = 8
	var pitch := (race_inner + inner_outer) * 0.5
	for i in cage.instance_count:
		var radial := Vector2.from_angle(TAU * i / cage.instance_count) * pitch
		cage.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(radial.x, 0.0, radial.y)))
	var balls := MultiMeshInstance3D.new()
	balls.name = "BearingBalls"
	balls.set_meta("pitch", pitch) # headless runs cannot read the instances back
	balls.multimesh = cage
	balls.material_override = steel
	race.add_child(balls)


func _shaft(at: Vector3, length: float, mat: Material) -> void:
	_shaft_named("Shaft", at, length, SHAFT_RADIUS, mat)


func _shaft_named(label: String, at: Vector3, length: float, radius: float, mat: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	var mi := MeshInstance3D.new()
	mi.name = label
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation.z = PI / 2.0 # along X
	add_child(mi)


static func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m
