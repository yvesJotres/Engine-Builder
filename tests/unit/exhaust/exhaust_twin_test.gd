extends SceneTree

# A six-cylinder bike carries a system down each side (6 into 2, as on the Honda CBX): two outlets fed by three cylinders
# each, both of them heard by the GDScript and native solvers.
# Run: godot --headless --path . -s tests/unit/exhaust/exhaust_twin_test.gd
const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")
const DT := 1.0 / 3600.0

var failures := 0


func _init() -> void:
	await process_frame
	var built: Dictionary = await Scene.build(self, "i6_bike")
	var layout: ExhaustLayout = built.layout
	var spec: EngineSpec = built.spec
	var tails := layout.pipes.filter(func(p): return p.kind == "tail")
	_check(tails.size() == 2, "two outlets, got %d" % tails.size())
	if tails.size() == 2:
		_check(tails[0].pts[-1].x * tails[1].pts[-1].x < 0.0, "one outlet on each side")
	var per_outlet := {}
	for cyl in spec.cylinders:
		var index := -1
		for i in layout.pipes.size():
			if layout.pipes[i].cyl == cyl:
				index = i
		var moved := true
		while moved:
			moved = false
			for i in layout.pipes.size():
				if index in layout.pipes[i].feeders:
					index = i
					moved = true
					break
		per_outlet[index] = per_outlet.get(index, 0) + 1
		_heard(layout, cyl, "six")
	_check(per_outlet.values() == [3, 3], "three cylinders into each outlet, got %s" % [per_outlet.values()])
	spec.exhaust_outlets = "single"
	_check(not ExhaustLayout.twin_outlets(spec), "single overrides auto")
	await _stacked()
	print("exhaust_twin_test: %s" % ("PASSED" if failures == 0 else "FAILED (%d problems)" % failures))
	quit(0 if failures == 0 else 1)


# This cylinder alone must be audible, whichever way its gas goes.
func _heard(layout: ExhaustLayout, cyl: int, bike: String) -> void:
	for solver in ["gd", "native"]:
		var gas: Object = ExhaustGas.new() if solver == "gd" else ClassDB.instantiate("ExhaustNative")
		if solver == "gd":
			gas.build(layout)
		else:
			gas.build(layout.to_native_dict())
		var peak := 0.0
		for s in 200:
			var mdot := 0.02 if s < 30 else 0.0
			gas.apply_valve(cyl, mdot, mdot * 6.0e5)
			gas.advance(DT)
			peak = maxf(peak, absf(gas.tail_volume_flow()))
		_check(peak > 1.0e-4, "%s, %s: cylinder %d is silent (peak %s m3/s)" % [bike, solver, cyl + 1, peak])


# The Sportster: two separate systems, both down the right side, the rear cylinder's silencer above the front's.
func _stacked() -> void:
	var built: Dictionary = await Scene.build(self, "harley_sportster_883")
	var tails: Array = built.layout.pipes.filter(func(p): return p.kind == "tail")
	_check(tails.size() == 2, "Sportster: two outlets, got %d" % tails.size())
	if tails.size() == 2:
		_check(tails[0].pts[-1].x < 0.0 and tails[1].pts[-1].x < 0.0, "Sportster: both outlets on the right")
		var rear: int = 0 if built.engine.exhaust_ports()[0].z < built.engine.crank_position().z else 1
		var high: int = 0 if tails[0].pts[-1].y > tails[1].pts[-1].y else 1
		_check(high == rear, "Sportster: the rear cylinder's silencer is the upper one")
	var report := ExhaustClearance.flow_report(built.layout)
	_check(report.tangles.is_empty(), "Sportster: pipes touch: %s" % [report.tangles])
	built = await Scene.build(self, "ducati_panigale_v4")
	report = ExhaustClearance.flow_report(built.layout)
	_check(report.tangles.is_empty(), "Panigale: pipes touch: %s" % [report.tangles])
	_check(report.joint_deg < 50.0, "Panigale: sharp join %d deg at %s" % [report.joint_deg, report.joint_at])
	# the stock box silencer: a pair of headers into each of two collectors, both ending in the box
	var spec: EngineSpec = built.spec
	for cat in [true, false]:
		spec.catalytic_converter = cat
		var layout := ExhaustLayout.build(spec, built.engine.exhaust_ports(), built.engine.crank_position(), Ground.Y, built.drivetrain.rear_axle,
				built.engine.exhaust_port_directions(), built.drivetrain._rear_axle_span)
		var bricks := layout.pipes.filter(func(p): return p.kind == "catalyst").size()
		_check(bricks == (2 if cat else 0), "Panigale: %d catalysts, fitted %s" % [bricks, cat])
		_check(layout.pipes.filter(func(p): return p.socket_radius > 0.0 and p.feeders.size() == 2).size() == 2, "Panigale: two pairs")
		built.layout = layout
		var clips := Scene.clips(built)
		_check(clips.is_empty(), "Panigale: catalyst %s clips %s" % [cat, clips])
		for cyl in 4:
			_heard(layout, cyl, "Panigale")


func _check(ok: bool, what: String) -> void:
	if not ok:
		print("FAIL " + what)
		failures += 1
