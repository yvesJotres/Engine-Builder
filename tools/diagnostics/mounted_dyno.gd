extends SceneTree

# A dyno pull with the exhaust as fitted to the bike. dyno_attempt.gd and the calibration runs use the layout built without a
# chassis, so a change to the mounted routing does not show there.
# Run: godot --headless --path . -s res://tools/diagnostics/mounted_dyno.gd -- <preset_id> <out.csv>

const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")


func _init() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var built: Dictionary = await Scene.build(self, args[0])
	var spec := DynoRunner.spec_for(args[0])
	var sim := EngineSim.new()
	sim.fuel.set_kind(spec.fuel)
	sim.audio_enabled = false
	sim.set_audio_layout(built.layout, spec.cylinders)
	var dyno := DynoTest.new()
	dyno.reference_id = args[0]
	dyno.start(spec, sim)
	var frames := 0
	while dyno.active() and frames < DynoRunner.MAX_FRAMES:
		dyno.advance(DynoRunner.DT, sim, spec, 1.0, true)
		frames += 1
	var file := FileAccess.open(args[1], FileAccess.WRITE)
	file.store_line("rpm,torque_nm,hp")
	for p in dyno.result().curve:
		file.store_line("%.0f,%.2f,%.2f" % [p.rpm, p.torque, p.hp])
	print("%s: %d points, %d frames" % [args[0], dyno.result().curve.size(), frames])
	quit()
