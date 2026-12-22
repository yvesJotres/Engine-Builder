extends SceneTree

func _init() -> void:
	var spec := EngineSpec.new()
	var lengths := []
	for style in ["stock", "sport", "short"]:
		spec.muffler_style = style
		var layout := ExhaustLayout.build(spec)
		var muffler = null
		var tail = null
		for pipe in layout.pipes:
			if pipe.kind == "muffler": muffler = pipe
			if pipe.kind == "tail": tail = pipe
		assert(muffler != null and tail != null)
		# The outlet pipe is recessed into the canister so the mouth has depth (TAIL_RECESS, 2.5 cm), so its mouth sits
		# inside the can's end face instead of flush with it. Assert the recess is the declared one, and that the tailpipe
		# is still wired onto the muffler it slides into.
		var recess: float = muffler.pts[-1].distance_to(tail.pts[0])
		assert(is_equal_approx(recess, ExhaustLayout.TAIL_RECESS))
		assert(tail.feeders.size() == 1 and layout.pipes[tail.feeders[0]] == muffler)
		lengths.append(muffler.length_m())
		var visual := Exhaust.new()
		root.add_child(visual)
		visual.build(layout)
		assert(visual.get_child_count() > 0)
		visual.free()
	assert(lengths[0] > lengths[1] and lengths[1] > lengths[2])
	# every muffler type builds, draws and stays one line to the outlet; each has its own gas path
	var gas := {}
	for style in ExhaustLayout.CANS:
		spec.muffler_style = style
		var layout := ExhaustLayout.build(spec)
		var can := layout.pipes[-2]
		assert(can.kind == "muffler" and can.style == style and layout.pipes[-1].kind == "tail")
		assert(layout.pipes[-1].feeders == [layout.pipes.size() - 2])
		assert(can.outer_radii().size() == can.pts.size() and can.radii.size() == can.pts.size())
		gas["%s %.3f %.6f" % [can.radii, can.length_m(), can.area_m2()]] = true
		var visual := Exhaust.new()
		root.add_child(visual)
		visual.build(layout)
		assert((visual.get_node_or_null("MufflerHanger") == null) == (style in ExhaustLayout.CANLESS))
		visual.free()
	assert(gas.size() == ExhaustLayout.CANS.size())
	spec.stroke_type = "two_stroke"
	spec.muffler_style = "stock"
	var stock := ExhaustLayout.build(spec).total_length_m()
	spec.muffler_style = "short"
	assert(is_equal_approx(stock, ExhaustLayout.build(spec).total_length_m()))
	print("exhaust_options_test: PASS")
	quit()
