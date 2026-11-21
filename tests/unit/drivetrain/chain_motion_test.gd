extends SceneTree


func _init() -> void:
	await process_frame
	var bike := Drivetrain.new()
	root.add_child(bike)
	bike.build(0.0, Vector3(0, 2, 0), Vector3(0, 4, 0))
	var before: Array[Vector3] = bike._link_points.duplicate()
	var moved := 0.0
	for i in before.size():
		if before[i].y > bike.rear_axle.y + bike._rear_radius * 0.5 and before[i].z < 0.0:
			bike.update(0.0, 1.0, 0.01)
			moved = bike._link_points[i].z - before[i].z
			break
	assert(moved > 0.0, "upper chain run must move forward when wheel turns forward")
	bike.free()
	print("chain motion: PASS")
	quit()
