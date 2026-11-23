extends SceneTree

# Writes the exhaust layout the sim builds (pipe lengths, radius profiles, losses, feeders) as JSON, so an acoustic model outside the engine can use the real geometry.
# Run: godot --headless -s tools/diagnostics/dump_pipe_dims.gd -- <preset_id> <out.json> [key:value ...]   (key:value overrides spec fields, e.g. muffler_length_mm:700)
func _init() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var id: String = args[0]
	var spec := EngineSpec.new()
	for k in Presets.PRESETS[id]:
		spec.set(k, Presets.PRESETS[id][k])
	for a in args.slice(2):
		var kv := String(a).split(":", true, 1)
		var old: Variant = spec.get(kv[0])
		spec.set(kv[0], kv[1].to_float() if typeof(old) == TYPE_FLOAT else (int(kv[1]) if typeof(old) == TYPE_INT else kv[1]))
	var layout := ExhaustLayout.build(spec)
	var pipes := []
	for p in layout.pipes:
		var L := 0.0
		for i in range(1, p.pts.size()):
			L += p.pts[i].distance_to(p.pts[i - 1])
		var radii := []
		for r in p.radii if "radii" in p else []:
			radii.append(r / Units.M_TO_SCENE)
		pipes.append({"kind": p.kind, "length_m": L / Units.M_TO_SCENE, "radii_m": radii, "loss": p.loss, "feeders": Array(p.feeders), "cyl": p.cyl})
	var f := FileAccess.open(args[1], FileAccess.WRITE)
	f.store_string(JSON.stringify({"preset": id, "pipes": pipes}))
	f.close()
	print("PIPES_DUMPED ", pipes.size())
	quit()
