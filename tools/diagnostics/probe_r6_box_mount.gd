extends SceneTree
const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")
const ExhaustMounts := preload("res://scripts/model/pipe/exhaust_mounts.gd")
func _init() -> void:
	await process_frame
	var built: Dictionary = await Scene.build(self, "yamaha_yzf_r6")
	var ex: Exhaust = built.exhaust
	var dt: Node3D = built.drivetrain
	for x in [-0.495, 0.495]:
		var p := Vector3(x, 0.345, -2.97)
		var q: Vector3 = ExhaustMounts.nearest(ex, dt, ["FrameSpar-1", "FrameSpar1", "FrameArm0_-1", "FrameArm0_1"], p)
		print("point ", p, " nearest ", q, " dist ", p.distance_to(q))
	built.world.queue_free()
	quit()
