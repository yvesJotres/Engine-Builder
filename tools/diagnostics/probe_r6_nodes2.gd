extends SceneTree
const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")
func _init() -> void:
	await process_frame
	var built: Dictionary = await Scene.build(self, "yamaha_yzf_r6")
	for pat in ["*Rearset*", "*Footrest*", "*Seat*", "*Tank*", "*Frame*"]:
		print("--", pat)
		var n := 0
		for node in built.world.find_children(pat, "Node3D", true, false):
			if n >= 15: break
			var p: Vector3 = (node as Node3D).global_position
			print(node.name, " ", p)
			n += 1
	built.world.queue_free()
	quit()
