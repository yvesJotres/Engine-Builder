extends SceneTree
const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")
func _init() -> void:
	await process_frame
	var built: Dictionary = await Scene.build(self, "yamaha_yzf_r6")
	var found := 0
	for node in built.world.find_children("*", "Node3D", true, false):
		var p: Vector3 = (node as Node3D).global_position
		if p.z < -3.2 and p.z > -4.8 and p.y > 2.6 and p.y < 4.2 and found < 80:
			print(node.name, " ", p)
			found += 1
	built.world.queue_free()
	quit()
