extends RefCounted

const Revolved := preload("res://scripts/model/parts/revolved_mesh.gd")
const DRUM_RADIUS := 0.11
const DRUM_JOURNAL_RADIUS := 0.057
const DRUM_RISE := 0.44
const GUIDE_RISE := 0.32
const GUIDE_RADIUS := 0.025
const STACK_DRUM := Vector2(1.04, 0.0) # (up, forward) of the output shaft on a stacked gearbox: 2015 YZF-R1 cutaways, scaled by the sprocket
const STACK_GUIDE := Vector2(0.66, -0.20) # the fork shaft between them, set back clear of both gear stacks
const STROKE := 0.013
const SPEED := 12.0 # radians per second
const TRACK_DEPTH := 0.009
const TRACK_WIDTH := 0.016
const FORK_WIDTH := 0.013
const COLLAR_WAIST := 0.051
const JAW_INNER := 0.052
const JAW_OUTER := 0.071
const DOG_COUNT := 4
const DOG_RADIUS := 0.077
const DOG_END := 0.028
const RECEIVER_DEPTH := 0.013

var forks: Array[Dictionary] = []
var drum: Node3D
var guide: MeshInstance3D
var angle := 0.0
var _pitch: float
var _gear_count: int
var _follower_azimuth: float

# Understanding Motorcycle Transmission System, 1:05 and 2:37.
# Viewed from the output end the order is 2-6-4-3-5-1. The outer
# forks slide 5 and 6 on the countershaft, the centre fork slides
# the coupled 3/4 pinions on the input shaft.
const SIX_STACK := [1, 5, 3, 4, 6, 2]


static func station(index: int, count: int, mirrored: bool) -> int:
	if count != SIX_STACK.size():
		return index
	var slot := SIX_STACK.find(index + 1)
	return count - 1 - slot if mirrored else slot


# Shaft places are (y, z). Side-by-side shafts carry the selector under them, stacked ones above the output shaft.
static func drum_yz(main: Vector2, counter: Vector2) -> Vector2:
	return Vector2(main.x - DRUM_RISE, (main.y + counter.y) * 0.5) if is_equal_approx(main.x, counter.x) else counter + STACK_DRUM


static func guide_yz(main: Vector2, counter: Vector2) -> Vector2:
	return Vector2(main.x - GUIDE_RISE, (main.y + counter.y) * 0.5 + 0.22) if is_equal_approx(main.x, counter.x) else counter + STACK_GUIDE


