extends SceneTree


func _init() -> void:
	await process_frame
	var failures := 0
	var combinations: Array[Vector2i] = [
		Vector2i(EngineModel.BALANCE_TEETH, EngineModel.IDLER_TEETH),
		Vector2i(EngineModel.IDLER_TEETH, EngineModel.IDLER_TEETH),
	]
	for id in Presets.PRESETS:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		var gearbox := GearboxModel.new()
		root.add_child(gearbox)
		gearbox.build(Vector3.ZERO, spec, -1.5)
		var primary := GearboxModel.primary_teeth(spec)
		if not combinations.has(primary):
			combinations.append(primary)
		for pair in gearbox._gear_pairs:
			var counts := Vector2i(pair.input.get_meta("teeth"), pair.output.get_meta("teeth"))
			if not combinations.has(counts):
				combinations.append(counts)
		gearbox.free()
	for counts in combinations:
		var module := GearboxModel.MODULE
		var input := GearboxModel.gear_outline(counts.x, module)
		var output := GearboxModel.gear_outline(counts.y, module)
		var centre_distance: float = module * (counts.x + counts.y) * 0.5
		var worst := 0.0
		for step in 41:
			var angle: float = TAU / counts.x * step / 40.0
			var phase := deg_to_rad(GearboxModel._driven_tooth_phase(counts.y))
			var a := Transform2D(angle, Vector2.ZERO) * input
			var b := Transform2D(-angle * counts.x / counts.y + phase, Vector2(centre_distance, 0)) * output
			for polygon in Geometry2D.intersect_polygons(a, b):
				var area := 0.0
				for i in polygon.size():
					area += polygon[i].cross(polygon[(i + 1) % polygon.size()])
				worst = maxf(worst, absf(area) * 0.5)
		print(counts, " worst overlap area ", worst)
		if worst > module * module * 0.01:
			failures += 1
	print("gear meshing: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
