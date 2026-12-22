extends SceneTree

# t_344d7782 — independent verification of the harness double-step claim.
#
# Method (matches the card's ask: print delta + call count per frame):
#   * boot main.tscn into the tree exactly the way tutorial_flow_test._init does;
#   * the pre-existing product counter `_main._frame` is +1 per _process call,
#     so (frame delta per engine frame) == (how many _process calls that frame);
#   * wall-clock delta between consecutive engine frames is measured with
#     Time.get_ticks_usec — that is the delta the idle loop hands _process.
#
# Two arms, so the claim is measured, not quoted:
#   ARM A "OLD": auto-processing left ON (in-tree node, engine idle loop live)
#                + the harness's manual _main._process(1/60) in the same window.
#   ARM B "FIX": set_process(false) (what tutorial_flow_test.gd does at :83)
#                + the same manual 1/60 drive.
#
# Read-only on product state; boots the scene, never saves, never starts the tutorial.
# Run: godot --headless --path . -s tools/diagnostics/double_step_verify_t_344d7782.gd

const MANUAL_DELTA := 1.0 / 60.0
const AWAITS := 12


func _init() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	print("== ARM A: OLD pattern (auto-processing ON, manual _process also driving) ==")
	print("is_processing()=%s" % main.is_processing())
	var auto_calls := 0
	var auto_wall := 0.0
	var prev_f: int = main._frame
	var prev_t := Time.get_ticks_usec()
	for i in AWAITS:
		await process_frame
		var now_t := Time.get_ticks_usec()
		var d_f: int = main._frame - prev_f
		var d_t := float(now_t - prev_t) / 1000000.0
		auto_calls += d_f
		auto_wall += d_t
		print("A frame %2d: engine_delta=%.6f s  _process_calls_this_frame=%d" % [i, d_t, d_f])
		prev_f = main._frame
		prev_t = now_t
	print("A total: %d engine frames -> %d automatic _process calls (wall %.4f s)" % [AWAITS, auto_calls, auto_wall])

	var m0: int = main._frame
	for i in 60:
		main._process(MANUAL_DELTA)
	print("A manual: 60 sync _process(1/60) calls -> +%d" % (main._frame - m0))

	print("== ARM B: FIX pattern (set_process(false) + manual drive, = tutorial_flow_test) ==")
	main.set_process(false)
	print("is_processing()=%s" % main.is_processing())
	var fix_calls := 0
	var fix_wall := 0.0
	var f0: int = main._frame
	var t0 := Time.get_ticks_usec()
	for i in AWAITS:
		await process_frame
		var now_t := Time.get_ticks_usec()
		var d_f: int = main._frame - f0
		var d_t := float(now_t - t0) / 1000000.0
		fix_calls += d_f
		fix_wall += d_t
		print("B frame %2d: engine_delta=%.6f s  _process_calls_this_frame=%d" % [i, d_t, d_f])
		f0 = main._frame
		t0 = now_t
	print("B total: %d engine frames -> %d automatic _process calls (wall %.4f s)" % [AWAITS, fix_calls, fix_wall])

	var k0: int = main._frame
	for i in 60:
		main._process(MANUAL_DELTA)
	print("B manual: 60 sync _process(1/60) calls -> +%d" % (main._frame - k0))

	# Verdict on the harness property only.
	var old_double := auto_calls > 0
	var fix_single := fix_calls == 0
	print("DOUBLE_STEP_OLD=%s" % ("CONFIRMED" if old_double else "FALSIFIED"))
	print("DOUBLE_STEP_CURRENT=%s" % ("ABSENT" if fix_single else "PRESENT"))
	var ok: bool = old_double and fix_single and (main._frame - k0) == 60
	print("RESULT: " + ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)
