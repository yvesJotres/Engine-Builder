extends SceneTree

# No car's exhaust pipe may run through the engine, the turbos or the driveline. The one intended contact is where a pipe
# meets a turbine housing at its inlet or takes the gas from its outlet.
# Run: godot --headless --path . -s res://tests/unit/model/pipe/car_exhaust_clip_test.gd

const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")

var _fails := 0


func _init() -> void:
	_run()


func _run() -> void:
	for id in Scene.all_ids():
		if Scene.spec_for(id).vehicle_type != "car":
			continue
		var built := await Scene.build(self, id)
		var roots: Array[Node] = [built.engine, built.exhaust, built.car]
		built.exhaust.name = "Exhaust"
		var scan: Dictionary = ClipCheck.scan(roots)
		var seen := 0
		for pair in scan.pairs:
			var a := String(pair.a)
			var b := String(pair.b)
			if _is_exhaust(a) != _is_exhaust(b):
				seen += 1
				print("FAIL %s: %.1f mm: %s / %s" % [id, pair.worst * 100.0, a, b])
		_fails += seen
		print("%s: %d exhaust clashes, %d parts checked" % [id, seen, scan.checked])
		built.world.free()
	quit(1 if _fails > 0 else 0)


func _is_exhaust(path: String) -> bool:
	return path.begins_with("Exhaust/") or path.contains("ExhaustDuct") or path.contains("TurbineInlet") # the duct off a turbine carries exhaust too
