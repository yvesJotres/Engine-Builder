extends Node3D
## Exterior display prop. The closed muzzle cap and carriage have no simulation function.

const WHEEL_RADIUS := 57.0 * 0.0254 * 0.5
const SPOKE_COUNT := 14

var _bronze := StandardMaterial3D.new()
var _wood := StandardMaterial3D.new()
var _iron := StandardMaterial3D.new()
var _inset := StandardMaterial3D.new()


func _ready() -> void:
	_bronze.albedo_color = Color("9a8458")
	_bronze.metallic = 0.55
	_bronze.roughness = 0.48
	_wood.albedo_color = Color("565745")
	_wood.roughness = 0.84
	_iron.albedo_color = Color("34393a")
	_iron.metallic = 0.35
	_iron.roughness = 0.65
	_inset.albedo_color = Color("151918")

	# The outer silhouette is styled from the exhibit photos. No interior meshes.
	var tube_height := 1.13
	_cylinder(self, Vector3(-0.08, tube_height, 0), 0.125, 0.205, 1.45, _bronze, Vector3.RIGHT)
	_cylinder(self, Vector3(0.66, tube_height, 0), 0.15, 0.144, 0.105, _bronze, Vector3.RIGHT)
	_cylinder(self, Vector3(0.714, tube_height, 0), 0.087, 0.087, 0.007, _inset, Vector3.FORWARD)
	_cylinder(self, Vector3(-0.82, tube_height, 0), 0.198, 0.167, 0.09, _bronze, Vector3.RIGHT)
	_cylinder(self, Vector3(-0.905, tube_height, 0), 0.09, 0.057, 0.082, _bronze, Vector3.RIGHT)

	_box(Vector3(0, WHEEL_RADIUS, 0), Vector3(0.17, 0.16, 1.62), _wood)
	var trail := _box(Vector3(-0.93, 0.43, 0), Vector3(1.89, 0.18, 0.24), _wood)
	trail.rotation.z = 0.33
	_box(Vector3(-1.79, 0.12, 0), Vector3(0.29, 0.10, 0.27), _iron)
	for side in [-1.0, 1.0]:
		_box(Vector3(-0.04, 0.93, side * 0.16), Vector3(0.46, 0.34, 0.085), _wood)
		_build_wheel(side * 0.83)


func _build_wheel(z: float) -> void:
	var wheel := Node3D.new()
	wheel.position = Vector3(0, WHEEL_RADIUS, z)
	add_child(wheel)

	var rim := TorusMesh.new()
	rim.inner_radius = WHEEL_RADIUS - 0.095
	rim.outer_radius = WHEEL_RADIUS
	rim.rings = 36
	rim.ring_segments = 8
	var rim_view := _mesh(wheel, rim, Vector3.ZERO, _iron)
	rim_view.rotation.x = PI * 0.5
	_cylinder(wheel, Vector3.ZERO, 0.125, 0.125, 0.18, _wood, Vector3.RIGHT)
	_cylinder(wheel, Vector3(0, 0, signf(z) * 0.10), 0.081, 0.081, 0.07, _iron, Vector3.RIGHT)
	for index in SPOKE_COUNT:
		var angle := TAU * float(index) / SPOKE_COUNT
		var axis := Vector3(cos(angle), sin(angle), 0)
		_cylinder(wheel, axis * 0.385, 0.021, 0.034, 0.57, _wood, axis)


func _cylinder(parent: Node3D, center: Vector3, top: float, bottom: float,
		length: float, material: Material, axis: Vector3) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = length
	mesh.radial_segments = 24
	mesh.rings = 0
	var piece := _mesh(parent, mesh, center, material)
	piece.basis = Basis(Quaternion(Vector3.UP, axis))


func _box(center: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	return _mesh(self, mesh, center, material)


func _mesh(parent: Node3D, geometry: Mesh, center: Vector3, material: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = geometry
	piece.material_override = material
	piece.position = center
	parent.add_child(piece)
	return piece

