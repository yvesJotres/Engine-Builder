class_name BikeCalipers
extends RefCounted

# The caliper's local X is the axle, Y is radial and Z is tangential.
# The housing and pads are static geometry, with space for the spinning disc.
static func add(parent: Node3D, part_name: String, centre: Vector3, side: float,
		fitment: BikeRunningGear.Brake, front: bool, steel: Material, casting: Material) -> Node3D:
	var opposed := fitment.caliper == BikeRunningGear.Caliper.RADIAL_FOUR_PISTON
	var pistons_per_bank := 1 if fitment.caliper == BikeRunningGear.Caliper.SLIDING_ONE_PISTON else 2
	var angle := deg_to_rad(fitment.angle_deg)
	var radial := Vector3(0.0, sin(angle), cos(angle))
	var caliper := Node3D.new()
	caliper.name = part_name
	caliper.position = centre + radial * fitment.radius
	caliper.basis = Basis(Vector3.RIGHT, radial, Vector3.RIGHT.cross(radial))
	parent.add_child(caliper)

	var length := 1.04 if opposed else (0.89 if front else 0.72)
	var pad_face := fitment.thickness * 0.5 + 0.009
	var shell_face := pad_face + 0.074
	var rubber := Materials.tyre()
	for jaw: float in [-side, side]:
		var active := opposed or jaw == side
		var shell_width := 0.21 if active else 0.092
		var shell_x: float = jaw * (shell_face + shell_width * 0.5)
		_plate(caliper, "JawOutboard" if jaw == side else "JawInboard",
			Vector3(shell_x, -0.068, 0.0), Vector3(shell_width, 0.48, length), casting)
		_plate(caliper, "PadOutboard" if jaw == side else "PadInboard",
			Vector3(jaw * (pad_face + 0.035), -0.15, 0.0), Vector3(0.070, 0.255, length * 0.80), rubber)
		if active:
			for i in pistons_per_bank:
				var z := (float(i) - (pistons_per_bank - 1) * 0.5) * length * 0.39
				var at := Vector3(jaw * shell_face, -0.13, z)
				BikeChassis.add_member(caliper, "Piston%s%d" % ["Outboard" if jaw == side else "Inboard", i],
					at - Vector3(jaw * 0.031, 0.0, 0.0), at + Vector3(jaw * 0.083, 0.0, 0.0), 0.129, steel)
				var boss := Vector3(jaw * (shell_face + shell_width), -0.082, z)
				BikeChassis.add_member(caliper, "PistonBoreBoss%s%d" % ["Outboard" if jaw == side else "Inboard", i],
					boss - Vector3(jaw * 0.05, 0.0, 0.0), boss + Vector3(jaw * 0.024, 0.0, 0.0), 0.153, casting, 0.132)
	_plate(caliper, "Bridge", Vector3(0.022 * side, 0.154, 0.0), Vector3(0.57, 0.15, length * 0.92), casting)

	if not opposed:
		for i in 2:
			var at := Vector3(side * 0.25, 0.0, (i - 0.5) * length)
			BikeChassis.add_member(caliper, "SlidePin%d" % i, at - Vector3(side * 0.16, 0.0, 0.0),
				at + Vector3(side * 0.10, 0.0, 0.0), 0.068, steel)
			BikeChassis.add_member(caliper, "SlideBoot%d" % i, at - Vector3(side * 0.09, 0.0, 0.0),
				at + Vector3(side * 0.047, 0.0, 0.0), 0.079, rubber)
	return caliper


static func mount_to_fork(caliper: Node3D, side: float, fork_bottom: Vector3, fork_top: Vector3,
		radial_mount: bool, steel: Material, casting: Material) -> void:
	var axis := (fork_top - fork_bottom).normalized() if radial_mount else Vector3.RIGHT * side
	# Two distinct lugs bridge from the fork casting to the back of the caliper.
	# The radial fasteners follow the leg; the axial fasteners lie across the wheel.
	for i in 2:
		var local_lug := Vector3(side * 0.28, 0.06, (i - 0.5) * (0.90 if radial_mount else 0.66))
		var lug := caliper.transform * local_lug
		var fork_point := BikeForks.at_height(fork_bottom, fork_top, maxf(lug.y, fork_bottom.y + 0.12))
		var fork_inside := fork_point - Vector3(side * 0.09, 0.0, 0.07)
		_rib(caliper, "ForkLug%d" % i, caliper.transform.affine_inverse() * fork_inside, local_lug, casting)
		var bolt_axis := caliper.basis.inverse() * axis
		BikeChassis.add_member(caliper, "MountBolt%d" % i, local_lug - bolt_axis * 0.088,
			local_lug + bolt_axis * 0.125, 0.059, steel)


static func mount_to_rear_axle(caliper: Node3D, side: float, axle: Vector3, casting: Material) -> void:
	# The axle collar and upper lug are one holder. Its flat key bears against
	# the swingarm as the axle moves in the chain adjuster slot.
	var collar := caliper.transform.affine_inverse() * Vector3(caliper.position.x + side * 0.24, axle.y, axle.z)
	var lug := Vector3(side * 0.27, -0.16, 0.04)
	_rib(caliper, "AxleHolder", collar, lug, casting)
	BikeChassis.add_member(caliper, "AxleCollar", collar - Vector3(0.09, 0.0, 0.0),
		collar + Vector3(0.09, 0.0, 0.0), 0.21, casting)
	var forward := caliper.basis.inverse() * Vector3.BACK
	BikeChassis.add_member(caliper, "SwingarmKey", collar + forward * 0.18, collar + forward * 0.55, 0.099, casting)


static func _rib(parent: Node3D, part_name: String, start: Vector3, end: Vector3, material: Material) -> void:
	var axis := (end - start).normalized()
	var axial := (Vector3.RIGHT - axis * axis.x).normalized()
	var rib := _plate(parent, part_name, (start + end) * 0.5, Vector3(0.21, 0.23, start.distance_to(end) + 0.09), material)
	rib.basis = Basis(axial, axis.cross(axial), axis)


static func _plate(parent: Node3D, part_name: String, centre: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var y := size.y * 0.5
	var z := size.z * 0.5
	var chamfer := minf(y, z) * 0.44
	var outline := PackedVector2Array([
		Vector2(-y + chamfer, -z), Vector2(y - chamfer, -z),
		Vector2(y, -z + chamfer), Vector2(y, z - chamfer),
		Vector2(y - chamfer, z), Vector2(-y + chamfer, z),
		Vector2(-y, z - chamfer), Vector2(-y, -z + chamfer),
	])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	var x := size.x * 0.5
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var left_a := Vector3(-x, a.x, a.y)
		var left_b := Vector3(-x, b.x, b.y)
		var right_a := Vector3(x, a.x, a.y)
		var right_b := Vector3(x, b.x, b.y)
		for vertex in [
			Vector3(-x, 0.0, 0.0), left_a, left_b,
			Vector3(x, 0.0, 0.0), right_b, right_a,
			left_a, right_b, left_b, left_a, right_a, right_b,
		]:
			surface.add_vertex(vertex)
	surface.generate_normals()
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = surface.commit()
	part.material_override = material
	part.position = centre
	parent.add_child(part)
	return part
