extends SceneTree

# Dyno pulls over a grid of header lengths and bores, on the exhaust as fitted to the bike. The primaries keep their shape: every
# length is scaled, so a bend keeps its angle and its radius grows with it. It does not check that a longer header fits the bike.
# Run: godot --headless --path . -s res://tools/diagnostics/header_sweep.gd -- <preset_id> <out.csv> <lengths> <bores>
# lengths and bores are comma-separated multiples of the stock header, such as 0.8,1.0,1.2. Graph: tools/diagnostics/header_sweep.py

const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")


func _init() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var built: Dictionary = await Scene.build(self, args[0])
	var layout: ExhaustLayout = built.layout
	var headers: Array[ExhaustLayout.Pipe] = []
	var stock := []
	for pipe in layout.pipes:
		if pipe.kind == "primary":
			headers.append(pipe)
			stock.append([pipe.pts.duplicate(), pipe.radii.duplicate()])
	var file := FileAccess.open(args[1], FileAccess.WRITE)
	file.store_line("length_x,bore_x,length_mm,bore_mm,rpm,torque_nm,hp")
	for length_x in args[2].split_floats(","):
		for bore_x in args[3].split_floats(","):
			var length := 0.0
			for i in headers.size():
				var pts: PackedVector3Array = stock[i][0].duplicate()
				var radii: PackedFloat32Array = stock[i][1].duplicate()
				for k in pts.size():
					pts[k] *= length_x
					radii[k] *= bore_x
				headers[i].pts = pts
				headers[i].radii = radii
				length += headers[i].length_m() * 1000.0 / headers.size()
			var spec := DynoRunner.spec_for(args[0])
			var sim := EngineSim.new()
			sim.fuel.set_kind(spec.fuel)
			sim.audio_enabled = false
			sim.set_audio_layout(layout, spec.cylinders)
			var dyno := DynoTest.new()
			dyno.reference_id = args[0]
			dyno.start(spec, sim)
			var frames := 0
			while dyno.active() and frames < DynoRunner.MAX_FRAMES:
				dyno.advance(DynoRunner.DT, sim, spec, 1.0, true)
				frames += 1
			for p in dyno.result().curve:
				file.store_line("%.3f,%.3f,%.0f,%.1f,%.0f,%.2f,%.2f" % [length_x, bore_x, length, headers[0].radii[0] * 200.0, p.rpm, p.torque, p.hp])
			file.flush()
			print("length x%.2f (%.0f mm), bore x%.2f: %d points, %d frames" % [length_x, length, bore_x, dyno.result().curve.size(), frames])
	quit()
