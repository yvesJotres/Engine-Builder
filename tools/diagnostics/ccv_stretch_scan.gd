extends SceneTree
func _init() -> void:
	await process_frame
	var spec := EngineSpec.new()
	var p: Dictionary = Presets.PRESETS["kawasaki_ninja_300"]
	for key in p.keys():
		spec.set(key, p[key])
	var c := Cylinder.new()
	c.setup(spec.bore_mm, spec.stroke_mm, spec.compression_ratio, spec.reciprocating_kg(), spec.rod_over_crank_radius())
	for spark in [-20.0, -10.0, -5.0, 0.0, 5.0, 10.0]:
		for b in [15.0, 21.0, 30.0, 40.0]:
			var d := c._ccv_work_derivs(b, spark)
			var e15 := c._ccv_mean_stretch(0.15, b, spark)
			var e23 := c._ccv_mean_stretch(2.3, b, spark)
			print("spark=%5.1f b=%4.1f W0=%.4f W1=%.5f W2=%.6f eps15=%.4f eps23=%.4f" % [spark, b, d.x, d.y, d.z, e15, e23])
	quit(0)