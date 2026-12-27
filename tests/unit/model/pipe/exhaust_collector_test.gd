extends SceneTree
# The drawn header pipes of a 4-1 must stay a diameter apart all the way into the collector mouth.

const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")


func _init() -> void:
	await process_frame
	var failed := 0
	for id in ["honda_cbr1000rrr_sp", "honda_cbr250rr_mc14", "kawasaki_h2r"]:
		Presets.PRESETS[id]["header"] = "4-1"
		var built: Dictionary = await Scene.build(self, id)
		var layout: ExhaustLayout = built.layout
		for pipe in layout.pipes:
			if not Exhaust._stubbed(layout, pipe):
				continue
			var drawn := {}
			Exhaust._cluster(layout, pipe, drawn)
			var lines := drawn.values()
			for a in lines.size():
				for b in range(a + 1, lines.size()):
					var apart := INF
					var where := ""
					var need: float = lines[a][1][-1] + lines[b][1][-1] - 0.01 # 1 mm
					var p: PackedVector3Array = lines[a][0]
					var q: PackedVector3Array = lines[b][0]
					for i in p.size() - 1:
						for j in q.size() - 1:
							var near := Geometry3D.get_closest_points_between_segments(p[i], p[i + 1], q[j], q[j + 1])
							if near[0].distance_to(near[1]) < apart:
								apart = near[0].distance_to(near[1])
								where = "segment %d/%d of %d, %d/%d, %.0f mm ahead of the mouth" % [i, j, p.size(), q.size(), (pipe.pts[0].z - near[0].z) * -100.0, 0]
					if apart < need:
						failed += 1
						print("  FAIL %s: pipes %d and %d are %.1f mm apart, need %.1f (%s)" % [id, a, b, apart * 100.0, need * 100.0, where])
		built.world.queue_free()
		await process_frame
	print("exhaust collector test: %d failed" % failed)
	quit(1 if failed else 0)
