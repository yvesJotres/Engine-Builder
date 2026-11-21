extends SceneTree


func intersects(mesh: Mesh, from: Vector3, to: Vector3) -> bool:
	var faces := mesh.get_faces()
	for i in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(from, to, faces[i], faces[i + 1], faces[i + 2]) != null:
			return true
	return false


func _init() -> void:
	var spec := EngineSpec.new()
	spec.flywheel_radius_mm = 80.0
	spec.flywheel_width_mm = 42.0
	spec.flywheel_holes = 7.0
	var crank := Crankshaft.new()
	root.add_child(crank)
	crank.build(spec, [{"x": 0.0, "deg": 0.0}], 1.0, 1.0)
	await process_frame
	var rotor := crank.flywheel.get_node("FlywheelDisc") as CSGCombiner3D
	var body := rotor.get_child(0) as CSGCylinder3D
	assert(is_equal_approx(body.radius, 80.0 * Units.MM_TO_SCENE))
	assert(is_equal_approx(body.height, 42.0 * Units.MM_TO_SCENE))
	assert(rotor.get_child_count() == 11)
	var mesh: Mesh = rotor.get_meshes()[1]
	var r := body.radius
	var width := body.height
	assert(not intersects(mesh, Vector3(-width, r * 0.59, 0), Vector3(width, r * 0.59, 0)))
	assert(not intersects(mesh, Vector3(-width, 0, 0), Vector3(width, 0, 0)))
	assert(intersects(mesh, Vector3(-width, r * 0.4, 0), Vector3(width, r * 0.4, 0)))
	crank.free()
	print("flywheel_test: PASS")
	quit()
