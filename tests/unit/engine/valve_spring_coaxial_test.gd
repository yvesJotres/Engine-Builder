extends SceneTree

# Every valve spring sits coaxial with its own valve and leans the same way, on every bank, whatever the layout or
# archetype (the t_8df973b9 bug: a helix mirrored the wrong way per bank drew a spring beside its valve, not around it).
# Checked at rest, mid-lift and at peak lift, because the valve moves and the spring must follow it.
# Run: godot --headless -s tests/unit/engine/valve_spring_coaxial_test.gd (exit code 1 on failure)

const TOL := 1e-4 # scene units
var _fails := 0
var _checked := 0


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
		var model := EngineModel.new()
		root.add_child(model)
		model.build(spec, id)
		for angle in [0.0, 90.0, 180.0, 360.0]:
			model.update_crank(angle)
			for i in model._valves.size():
				var v: Dictionary = model._valves[i]
				for s in v.springs:
					var spring: Node3D = s.node
					var axis: Vector3 = v.axis.normalized()
					var offset: Vector3 = spring.position - v.node.position
					var off_axis := (offset - axis * offset.dot(axis)).length()
					var spring_axis := spring.basis.x.normalized()
					_checked += 1
					check(off_axis < TOL, "%s valve %d @%d: spring centre %.5f off its valve axis" % [id, i, angle, off_axis])
					check(absf(spring_axis.dot(axis)) > 1.0 - TOL, "%s valve %d @%d: spring axis not parallel to its valve (dot %.5f)" % [id, i, angle, spring_axis.dot(axis)])
		model.free()
	print("springs checked: %d" % _checked)
	print("RESULT: ", "PASS" if _fails == 0 and _checked > 0 else "FAIL")
	quit(0 if _fails == 0 and _checked > 0 else 1)
