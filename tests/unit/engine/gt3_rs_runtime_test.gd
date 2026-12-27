extends SceneTree

# Runtime smoke for the GT3 RS preset: select it in the game, drive it under throttle, and check the boxer
# six's firing phases, the car's four wheels and finite engine numbers. No preset JSON edits.

func _init() -> void:
	await process_frame
	var library = EngineLibrary.get_instance()
	library._library = Presets.PRESETS
	library._ready = true
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main._panel._on_library_ready(Presets.PRESETS)
	var index: int = main._panel._preset_ids.find("porsche_911_gt3_rs")
	print("index: ", index, " has: ", main._panel._preset_ids.has("porsche_911_gt3_rs"))
	print("porsche keys: ", Presets.PRESETS.keys().filter(func(k): return "porsche" in String(k)))
	var ok := index >= 0
	if ok:
		main._panel._on_preset_selected(index)
	var selected := false
	var selected_frame := -1
	for frame in 900:
		await process_frame
		if main.spec.layout == "boxer" and main.spec.cylinders == 6:
			selected = true
			selected_frame = frame
			break
	print("after select: ", main.spec.layout, " / ", main.spec.cylinders, " / ", main._sim.rpm, " / id23: ", main._panel._preset_ids[23], " / frame ", selected_frame)
	ok = ok and selected

	ok = ok and main.spec.layout == "boxer"
	ok = ok and main.spec.cylinders == 6
	ok = ok and main._sim != null

	main._shift(true)
	for frame in 60:
		await process_frame

	for frame in 180:
		main._sim.step(1.0 / 60.0, main.spec, 0.0, true, frame < 60, false, false, 1.0)
	ok = ok and is_finite(main._sim.rpm) and main._sim.rpm > 0.0
	ok = ok and is_finite(main._sim.intake.pressure)
	ok = ok and main._sim.cylinders.size() == 6
	ok = ok and is_equal_approx(fposmod(main._sim.cylinders[3].phi - main._sim.cylinders[0].phi, 720.0), 360.0)
	ok = ok and is_equal_approx(fposmod(main._sim.cylinders[4].phi - main._sim.cylinders[1].phi, 720.0), 360.0)
	ok = ok and is_equal_approx(fposmod(main._sim.cylinders[5].phi - main._sim.cylinders[2].phi, 720.0), 360.0)
	ok = ok and main._car != null and main._car._wheels.size() == 4
	ok = ok and abs(main._sim.rpm - main.spec.idle_target_rpm) < 400.0
	print("idle in gear: ", main._sim.rpm, " rpm vs target ", main.spec.idle_target_rpm)
	var idle_rpm: float = main._sim.rpm

	var torque_sum := 0.0
	var minimum_rpm := INF
	var maximum_rpm := 0.0
	for frame in 600:
		main._sim.step(1.0 / 60.0, main.spec, 1.0, true, frame < 60, false, false, 1.0)
		torque_sum += main._sim.torque
		minimum_rpm = minf(minimum_rpm, main._sim.rpm)
		maximum_rpm = maxf(maximum_rpm, main._sim.rpm)
	ok = ok and is_finite(main._sim.rpm) and is_finite(main._sim.intake.pressure)
	ok = ok and main._sim.running
	ok = ok and maximum_rpm <= main.spec.redline_rpm * 1.05
	ok = ok and torque_sum > 0.0

	print("cyl count: ", main._sim.cylinders.size())
	print("phis: ", main._sim.cylinders[0].phi, " ", main._sim.cylinders[3].phi, " / ", main._sim.cylinders[1].phi, " ", main._sim.cylinders[4].phi, " / ", main._sim.cylinders[2].phi, " ", main._sim.cylinders[5].phi)
	print("idle target: ", main.spec.idle_target_rpm, " sim idle: ", main._sim._idle_speed, " lead: ", main._sim._idle_lead)
	print("idle rpm/pressure/running: ", idle_rpm, " / ", main._sim.intake.pressure, " / ", str(main._sim.running))
	print("GT3 idle %.0f rpm, %.1f kPa abs, running %s" % [idle_rpm, main._sim.intake.pressure / 1000.0, str(main._sim.running)])
	print("GT3 throttle %.0f-%.0f rpm, torque %.1f N-m, redline %.0f" % [minimum_rpm, maximum_rpm, torque_sum / 600.0, main.spec.redline_rpm])
	print("final rpm/pressure/running: ", main._sim.rpm, " / ", main._sim.intake.pressure, " / ", str(main._sim.running))
	print("checks: layout=", main.spec.layout == "boxer",
		" cyl=", main.spec.cylinders == 6,
		" wheels=", main._car._wheels.size() == 4,
		" ncyl=", main._sim.cylinders.size() == 6,
		" p1=", is_equal_approx(fposmod(main._sim.cylinders[3].phi - main._sim.cylinders[0].phi, 720.0), 360.0),
		" p2=", is_equal_approx(fposmod(main._sim.cylinders[4].phi - main._sim.cylinders[1].phi, 720.0), 360.0),
		" p3=", is_equal_approx(fposmod(main._sim.cylinders[5].phi - main._sim.cylinders[2].phi, 720.0), 360.0),
		" rpm=", is_finite(main._sim.rpm) and main._sim.rpm > 0.0,
		" pressure=", is_finite(main._sim.intake.pressure),
		" running=", main._sim.running,
		" maxrpm=", maximum_rpm <= main.spec.redline_rpm * 1.05,
		" torque=", torque_sum > 0.0)
	print("GT3 spec: ", main.spec.layout, " / ", main.spec.cylinders, " cyl / ", main._car._wheels.size(), " wheels")
	main.flush_rebuild()
	var layout: ExhaustLayout = main._build_exhaust_layout()
	print("DBG p3last=", layout.pipes[2].pts[-1], " col3first=", layout.pipes[3].pts[0], " p6last=", layout.pipes[10].pts[-1], " col11first=", layout.pipes[11].pts[0])
	print("EXHAUST DIAG")
	for i in layout.pipes.size():
		var p: ExhaustLayout.Pipe = layout.pipes[i]
		var gaps := ""
		for f in p.feeders:
			gaps += " f%d_gap=%.6f" % [f, p.pts[0].distance_to(layout.pipes[f].pts[-1])]
		print(i, " ", p.name, " | ", p.kind, " | first=", p.pts[0], " last=", p.pts[-1], " r0=", p.radii[0], " rN=", p.radii[-1], gaps)
	print("PORTS")
	for i in main._model.exhaust_ports().size():
		print(i, " ", main._model.exhaust_ports()[i])
	print("HEAD COVERS")
	for i in 6:
		var hc: Node3D = main._model.find_child("HeadCover%d" % (i + 1), true, false)
		if hc != null:
			print(i + 1, " pos=", hc.global_position, " aabb=", hc.global_transform * hc.get_aabb())
	print("EXHAUST MESHES")
	for child in main._exhaust.get_children():
		if child is MeshInstance3D:
			print(child.name, " pos=", child.global_position, " aabb=", child.global_transform * child.get_aabb())
	var gap_bad := ""
	var max_gap := 0.0
	for i in layout.pipes.size():
		var p := layout.pipes[i]
		for f in p.feeders:
			var g := p.pts[0].distance_to(layout.pipes[f].pts[-1])
			max_gap = maxf(max_gap, g)
			if p.kind == "tail" and layout.pipes[f].kind == "muffler":
				if g > 0.26:
					gap_bad += " tail_gap=%.6f " % g
			elif g > 0.001:
				gap_bad += " %s->%s gap=%.6f " % [layout.pipes[f].name, p.name, g]
	print("EXHAUST GAPS max=%.6f bad=%s" % [max_gap, gap_bad])
	ok = ok and gap_bad.is_empty()
	print("ok=", ok, " selected=", selected, " index=", index, " selected_frame=", selected_frame)
	print("RESULT: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)