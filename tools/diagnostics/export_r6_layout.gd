extends SceneTree
const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")
func _init() -> void:
	await process_frame
	var built: Dictionary = await Scene.build(self, "yamaha_yzf_r6")
	var layout: ExhaustLayout = built.layout
	var data := []
	for pipe in layout.pipes:
		var pts := []
		for p in pipe.pts:
			pts.append([p.x, p.y, p.z])
		data.append({"name": pipe.name, "kind": pipe.kind, "pts": pts, "radii": pipe.radii})
	var f := FileAccess.open("res://tools/diagnostics/out/r6_layout.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	built.world.queue_free()
	quit()
