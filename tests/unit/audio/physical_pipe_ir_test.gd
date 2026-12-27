extends SceneTree

# PhysicalPipeIr: the exhaust body computed from the pipe layout. Checks that it builds, is finite and fast enough to rebuild when the pipes are edited,
# and that the pipe's own geometry moves its resonances the way a quarter-wave tube does: a longer muffler rings lower.
# Run: godot --headless -s tests/unit/audio/physical_pipe_ir_test.gd (exit code 1 on failure)

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _layout(over: Dictionary) -> ExhaustLayout:
	var spec := EngineSpec.new()
	for k in Presets.PRESETS["kawasaki_ninja_300"]:
		spec.set(k, Presets.PRESETS["kawasaki_ninja_300"][k])
	for k in over:
		spec.set(k, over[k])
	return ExhaustLayout.build(spec)


func _lowest(layout: ExhaustLayout) -> float:
	var low := 1.0e9
	for f in PhysicalPipeIr.resonances(layout, 40.0, 600.0):
		low = minf(low, f)
	return low


func _init() -> void:
	await process_frame
	PhysicalPipeIr.clear_cache()
	var layout := _layout({})
	var t0 := Time.get_ticks_msec()
	var ir := PhysicalPipeIr.build(layout)
	var ms := Time.get_ticks_msec() - t0
	check(ir.size() == PhysicalPipeIr.TAPS, "the impulse response has %d taps" % PhysicalPipeIr.TAPS)
	var finite := true
	var peak := 0.0
	for v in ir:
		finite = finite and is_finite(v)
		peak = maxf(peak, absf(v))
	check(finite and peak > 0.1, "the impulse response is finite and not silent (peak %.3f)" % peak)
	check(ms < 1500, "it rebuilds in under 1.5 s when the pipes change (%d ms)" % ms)
	var t1 := Time.get_ticks_msec()
	check(PhysicalPipeIr.build(layout) == ir and Time.get_ticks_msec() - t1 < 50, "an unchanged layout is served from the cache")
	var short_f := _lowest(_layout({"muffler_length_mm": 190.0}))
	var stock_f := _lowest(_layout({}))
	var long_f := _lowest(_layout({"muffler_length_mm": 760.0}))
	check(short_f > stock_f and stock_f > long_f, "a longer muffler rings lower: %.0f > %.0f > %.0f Hz" % [short_f, stock_f, long_f])
	check(stock_f > 100.0 and stock_f < 400.0, "the stock Ninja's lowest resonance is a plausible exhaust note (%.0f Hz)" % stock_f)
	var spec := EngineSpec.new()
	spec.sound_physical_pipe = true
	var sound := EngineSound.new()
	sound.setup(spec, layout)
	check(sound.exh.outlet_radius_m > 0.0, "outlet uses the layout radius")
	spec.exhaust_ir_path = "res://assets/ir/mild_exhaust.wav"
	sound.apply_levels(spec)
	sound.free()
	print("RESULT: ", "PASS" if _fails == 0 else "FAIL")
	quit(1 if _fails > 0 else 0)
