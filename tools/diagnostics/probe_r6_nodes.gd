extends SceneTree
const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")
func _init() -> void:
	await process_frame
	var built: Dictionary = await Scene.build(self, "yamaha_yzf_r6")
	for pat in ["*Shock*", "*Rocker*", "*SeatRail*", "*Subframe*", "*Battery*"]:
		print("--", pat)
		for n in built.world.find_children(pat, "Node3D", true, false):
			var p: Vector3 = (n as Node3D).global_position
			print(n.name, " ", p)
	built.world.queue_free()
	quit()
