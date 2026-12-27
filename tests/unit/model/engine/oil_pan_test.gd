extends SceneTree

# Every wet-sump four-stroke has an OilPan under its crankcase; two-strokes (no sump) and the dry-sump Bugatti W16 do not.
# Run: godot --headless --path . -s res://tests/unit/model/engine/oil_pan_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	for id in Presets.PRESETS:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		var engine := EngineModel.new()
		root.add_child(engine)
		engine.build(spec, id)
		var pan := engine.get_node_or_null("OilPan") as Node3D
		var expected: bool = spec.stroke_type != "two_stroke" and not Presets.oe_parts(id).get("dry_sump", false)
		check((pan != null) == expected, "%s: oil pan %s, expected %s" % [id, "present" if pan != null else "absent", "present" if expected else "absent"])
		if pan != null:
			check(pan.position.y < engine.crank_position().y, "%s: the pan hangs below the crank" % id)
		engine.free()
	print("PASS oil_pan_test" if _fails == 0 else "FAIL oil_pan_test %d" % _fails)
	quit(1 if _fails > 0 else 0)
