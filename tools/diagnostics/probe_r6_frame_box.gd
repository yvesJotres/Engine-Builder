extends SceneTree
const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")
func _init() -> void:
	await process_frame
	var built: Dictionary = await Scene.build(self, "yamaha_yzf_r6")
	for node in built.world.find_children("Frame*", "Node3D", true, false):
		var p: Vector3 = (node as Node3D).global_position
		if p.z < -1.0 and p.z > -4.0 and p.y < 1.5:
			print(node.name, " ", p)
	built.world.queue_free()
	quit()
