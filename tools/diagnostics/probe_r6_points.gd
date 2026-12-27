extends SceneTree
const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")
func _init() -> void:
	await process_frame
	var built: Dictionary = await Scene.build(self, "yamaha_yzf_r6")
	var ex: Exhaust = built.exhaust
	var layout: ExhaustLayout = built.layout
	for pipe in layout.pipes:
		if pipe.kind == "primary":
			print("PORT ", pipe.name, " ", pipe.pts[0])
		if pipe.kind == "muffler":
			print("CAN_FRONT ", pipe.pts[0], " CAN_REAR ", pipe.pts[-1])
		if pipe.kind == "secondary":
			print("SECONDARY ", pipe.name, " ", pipe.pts[0], " -> ", pipe.pts[-1])
	built.world.queue_free()
	quit()
