class_name CarModel
extends Node3D

# The car around its engine. It is built in the car's own frame (forward +z, up +y, the rear axle at z = 0) and then moved as a
# whole so the engine stays where it was built: the crank, the ports, the exhaust layout and the sound all read the engine's
# frame, in which the crank runs along x. A car's crank runs along the car, so the car is turned a quarter turn about the engine
# rather than the engine about the car. The flywheel end of the engine (-x) is the rear of the car, so the car's +z is the engine's +x.
#
# Without an engine (the old two-argument build) the car stays where it is and has no drivetrain.

const M := Units.M_TO_SCENE
const MM := Units.MM_TO_SCENE

# The shell (body, glass, lamps) is hidden: the game shows the engine, drivetrain, exhaust and wheels, not a body. The nodes stay, so
# set_shell_visible(true) brings it back.
const SHELL_VISIBLE := false
var _shell: Array[Node3D] = []

var rear_axle := Vector3.ZERO # car frame
var front_axle := Vector3.ZERO
var drivetrain: CarDrivetrain = null
var engine_z := 0.0 # the engine's centre along the car, car frame
var _wheels: Array[Node3D] = []
var _wheel_radii: Array[float] = []
var _wheel_info: Array[Dictionary] = [] # per wheel: node, side (-1 = world -x = the driver's right, +1 = the driver's left), front, radius, rim radius, tyre width, centre (car frame)
var _rear_radius := 0.0


func build(spec: EngineSpec, ground_y: float, engine: EngineModel = null) -> void:
	for child in get_children():
		child.queue_free()
	_wheels.clear()
	_wheel_radii.clear()
	_shell.clear()
	_wheel_info.clear()
	drivetrain = null
	transform = Transform3D.IDENTITY
	var rear_radius := spec.wheel_radius_m * M
	_rear_radius = rear_radius
	var front_radius := (spec.front_wheel_radius_m if spec.front_wheel_radius_m > 0.0 else spec.wheel_radius_m) * M
	rear_axle = Vector3(0.0, ground_y + rear_radius, 0.0)
	front_axle = Vector3(0.0, ground_y + front_radius, spec.wheelbase_mm * MM)
	var rear_rim := spec.rear_rim_in * 25.4 * 0.5 * MM
	var front_rim := spec.front_rim_in * 25.4 * 0.5 * MM
	var tire_material := _material(Color(0.055, 0.06, 0.065), 0.85, 0.0)
	preload("res://scripts/model/wear.gd").apply(tire_material, "rubber")
	var rim_material := _material(Color(0.48, 0.5, 0.53), 0.32, 0.65)
	for side in [-1, 1]:
		var rear_at := rear_axle + Vector3(side * spec.rear_track_mm * MM * 0.5, 0.0, 0.0)
		var front_at := front_axle + Vector3(side * spec.front_track_mm * MM * 0.5, 0.0, 0.0)
		_add_wheel(rear_at, rear_radius, rear_rim, spec.rear_tire_width_mm * MM, tire_material, rim_material, side, false)
		_add_wheel(front_at, front_radius, front_rim, spec.front_tire_width_mm * MM, tire_material, rim_material, side, true)
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.set_meta(&"appearance_part", "body")
	body.mesh = _body_mesh(spec, ground_y)
	var paint := _material(Color(0.8, 0.82, 0.85, 0.7), 0.35, 0.15)
	preload("res://scripts/model/wear.gd").apply(paint, "paint")
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	body.material_override = paint
	add_child(body)
	_shell.append(body)
	var canopy := MeshInstance3D.new()
	canopy.name = "Canopy"
	canopy.mesh = _canopy_mesh(spec, ground_y)
	var glass := _material(Color(0.09, 0.14, 0.19, 0.85), 0.22, 0.1)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	canopy.material_override = glass
	add_child(canopy)
	_shell.append(canopy)
	var light_material := _material(Color(0.9, 0.95, 1.0), 0.2, 0.0)
	light_material.emission_enabled = true
	light_material.emission = Color(0.55, 0.7, 0.8)
	for side in [-1, 1]:
		var light := MeshInstance3D.new()
		var light_mesh := BoxMesh.new()
		light_mesh.size = Vector3(2.4, 0.16, 0.15)
		light.mesh = light_mesh
		light.material_override = light_material
		light.position = Vector3(side * 4.8, ground_y + 4.2, (rear_axle.z + front_axle.z) * 0.5 + spec.vehicle_length_mm * MM * 0.42)
		add_child(light)
		_shell.append(light)
	set_shell_visible(SHELL_VISIBLE)
	if engine != null:
		_place_around(spec, engine)
		drivetrain = CarDrivetrain.new()
		drivetrain.name = "Drivetrain"
		add_child(drivetrain)
		drivetrain.build(spec, self, engine)


