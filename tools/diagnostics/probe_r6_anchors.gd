extends SceneTree
const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")
func _init() -> void:
	await process_frame
	var built: Dictionary = await Scene.build(self, "yamaha_yzf_r6")
	var ex: Node3D = built.exhaust
	for child in ex.get_children():
		if child is Node3D and (str(child.name).begins_with("LambdaBoss") or str(child.name).begins_with("HeaderBalancePipe") or str(child.name).begins_with("R6BoxMount") or str(child.name).begins_with("R6Exup")):
			print("NODE ", child.name, " ", (child as Node3D).global_position)
	built.world.queue_free()
	quit()
