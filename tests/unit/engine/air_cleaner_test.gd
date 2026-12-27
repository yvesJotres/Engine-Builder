extends SceneTree

# Every bike with a referenced layout breathes through an air cleaner that its intake mouths reach.

const PROFILES := ["top_front", "top_side", "rear_panel", "rear_round"]

var _fails := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var built := 0
	for id in Presets.PRESETS:
		var profile := str(Presets.oe_parts(id).get("air_cleaner", ""))
		if profile not in PROFILES:
			continue
		built += 1
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		var model := EngineModel.new()
		root.add_child(model)
		model.build(spec, id)
		await process_frame
		var box := model.get_node_or_null("AirCleaner") as Node3D
		var ok := box != null and box.get_node_or_null("Element") != null and box.get_node_or_null("Inlet") != null
		ok = ok and model.get_node_or_null("ThrottleRack/Clamp0_1") != null
		if ok and profile.begins_with("top_"):
			var bounds: AABB = model._airbox_bounds.grow(0.02)
			for mouth: Vector3 in model._intake_mouths:
				ok = ok and bounds.has_point(mouth)
		elif ok:
			ok = model.get_node_or_null("IntakeBoot") != null and model._airbox_bounds.size == Vector3.ZERO
		if not ok:
			_fails += 1
			print("FAIL ", id)
		model.free()
	if built == 0:
		_fails += 1
		print("FAIL no preset names an air cleaner")
	print("RESULT: ", "PASS" if _fails == 0 else "FAIL %d" % _fails)
	quit(mini(_fails, 1))