func set_shell_visible(shown: bool) -> void:
	for part in _shell:
		part.visible = shown


# Where the engine's centre sits along the car, from the preset, then the car's transform that keeps the engine where it is.
func _place_around(spec: EngineSpec, engine: EngineModel) -> void:
	var offset := spec.engine_offset_mm * MM
	match spec.engine_position:
		"front":
			engine_z = front_axle.z - offset
		"rear":
			engine_z = rear_axle.z - offset
		_:
			engine_z = rear_axle.z + offset
	var lateral := engine.chassis_envelope().get_center().z # the engine's middle across the car becomes the car's centre line
	transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-engine_z, 0.0, lateral))


# A car-frame point in the scene.
func world_point(p: Vector3) -> Vector3:
	return global_transform * p if is_inside_tree() else transform * p


# A car-frame direction in the scene.
func world_dir(d: Vector3) -> Vector3:
	return (global_transform.basis if is_inside_tree() else transform.basis) * d


# rear_wheel_rpm: the driven axle's own left and right wheel speeds (rpm) while its tyres slip; Vector2(-1, -1) = the wheels roll with the road.
func update(wheel_rpm: float, delta: float, rear_wheel_rpm := Vector2(-1.0, -1.0)) -> void:
	var rear_turn := deg_to_rad(wheel_rpm * 6.0 * delta)
	var front_turn := rear_turn
	var left_turn := rear_turn if rear_wheel_rpm.x < 0.0 else deg_to_rad(rear_wheel_rpm.x * 6.0 * delta)
	var right_turn := rear_turn if rear_wheel_rpm.y < 0.0 else deg_to_rad(rear_wheel_rpm.y * 6.0 * delta)
	for index in _wheels.size():
		var turn := deg_to_rad(wheel_rpm * 6.0 * delta * _rear_radius / _wheel_radii[index])
		if not _wheel_info[index].front:
			turn = left_turn if _wheel_info[index].side < 0 else right_turn
		_wheels[index].rotation.x = fposmod(_wheels[index].rotation.x + turn, TAU)
		if _wheel_info[index].front:
			front_turn = turn
	if drivetrain != null:
		drivetrain.update(rear_turn, front_turn, left_turn, right_turn)


func _add_wheel(at: Vector3, radius: float, rim_radius: float, width: float, tire_material: Material, rim_material: Material, side: int, front: bool) -> void:
	var wheel := Node3D.new()
	wheel.position = at
	add_child(wheel)
	_wheels.append(wheel)
	_wheel_radii.append(radius)
	_wheel_info.append({"node": wheel, "side": side, "front": front, "radius": radius, "rim": rim_radius, "width": width, "centre": at})
	var tire := MeshInstance3D.new()
	var tire_mesh := TorusMesh.new()
	tire_mesh.outer_radius = radius
	tire_mesh.inner_radius = rim_radius
	tire.mesh = tire_mesh
	tire.material_override = tire_material
	tire.rotation.z = PI / 2.0
	tire.scale.y = width / (radius - rim_radius)
	wheel.add_child(tire)
	preload("res://scripts/model/bike/parts/tire_tread.gd").add_to(wheel, radius, rim_radius, width, 64)
	var rim := MeshInstance3D.new()
	rim.set_meta(&"appearance_part", "wheels")
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = rim_radius - 0.1
	rim_mesh.outer_radius = rim_radius + 0.1
	rim.mesh = rim_mesh
	rim.material_override = rim_material
	rim.rotation.z = PI / 2.0
	wheel.add_child(rim)
	for spoke_index in 10:
		var spoke := MeshInstance3D.new()
		spoke.set_meta(&"appearance_part", "wheels")
		var spoke_mesh := BoxMesh.new()
		spoke_mesh.size = Vector3(0.2, rim_radius, 0.18)
		spoke.mesh = spoke_mesh
		spoke.material_override = rim_material
		var angle := TAU * spoke_index / 10.0
		spoke.rotation.x = angle
		spoke.position = Vector3(0.0, cos(angle), sin(angle)) * rim_radius * 0.5
		wheel.add_child(spoke)