func build(parent: Node3D, pairs: Array[Dictionary], main: Vector3, counter: Vector3, x_min: float, x_max: float,
		gear_width: float, shaft_radius: float, end_wall_width: float, steel: Material, fork_material: Material) -> void:
	_gear_count = pairs.size()
	_pitch = TAU / float(maxi(6, _gear_count)) # 60 degrees a gear, as on a real six-speed drum
	if pairs.is_empty():
		return
	var x_middle := (x_min + x_max) * 0.5
	var band_width := x_max - x_min - 0.02
	var level := is_equal_approx(main.y, counter.y)
	var drum_at := drum_yz(Vector2(main.y, main.z), Vector2(counter.y, counter.z))
	var guide_on := guide_yz(Vector2(main.y, main.z), Vector2(counter.y, counter.z))
	var radial := (guide_on - drum_at).normalized()
	_follower_azimuth = radial.angle()
	drum = Node3D.new()
	drum.name = "ShiftDrumPivot"
	drum.position = Vector3(x_middle, drum_at.x, drum_at.y)
	parent.add_child(drum)
	guide = _round_part(parent, "ForkGuide", Revolved.ring(GUIDE_RADIUS, 0.0, x_max - x_min + 2.0 * end_wall_width),
		Vector3(x_middle, guide_on.x, guide_on.y), steel)

	var six := pairs.size() == SIX_STACK.size()
	var stack := SIX_STACK.duplicate()
	if six and pairs[0].input.position.x > pairs[1].input.position.x:
		stack.reverse()
	for first in range(0, pairs.size(), 2):
		var group := first >> 1
		var use_counter := group % 2 == 0
		var axis := counter if use_counter else main
		var left := first + 1
		var right := first + 2
		var gx: float = pairs[first].input.position.x - gear_width * 0.5
		var fx: float
		var sliders: Array = []
		if six:
			var ends: Array = [[0, 2], [1, 4], [3, 5]][group]
			left = stack[ends[0]]
			right = stack[ends[1]]
			var before: Node3D = pairs[stack[group + 1] - 1].input
			var after: Node3D = pairs[stack[group + 2] - 1].input
			fx = (before.position.x + after.position.x - gear_width) * 0.5
			for slot in [[1], [2, 3], [4]][group]:
				var moving := pairs[stack[slot] - 1]
				var wheel: Node3D = moving.output if use_counter else moving.input
				var hub: Node3D = moving.output_hub if use_counter else moving.input_hub
				sliders.append({"gear": wheel, "hub": hub, "x": wheel.position.x, "hub_x": hub.position.x})
		elif right <= pairs.size():
			fx = (gx + float(pairs[first + 1].input.position.x) - gear_width * 0.5) * 0.5
		elif first > 0:
			fx = (gx + float(pairs[first - 1].input.position.x) - gear_width * 0.5) * 0.5
			left = 0
			right = first + 1
		else:
			fx = gx + gear_width * 0.5 + 0.0425
			right = 0
		var fork := Node3D.new()
		fork.name = "ShiftFork%d" % (group + 1)
		parent.add_child(fork)
		var guide_at := Vector3(fx, guide_on.x, guide_on.y)
		var mouth := PI if level else (guide_on - Vector2(axis.y, axis.z)).angle() # the jaw's middle, about its shaft
		_round_part(fork, "Sleeve", Revolved.ring(GUIDE_RADIUS * 1.64, GUIDE_RADIUS, 0.040), guide_at, fork_material)
		var jaw_centre := Vector3(fx, axis.y, axis.z)
		_round_part(fork, "ForkJaw", Revolved.ring(JAW_OUTER, JAW_INNER, FORK_WIDTH, mouth - 1.57, 3.14, 24), jaw_centre, fork_material)
		_strut(fork, "ForkArm", guide_at, jaw_centre + Vector3(0, cos(mouth), sin(mouth)) * (JAW_INNER + JAW_OUTER) * 0.5, 0.031, 0.024, fork_material)
		var track_contact := drum_at + radial * (DRUM_RADIUS - TRACK_DEPTH * 0.72)
		_strut(fork, "FollowerStem", guide_at, Vector3(fx, track_contact.x, track_contact.y), 0.009, 0.014, steel)
		var collar := Node3D.new()
		collar.name = "DogCollar%d" % (group + 1)
		collar.position = jaw_centre
		parent.add_child(collar)
		var inner := shaft_radius + 0.0005
		var section := PackedVector2Array([
			Vector2(inner, -0.019), Vector2(0.063, -0.019), Vector2(0.063, -0.008),
			Vector2(COLLAR_WAIST, -0.008), Vector2(COLLAR_WAIST, 0.008), Vector2(0.063, 0.008),
			Vector2(0.063, 0.019), Vector2(inner, 0.019), Vector2(inner, -0.019),
		])
		_round_part(collar, "SlidingCollar", Revolved.build(section), Vector3.ZERO, steel)
		var record := {"node": fork, "collar": collar, "centre": fx, "left": left, "right": right,
			"counter": use_counter, "clocking": 0.0, "sliders": sliders, "gap": {}}
		for slider in sliders:
			var hub_x: float = slider.hub_x - fx
			var length := absf(hub_x) - GearboxModel.HUB_LENGTH * 0.5 - 0.019
			_round_part(collar, "SplineSleeve", Revolved.ring(0.046, inner, length),
				Vector3(signf(hub_x) * (0.019 + length * 0.5), 0, 0), steel)
		for side in [-1, 1]:
			var gear_number := left if side < 0 else right
			if gear_number == 0:
				continue
			var pair := pairs[gear_number - 1]
			var gear: Node3D = pair.output if use_counter else pair.input
			pair.free_on_counter = use_counter
			var face := gear.position - Vector3(gear_width if side > 0 else 0.0, 0, 0)
			var receiver := Node3D.new()
			receiver.name = "DogReceiver%d" % gear_number
			receiver.position = face
			parent.add_child(receiver)
			pair.receiver = receiver
			# The outer lugs stand on the sliding gear's shoulder. Inner
			# lugs stand directly on the grooved collar.
			var reach := DOG_END
			if six and absf(face.x - fx) > gear_width * 2.0:
				reach = absf(face.x - fx) - RECEIVER_DEPTH - STROKE * 0.5
				var seat := absf(face.x - fx) - GearboxModel.PAIR_SPACING + gear_width
				var length := reach - 0.010 - seat
				_round_part(collar, "DogShoulder", Revolved.ring(0.074, 0.049, length),
					Vector3(side * (seat + length * 0.5), 0, 0), steel)
			record.gap[side] = absf(face.x - fx) - RECEIVER_DEPTH - reach
			_add_dogs(collar, "EngagementDog", float(side) * (reach - 0.005),
				0.010, 0.055, 0.072, 0.25, steel)
			_add_dogs(receiver, "DriveLug", float(-side) * RECEIVER_DEPTH * 0.5,
				RECEIVER_DEPTH, 0.064, DOG_RADIUS, 1.20, fork_material)
		forks.append(record)
	var body := MeshInstance3D.new()
	body.name = "ShiftDrum"
	var track_finish := StandardMaterial3D.new()
	track_finish.albedo_color = Color(0.22, 0.24, 0.27)
	track_finish.metallic = 0.55
	track_finish.roughness = 0.65
	body.mesh = _drum_mesh(band_width, x_middle, steel, track_finish)
	drum.add_child(body)
	var journal_width := end_wall_width + 0.01
	var journal := Revolved.ring(DRUM_JOURNAL_RADIUS, 0.0, journal_width)
	for side in [-1.0, 1.0]:
		var journal_x: float = side * (band_width + journal_width) * 0.5
		_round_part(drum, "DrumJournal", journal, Vector3(journal_x, 0, 0), steel)


