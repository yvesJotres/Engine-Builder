extends SceneTree


func _init() -> void:
	var host := Node3D.new()
	var axle := Vector3(0, 3, 8)
	BikeChassis.add_front_fender(host, axle, 3.0, 0.5, null)
	var fender := host.get_node("FrontFender") as MeshInstance3D
	var bounds := fender.get_aabb()
	assert(is_equal_approx(bounds.size.x, 1.24))
	assert(is_equal_approx(bounds.end.y, axle.y + 3.12))
	assert(bounds.position.y > axle.y)
	assert(fender.mesh.surface_get_array_len(0) == 96)
	host.free()
	print("front fender: PASS")
	quit()