func _body_mesh(spec: EngineSpec, ground_y: float) -> ArrayMesh:
	var length := spec.vehicle_length_mm * MM
	var half_width := spec.vehicle_width_mm * MM * 0.5
	var centre := (rear_axle.z + front_axle.z) * 0.5
	var sections := [Vector2(-0.5, 0.18), Vector2(-0.42, 0.8), Vector2(-0.25, 0.98), Vector2(0.0, 1.0), Vector2(0.25, 0.98), Vector2(0.43, 0.8), Vector2(0.5, 0.15)]
	var rings: Array[PackedVector3Array] = []
	for section in sections:
		var ring := PackedVector3Array()
		for vertex in 12:
			var angle := TAU * vertex / 12.0
			ring.append(Vector3(cos(angle) * half_width * section.y, ground_y + 3.8 + sin(angle) * 1.9 * section.y, centre + section.x * length))
		rings.append(ring)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for section_index in rings.size() - 1:
		for vertex in 12:
			var next := (vertex + 1) % 12
			for point in [rings[section_index][vertex], rings[section_index][next], rings[section_index + 1][vertex], rings[section_index][next], rings[section_index + 1][next], rings[section_index + 1][vertex]]:
				surface.add_vertex(point)
	return preload("res://scripts/model/parts/mesh_finish.gd").commit(surface)


func _canopy_mesh(spec: EngineSpec, ground_y: float) -> ArrayMesh:
	var half_width := spec.vehicle_width_mm * MM * 0.31
	var centre := (rear_axle.z + front_axle.z) * 0.5 + 2.0
	var half_length := spec.vehicle_length_mm * MM * 0.16
	var bottom := ground_y + 5.2
	var top := ground_y + spec.vehicle_height_mm * MM
	var rear_left := Vector3(-half_width, bottom, centre - half_length)
	var rear_right := Vector3(half_width, bottom, centre - half_length)
	var front_left := Vector3(-half_width, bottom, centre + half_length)
	var front_right := Vector3(half_width, bottom, centre + half_length)
	var roof_rear_left := Vector3(-half_width * 0.75, top, centre - half_length * 0.42)
	var roof_rear_right := Vector3(half_width * 0.75, top, centre - half_length * 0.42)
	var roof_front_left := Vector3(-half_width * 0.75, top, centre + half_length * 0.35)
	var roof_front_right := Vector3(half_width * 0.75, top, centre + half_length * 0.35)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point in [rear_left, rear_right, roof_rear_left, rear_right, roof_rear_right, roof_rear_left,
		front_right, front_left, roof_front_right, front_left, roof_front_left, roof_front_right,
		rear_left, roof_rear_left, front_left, front_left, roof_rear_left, roof_front_left,
		rear_right, front_right, roof_rear_right, front_right, roof_front_right, roof_rear_right,
		roof_rear_left, roof_rear_right, roof_front_left, roof_rear_right, roof_front_right, roof_front_left]:
		surface.add_vertex(point)
	return preload("res://scripts/model/parts/mesh_finish.gd").commit(surface)


static func _material(colour: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = roughness
	material.metallic = metallic
	return material