func _drum_mesh(width: float, x_middle: float, material: Material, groove_material: Material) -> ArrayMesh:
	var surface := SurfaceTool.new()
	var tracks := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	tracks.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	tracks.set_material(groove_material)
	var steps := roundi(TAU / _pitch) * 24
	var previous := _drum_section(0.0, width, x_middle)
	for i in range(1, steps + 1):
		var section := _drum_section(TAU * i / steps, width, x_middle)
		for row in section.size() - 1:
			var tool := tracks if row >= 4 and (row - 4) % 4 == 0 and row < 4 + 4 * forks.size() else surface
			tool.set_smooth_group(row)
			if row > 0:
				Revolved.triangle(tool, previous[row], previous[row + 1], section[row])
			if row < section.size() - 2:
				Revolved.triangle(tool, section[row], previous[row + 1], section[row + 1])
		previous = section
	surface.generate_normals()
	surface.index()
	var mesh := surface.commit()
	tracks.generate_normals()
	tracks.index()
	tracks.commit(mesh)
	return mesh


func _drum_section(azimuth: float, width: float, x_middle: float) -> PackedVector3Array:
	var radial := Vector2.from_angle(azimuth)
	var outer := Vector3(0, radial.x, radial.y) * DRUM_RADIUS
	var floor_radius := Vector3(0, radial.x, radial.y) * (DRUM_RADIUS - TRACK_DEPTH)
	var edge := Vector3(0, radial.x, radial.y) * (DRUM_RADIUS - 0.012)
	var x := width * 0.5
	var section := PackedVector3Array([Vector3(-x, 0, 0), edge + Vector3(-x, 0, 0),
		outer + Vector3(-x + 0.010, 0, 0)])
	for fork in forks:
		var track := Vector3(float(fork.centre) - x_middle + track_offset(fork, _follower_azimuth - azimuth), 0, 0)
		var half := Vector3(TRACK_WIDTH * 0.5, 0, 0)
		section.append_array(PackedVector3Array([outer + track - half, floor_radius + track - half,
			floor_radius + track + half, outer + track + half]))
	section.append_array(PackedVector3Array([outer + Vector3(x - 0.010, 0, 0), edge + Vector3(x, 0, 0), Vector3(x, 0, 0)]))
	return section


