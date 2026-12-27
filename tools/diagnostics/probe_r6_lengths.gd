extends SceneTree
const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")
func _init() -> void:
	await process_frame
	var built: Dictionary = await Scene.build(self, "yamaha_yzf_r6")
	var layout: ExhaustLayout = built.layout
	for pipe in layout.pipes:
		print(pipe.name, " kind=", pipe.kind, " len_mm=", pipe.length_m() * 1000.0, " pts=", pipe.pts.size())
	built.world.queue_free()
	quit()
