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


# The H2R blower against its references: 6 + 6 blades, eye on the rider's left (+X), behind the cylinders and above the gearbox, 9.2 : 1
# gearing, a 6 litre chamber that holds the funnel mouths and the end of the duct.
func _check_h2r_layout(m: EngineModel) -> void:
	var b := m.boost_model
	var imp := b.get_node("impeller") as Node3D
	var full := 0
	for i in BoostHardware.BLOWER_BLADES:
		if (imp.get_node("blade_%d" % i) as MeshInstance3D).mesh.get_aabb().end.x > 0.69 * 0.42 - 0.001:
			full += 1
	check(full == 6, "six of the twelve blades reach the eye, got %d" % full)
	check(b.global_transform.basis.x.distance_to(Vector3.RIGHT) < 0.001, "the shaft is level across the bike, inlet on the left")
	var gearbox := GearboxModel.mainshaft_position(m.crank_position(), m._spec)
	check(b.global_position.z < m.crank_position().z and b.global_position.y - 0.6 > gearbox.y + GearboxModel.main_tip_radius(m._spec), "the blower is behind the cylinders and clear of the gears")
	var shell := b.get_node("IntakeChamber/shell") as MeshInstance3D
	var volume := 0.0
	var v := shell.mesh.get_faces()
	for i in range(0, v.size(), 3):
		volume += v[i].dot(v[i + 1].cross(v[i + 2])) / 6.0
	check(absf(absf(volume) - 6.0) < 0.06, "the chamber holds 6 litres, got %.2f" % absf(volume))
	var inside := shell.global_transform.affine_inverse()
	for mouth in m._intake_mouths:
		check(shell.mesh.get_aabb().has_point(inside * (m.global_transform * mouth)), "funnel mouth %s opens into the chamber" % str(mouth))
	check(shell.mesh.get_aabb().has_point(inside * (b.global_transform * (b.get_meta("duct_end") as Vector3))), "the blower's duct ends in the chamber")
	# the drawn drive: the ring turns backward at 1/8 of the impeller, so the crank's 1.15 step gear and this planetary make 9.2
	var drive := b.get_node("drive_shaft") as Node3D
	var a0 := drive.rotation.x
	var i0 := imp.rotation.x
	BoostHardware.spin(b, 10.0, 0.05)
	check(m._rotation_direction == signf(angle_difference(i0, imp.rotation.x)), "the crank, reversed by the step gear and by the held-carrier planetary, turns the impeller its own way")
	var ratio := angle_difference(i0, imp.rotation.x) / angle_difference(a0, drive.rotation.x)
	check(absf(ratio + BoostHardware.PLANETARY) < 0.01, "impeller : ring is -8, got %.3f" % ratio)


func _init() -> void:
	await process_frame
	for id in ["bugatti_centodieci", "amg_m276_v6", "amg_v6_w17", "m276_de30la"]:
		var m := _model(id)
		check(m.boost_model != null and m.boost_model.name == "TurboSet" and m.boost_model.get_child_count() >= 1 and m.boost_model.get_child(0).has_meta("visual_placeholder"), "%s: a turbo placeholder must be drawn" % id)
		var w := m.boost_model.get_child(0).get_node("compressor_wheel") as Node3D
		var before := w.rotation
		m.update_boost(5000.0, 3000.0, 0.01)
		check(w.rotation != before, "%s: the wheel must follow the shaft speed" % id)
		var still := w.rotation
		m.update_boost(0.0, 3000.0, 0.01)
		check(w.rotation == still, "%s: no shaft speed, no spin" % id)
		m.queue_free()
	check(_model("amg_m276_v6").boost_model.get_child_count() == 2, "a twin-bank V6 draws one turbo per bank")
	# seating on the exhaust: each turbine inlet lands on the start of its pipe and the gas leaves along that pipe
	var tm := _model("amg_m276_v6")
	var layout := ExhaustLayout.new()
	var starts := [Vector3(-1.0, -1.5, -2.0), Vector3(1.0, -1.5, -2.0)]
	for i in 2:
		var s: Vector3 = starts[i]
		layout.pipes.append(ExhaustLayout._pipe("secondary %d" % (i + 1), "secondary", PackedVector3Array([s, s + Vector3(0.0, 0.0, -0.7), s + Vector3(0.0, 0.0, -1.4)]), 0.2))
	tm.place_boost_on_exhaust(layout)
	for i in 2:
		var turbo := tm.boost_model.get_child(i) as Node3D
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
	check(h2r.boost_model != null and h2r.boost_model.name == "CentrifugalBlower", "the H2R draws its blower")
	var imp := h2r.boost_model.get_node("impeller") as Node3D
	var rot := imp.rotation
	h2r.update_boost(0.0, 5000.0, 0.01)
	check(imp.rotation != rot, "the blower turns with the crank")
	_check_h2r_layout(h2r)
	# a rebuild (every panel change) must leave a blower that still turns: Godot renames the new node while the old one waits to be freed
	h2r.build(h2r._spec, "kawasaki_h2r")
	var again := h2r.boost_model.get_node("impeller") as Node3D
	rot = again.rotation
	h2r.update_boost(0.0, 5000.0, 0.01)
	check(again.rotation != rot, "the blower still turns after a rebuild")
	h2r.queue_free()
	var rebuilt := _model("amg_m276_v6")
	rebuilt.build(rebuilt._spec, "amg_m276_v6")
	rebuilt.place_boost_on_exhaust(layout)
	check(rebuilt.get_node_or_null("ChargeLoop") != null, "the turbos are still seated and piped after a rebuild")
	rebuilt.queue_free()
	# Bugatti W16 (photo): compressor inlets face outboard. F1 car (2022 regulations 5.1.4): one turbo, on the centre line, along the crank
	var w16 := _model("bugatti_centodieci")
	w16.place_boost_on_exhaust(layout)
	for i in 2:
		var eye: Vector3 = (w16.transform * (w16.boost_model.get_child(i) as Node3D).transform).basis.x
		check(absf(eye.x) > 0.999 and signf(eye.x) == signf(starts[i].x - w16.crank_position().x), "Bugatti turbo %d: the compressor faces outboard, got %s" % [i, str(eye)])
	w16.queue_free()
	var f1 := _model("amg_v6_w17")
	var car := CarModel.new() # the real car layout: its crank lies along the car
	root.add_child(car)
	car.build(f1._spec, Ground.Y, f1)
	f1.place_boost_on_exhaust(ExhaustLayout.build(f1._spec, f1.exhaust_ports(), f1.crank_position(), Ground.Y, car.rear_axle, f1.exhaust_port_directions(), 0.0, car))
	check(f1.boost_model.get_child_count() == 1, "an F1 car has one turbo")
	var shaft: Transform3D = f1.transform * (f1.boost_model.get_child(0) as Node3D).transform
	var along := f1.transform.basis.x.normalized()
	var off := shaft.origin - f1.crank_position()
	off -= along * off.dot(along) + Vector3.UP * off.y
	check(off.length() < 0.25 and absf(shaft.basis.x.dot(along)) > 0.999, "the F1 turbo is within 25 mm of the centre line, along the crank")
	car.queue_free()
	f1.queue_free()
	for id in ["honda_v3r900", "honda_cbr1000rr_r_2020"]:
		if Presets.PRESETS.has(id):
			var m := _model(id)
			check(m.boost_model == null, "%s has no turbo or blower to draw" % id)
			m.queue_free()
	print("boost_attach_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(1 if _fails > 0 else 0)