func detent(gear: int) -> float:
	return (_pitch * 0.5 if gear == 0 else float(gear - 1) * _pitch)


func track_offset(fork: Dictionary, drum_angle: float) -> float:
	var turn := fposmod(drum_angle, TAU)
	var before := floori(turn / _pitch) + 1
	var after := before + 1
	if turn < detent(0):
		before = 1
		after = 0
	elif turn < _pitch and _gear_count > 1:
		before = 0
		after = 2
	elif _gear_count == 1:
		before = 0
		after = 1
	elif before >= _gear_count:
		before = _gear_count
		after = 1
	var end := TAU if after == 1 else detent(after)
	var t := inverse_lerp(detent(before), end, turn)
	# The outgoing dogs clear before the next collar begins to move.
	var gear := before if t < 0.5 else after
	if gear > 0 and (gear == int(fork.left) or gear == int(fork.right)):
		var travel := 1.0 - smoothstep(0.08, 0.47, minf(t, 1.0 - t))
		return (-STROKE if gear == int(fork.left) else STROKE) * travel
	return 0.0


func next_angle(gear: int, delta: float) -> float:
	var target := detent(clampi(gear, 0, _gear_count))
	return target if delta <= 0.0 else move_toward(angle, target, SPEED * delta)


func engaged_gear(at: float) -> int:
	for fork in forks:
		var slide := track_offset(fork, at)
		var side := int(signf(slide))
		if side != 0 and absf(slide) > float(fork.gap.get(side, INF)):
			return int(fork.left if side < 0 else fork.right)
	return 0


func update(gear: int, delta: float, pairs: Array[Dictionary], main_angle: float, counter_angle: float) -> void:
	if not is_instance_valid(drum):
		return
	angle = next_angle(gear, delta)
	drum.rotation.x = angle
	for fork in forks:
		var slide := track_offset(fork, angle)
		fork.node.position.x = slide
		fork.collar.position.x = float(fork.centre) + slide
		for slider in fork.sliders:
			slider.gear.position.x = float(slider.x) + slide
			slider.hub.position.x = float(slider.hub_x) + slide
		var shaft_angle := counter_angle if fork.counter else main_angle
		var engaged := int(fork.left) if slide < 0.0 else int(fork.right)
		if engaged > 0 and absf(slide) > STROKE * 0.08:
			var pair := pairs[engaged - 1]
			var free_angle: float = pair.output_angle if fork.counter else pair.input_angle
			var dog_pitch := 360.0 / DOG_COUNT
			# Index the collar into the gap between lugs as the unloaded dogs take up clearance.
			fork.clocking = wrapf(free_angle - shaft_angle + dog_pitch * 0.5, -dog_pitch * 0.5, dog_pitch * 0.5)
		fork.collar.rotation.x = deg_to_rad(shaft_angle + float(fork.clocking))


static func _add_dogs(parent: Node3D, label: String, x: float, width: float, inner: float, outer: float,
		sweep: float, material: Material) -> void:
	for i in DOG_COUNT:
		var dog_angle := i * TAU / DOG_COUNT - sweep * 0.5
		_round_part(parent, label, Revolved.ring(outer, inner, width, dog_angle, sweep, 10), Vector3(x, 0, 0), material)


static func _round_part(parent: Node3D, label: String, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.set_meta("part", label)
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.rotation.z = PI * 0.5
	parent.add_child(node)
	return node


static func _strut(parent: Node3D, label: String, from: Vector3, to: Vector3, width: float, depth: float, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, from.distance_to(to), depth)
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = material
	node.position = (from + to) * 0.5
	node.rotation.x = atan2(to.z - from.z, to.y - from.y)
	parent.add_child(node)
