extends SceneTree

# catalytic_converter = false is an aftermarket full system: no catalyst canister and none of its loss, the mid pipe runs straight on from
# the collector, and the layout stays one connected line to the outlet. The default (true) is unchanged.
# Run: godot --headless --path . -s res://tests/unit/exhaust/catalyst_option_test.gd

const PRESETS := ["kawasaki_ninja_300", "kawasaki_zx25r", "honda_cbr150r"]

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _spec(id: String, cat: bool) -> EngineSpec:
	var spec := EngineSpec.new()
	var p: Dictionary = Presets.PRESETS[id]
	for key in p.keys():
		spec.set(key, p[key])
	spec.catalytic_converter = cat
	return spec


func _count(layout: ExhaustLayout, kind: String) -> int:
	var n := 0
	for pipe in layout.pipes:
		if pipe.kind == kind:
			n += 1
	return n


func _init() -> void:
	for id in PRESETS:
		var with_cat := ExhaustLayout.build(_spec(id, true))
		var without := ExhaustLayout.build(_spec(id, false))
		check(_count(with_cat, "catalyst") == 1, "%s: the default layout has its catalyst" % id)
		check(_count(without, "catalyst") == 0, "%s: no catalyst when catalytic_converter is false" % id)
		check(without.pipes.size() == with_cat.pipes.size() - 1, "%s: one pipe fewer without the catalyst" % id)
		check(_count(without, "muffler") == 1 and _count(without, "tail") == _count(with_cat, "tail"), "%s: muffler and tail are kept" % id)
		# every pipe except the first primaries is fed by a pipe that exists and comes before it: one connected line to the outlet
		for i in without.pipes.size():
			var pipe: ExhaustLayout.Pipe = without.pipes[i]
			for f in pipe.feeders:
				check(f >= 0 and f < i, "%s: pipe %d (%s) is fed by an earlier pipe (%d)" % [id, i, pipe.kind, f])
			if pipe.kind in ["mid", "muffler", "tail"]:
				check(not pipe.feeders.is_empty(), "%s: %s pipe has a feeder" % [id, pipe.kind])
		# the straight section keeps the system's length (the catalyst was 0.155 m of pipe), and the canister's loss is gone
		check(absf(without.total_length_m() - with_cat.total_length_m()) < 0.05 * with_cat.total_length_m(), "%s: total length is about the same" % id)
		var loss_with := 0.0
		var loss_without := 0.0
		for pipe in with_cat.pipes:
			loss_with += pipe.loss * pipe.length_m()
		for pipe in without.pipes:
			loss_without += pipe.loss * pipe.length_m()
		check(loss_without < loss_with, "%s: less total pipe loss without the catalyst (%.2f vs %.2f)" % [id, loss_without, loss_with])
		var res := ExhaustIr.resonances(without)
		check(float(res["path_hz"]) > 0.0, "%s: the sound's resonance path still builds" % id)

	print("catalyst_option_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(0 if _fails == 0 else 1)
