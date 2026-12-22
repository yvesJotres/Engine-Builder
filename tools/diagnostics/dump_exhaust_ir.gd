extends SceneTree

# Writes the exhaust impulse response the sim builds for a preset (after the geometry modification, normalised by sum-abs) as raw float32, for offline filter design.
# Run: godot --headless --path . -s tools/diagnostics/dump_exhaust_ir.gd -- kawasaki_ninja_300 out.f32


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var spec := DynoRunner.spec_for(args[0])
	var layout := ExhaustLayout.build(spec)
	var ir := preload("res://tools/diagnostics/audio_lab/legacy_ir.gd")._load_ir(spec, layout)
	var file := FileAccess.open(args[1], FileAccess.WRITE)
	file.store_buffer(ir.to_byte_array())
	file.close()
	print("IR taps %d" % ir.size())
	quit(0)
