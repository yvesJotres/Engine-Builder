extends SceneTree
const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")
func _init() -> void:
	await process_frame
	var built: Dictionary = await Scene.build(self, "yamaha_yzf_r6")
	var ex: Node3D = built.exhaust
	for child in ex.get_children():
		var mi := child as MeshInstance3D
		if mi != null:
			print("CHILD ", mi.name, " parent=", mi.get_parent().name, " mat=", mi.material_override)
		else:
			print("NODE ", child.name, " ", child.get_class())
		# print children level
		for sub in child.get_children():
			if sub is MeshInstance3D:
				print("  SUB ", sub.name)
	built.world.queue_free()
	quit()
