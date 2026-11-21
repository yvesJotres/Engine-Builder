extends SceneTree

# Prints the exhaust layout the sim builds for a preset: each pipe's length, bore and loss, and the path length from each cylinder to the tail.
# Run: godot --headless --path . -s tools/diagnostics/probe_exhaust_layout.gd -- kawasaki_ninja_300


func _init() -> void:
	var preset_id: String = OS.get_cmdline_user_args()[0]
	var spec := DynoRunner.spec_for(preset_id)
	var layout := ExhaustLayout.build(spec)
	print("preset %s header '%s' primary %.1f mm muffler '%s'" % [preset_id, spec.header, spec.header_primary_mm, spec.muffler_style])
	for i in layout.pipes.size():
		var p: ExhaustLayout.Pipe = layout.pipes[i]
		print("pipe %d cyl %d feeders %s length %.3f m area %.2f cm2 loss %.2f" % [i, p.cyl, str(p.feeders), p.length_m(), p.area_m2() * 1e4, p.loss])
	quit(0)
