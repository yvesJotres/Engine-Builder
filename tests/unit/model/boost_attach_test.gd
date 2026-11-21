extends SceneTree

# Boosted engines get drawn forced-induction hardware; others do not. The turbo is marked a placeholder (only the catalogue Garrett shape
# exists), a blower is drawn only for the H2R, and update_boost turns the wheels.
# Run: godot --headless --path . -s res://tests/unit/model/boost_attach_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _model(id: String) -> EngineModel:
	var spec := EngineSpec.new()
	for k in Presets.PRESETS[id]:
		spec.set(k, Presets.PRESETS[id][k])
	var m := EngineModel.new()
	root.add_child(m)
	m.build(spec, id)
	return m


func _init() -> void:
	await process_frame
	for id in ["bugatti_centodieci", "amg_m276_v6", "amg_v6_w17", "m276_de30la"]:
		var m := _model(id)
		check(m._boost != null and m._boost.name == "TurboSet" and m._boost.get_child_count() >= 1 and m._boost.get_child(0).has_meta("visual_placeholder"), "%s: a turbo placeholder must be drawn" % id)
		var w := m._boost.get_child(0).get_node("compressor_wheel") as Node3D
		var before := w.rotation
		m.update_boost(5000.0, 3000.0, 0.01)
		check(w.rotation != before, "%s: the wheel must follow the shaft speed" % id)
		var still := w.rotation
		m.update_boost(0.0, 3000.0, 0.01)
		check(w.rotation == still, "%s: no shaft speed, no spin" % id)
		m.queue_free()
	check(_model("amg_m276_v6")._boost.get_child_count() == 2, "a twin-bank V6 draws one turbo per bank")
	# seating on the exhaust: each turbine inlet lands on the start of its pipe and the gas leaves along that pipe
	var tm := _model("amg_m276_v6")
	var layout := ExhaustLayout.new()
	var starts := [Vector3(-1.0, -1.5, -2.0), Vector3(1.0, -1.5, -2.0)]
	for i in 2:
		var s: Vector3 = starts[i]
		layout.pipes.append(ExhaustLayout._pipe("secondary %d" % (i + 1), "secondary", PackedVector3Array([s, s + Vector3(0.0, 0.0, -0.7), s + Vector3(0.0, 0.0, -1.4)]), 0.2))
	tm.place_boost_on_exhaust(layout)
	for i in 2:
		var turbo := tm._boost.get_child(i) as Node3D
		var world: Transform3D = tm.transform * turbo.transform
		var inlet: Vector3 = turbo.get_meta("turbine_inlet")
		check((world * inlet).distance_to(starts[i]) < 0.001, "turbo %d: turbine inlet must sit on the pipe start, off by %.4f" % [i, (world * inlet).distance_to(starts[i])])
		var out: Vector3 = (world.basis * (turbo.get_meta("turbine_exit_dir") as Vector3)).normalized()
		check(out.distance_to(Vector3(0.0, 0.0, -1.0)) < 0.001, "turbo %d: the gas must leave along the pipe, got %s" % [i, str(out)])
	# the compressed-air loop: compressor outlet -> intercooler -> throttle, drawn as pipes; a cooler only when the spec has one
	var lm := _model("bugatti_centodieci") # has a cooler
	lm.place_boost_on_exhaust(layout)
	var loop := lm.get_node_or_null("ChargeLoop")
	check(loop != null and loop.get_node_or_null("Intercooler") != null, "a spec with a cooler draws it in the charge loop")
	check(loop != null and loop.get_node_or_null("CoolerToThrottle") != null and loop.get_node_or_null("ToCooler0") != null, "pipes run turbo -> cooler -> throttle")
	lm.queue_free()
	var nm := _model("amg_v6_w17")
	nm._spec.intercooler_effectiveness = 0.0
	nm.place_boost_on_exhaust(layout)
	var nloop := nm.get_node_or_null("ChargeLoop")
	check(nloop != null and nloop.get_node_or_null("Intercooler") == null and nloop.get_node_or_null("ToThrottle0") != null, "no cooler: the pipe runs straight from the compressor to the throttle")
	nm.queue_free()
	tm.queue_free()
	var h2r := _model("kawasaki_h2r")
	check(h2r._boost != null and h2r._boost.name == "CentrifugalBlower", "the H2R draws its blower")
	var imp := h2r._boost.get_node("impeller") as Node3D
	var rot := imp.rotation
	h2r.update_boost(0.0, 5000.0, 0.01)
	check(imp.rotation != rot, "the blower turns with the crank")
	h2r.queue_free()
	for id in ["honda_v3r900", "honda_cbr1000rr_r_2020"]:
		if Presets.PRESETS.has(id):
			var m := _model(id)
			check(m._boost == null, "%s has no turbo or blower to draw" % id)
			m.queue_free()
	print("boost_attach_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(1 if _fails > 0 else 0)
