extends SceneTree

# Impulse response of the exhaust pipe the sim actually builds: one short gas pulse into cylinder 1's port, then the tail volume flow.
# Peaks of its spectrum are the pipe's own resonances (quarter-wave tubes, chambers), with no firing lines in the way.
# Run: godot --headless -s tools/diagnostics/pipe_impulse.gd -- <preset_id> [key:value ...]   (key:value overrides spec fields, e.g. muffler_length_mm:700)
# Prints the resonance peaks and writes user://pipe_impulse.f32 (44.1 kHz tail flow).
func _init() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var id: String = args[0] if args.size() > 0 else "kawasaki_ninja_300"
	var spec := EngineSpec.new()
	for k in Presets.PRESETS[id]:
		spec.set(k, Presets.PRESETS[id][k])
	var loss_scale := 1.0
	for a in args.slice(1):
		if String(a).begins_with("lossx:"):
			loss_scale = String(a).substr(6).to_float() # scales every pipe's friction/absorption loss, to see how much ringing the losses leave
			continue
		var kv := String(a).split(":", true, 1)
		var old: Variant = spec.get(kv[0])
		spec.set(kv[0], kv[1].to_float() if typeof(old) == TYPE_FLOAT else (int(kv[1]) if typeof(old) == TYPE_INT else kv[1]))
	var layout := ExhaustLayout.build(spec)
	for p in layout.pipes:
		p.loss *= loss_scale
	var ex := ExhaustNative.new() # the solver the sim runs (engine_sim.gd builds it the same way)
	ex.build(layout.to_native_dict())
	var total_m := 0.0
	for p in layout.pipes:
		for i in range(1, p.pts.size()):
			total_m += p.pts[i].distance_to(p.pts[i - 1]) / Units.M_TO_SCENE
	var out := PackedFloat32Array()
	var dt := 1.0 / 44100.0 / 4.0
	var steps := int(0.9 / dt)
	for s in steps:
		ex.apply_valve(0, 0.05 if s < 4 else 0.0, 0.05 * 1.0e6 if s < 4 else 0.0) # ~1 ms... 4 quarter-sample steps, a short puff
		ex.advance(dt)
		if s % 64 == 63:
			out.append_array(ex.take_flow())
	print("PIPE_LEN_M ", snappedf(total_m, 0.001), " samples ", out.size())
	var fa := FileAccess.open("user://pipe_impulse.f32", FileAccess.WRITE)
	fa.store_buffer(out.to_byte_array())
	fa.close()
	quit()
