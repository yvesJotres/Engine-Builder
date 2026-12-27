extends SceneTree

# The oil filter cover (oil_system.gd) clears the exhaust pipes and the ground, and the pump's chain sprockets turn with the crank.
# Run: godot --headless --path . -s res://tests/unit/engine/oil_system_test.gd

var _fails := 0

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	for id in Presets.PRESETS:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		var model = load("res://scripts/model/engine/engine_model.gd").new()
		root.add_child(model)
		await model.build(spec, id)
		var cup: Node3D = model.get_node_or_null("OilFilterHousing")
		var wet: bool = spec.vehicle_type != "car" and model.has_node("OilPan")
		if wet and (cup == null) != (id == "ducati_panigale_v4"):
			printerr("FAIL %s: filter presence" % id)
			_fails += 1
		var wheel: Node3D = model.get_node_or_null("OilDriveSprocket0")
		if wheel:
			model.update_crank(90.0)
			if is_zero_approx(wheel.rotation.x):
				printerr("FAIL %s: pump sprocket does not turn" % id)
				_fails += 1
		if cup:
			var layout := ExhaustLayout.build(spec, model.exhaust_ports(), model.crank_position(), Ground.Y, Vector3(0, 0.5, -3), model.exhaust_port_directions())
			var cover := cup.get_node("OilFilterCover") as MeshInstance3D
			var cyl := cover.mesh as CylinderMesh
			var inv: Transform3D = cover.global_transform.affine_inverse()
			var gap := 9.0
			for pipe in layout.pipes:
				for i in pipe.pts.size() - 1:
					for t in 9:
						var q: Vector3 = inv * pipe.pts[i].lerp(pipe.pts[i + 1], t / 8.0)
						var d := Vector2(maxf(Vector2(q.x, q.z).length() - cyl.top_radius, 0.0), maxf(absf(q.y) - cyl.height * 0.5 - 0.04, 0.0)).length()
						gap = minf(gap, d - pipe.radii[i])
			var low: float = (cover.global_transform * Vector3(0, -cyl.height, 0)).y
			if gap < 0.0 or low < Ground.Y:
				printerr("FAIL %s: filter gap=%.3f above_ground=%.3f" % [id, gap, low - Ground.Y])
				_fails += 1
		model.free()
	print("PASS oil_system_test" if _fails == 0 else "FAIL oil_system_test %d" % _fails)
	quit(1 if _fails > 0 else 0)
