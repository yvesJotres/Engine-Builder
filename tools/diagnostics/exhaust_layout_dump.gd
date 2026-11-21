extends SceneTree

# Deterministic geometry fingerprint of every shipped preset's exhaust layout (t_05f22338).
# Two build variants per preset: the no-ports default and the dyno-tool argument set. The hash
# covers every pipe's name/kind/cyl/feeders/loss and every point/radius at %.17g, so any float
# drift in the default (anchor-free) path shows up. Used to prove the anchor feature leaves
# anchor-free presets byte-identical: capture before the edit, compare after.
# Run: godot --headless --path . -s tools/diagnostics/exhaust_layout_dump.gd -- <out.json> [--full]

func _init() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("usage: exhaust_layout_dump.gd -- <out.json> [--full]")
		quit(2)
		return
	var full := args.has("--full")
	var hashes := {}
	var geometry := {}
	var ids := Presets.names()
	ids.sort()
	for id in ids:
		var spec := EngineSpec.new()
		for k in Presets.PRESETS[id]:
			spec.set(k, Presets.PRESETS[id][k])
		var a := ExhaustLayout.build(spec)
		var b := ExhaustLayout.build(spec, [], Vector3(0.0, 2.0, 0.0), Ground.Y, Vector3(0.0, 3.0, -5.95))
		hashes[id] = {"default": _fingerprint(a), "dyno_args": _fingerprint(b),
			"total_length_m_default": a.total_length_m(), "total_length_m_dyno_args": b.total_length_m()}
		if full:
			geometry[id] = {"default": _serialize(a), "dyno_args": _serialize(b)}
	var out := {"hashes": hashes}
	if full:
		out["geometry"] = geometry
	var f := FileAccess.open(args[0], FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t"))
	f.close()
	print("dumped %d presets -> %s" % [ids.size(), args[0]])
	quit(0)


func _serialize(layout: ExhaustLayout) -> Array:
	var pipes := []
	for p in layout.pipes:
		var pts := []
		for v in p.pts:
			pts.append(["%.17f" % v.x, "%.17f" % v.y, "%.17f" % v.z])
		var radii := []
		for r in p.radii:
			radii.append("%.17f" % r)
		pipes.append({"name": p.name, "kind": p.kind, "cyl": p.cyl, "feeders": p.feeders,
			"loss": "%.17f" % p.loss, "pts": pts, "radii": radii})
	return pipes


func _fingerprint(layout: ExhaustLayout) -> String:
	return JSON.stringify(_serialize(layout)).sha256_text()
