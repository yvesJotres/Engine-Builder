extends SceneTree
const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")
func _init() -> void:
	await process_frame
	var built: Dictionary = await Scene.build(self, "yamaha_yzf_r6")
	var world: Node3D = built.world
	var dt: Drivetrain = built.drivetrain
	root.size = Vector2i(1600, 900)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 18.0; world.add_child(cam)
	var mid := (dt.rear_axle + dt.front_axle) * 0.5 + Vector3(0.6, 0.55, 0.0)
	cam.look_at_from_position(mid + Vector3(-60.0,0,0), mid, Vector3.UP); cam.current = true
	print("rear_axle3 ", dt.rear_axle, " front_axle3 ", dt.front_axle)
	for p in [Vector3(-2.05,1.2,-3.42), Vector3(-2.05,2.25,-7.01), Vector3(-2.05,1.2,-5.0)]:
		var q := cam.unproject_position(p); print("pt ", p, " -> ", q)
	print("anchor rear ", cam.unproject_position(dt.rear_axle), " front ", cam.unproject_position(dt.front_axle))
	for pipe in built.layout.pipes:
		if pipe.kind == "muffler":
			print("muffler front ", pipe.pts[0], " -> ", cam.unproject_position(pipe.pts[0]))
			print("muffler rear ", pipe.pts[-1], " -> ", cam.unproject_position(pipe.pts[-1]))
	built.world.queue_free(); quit()
