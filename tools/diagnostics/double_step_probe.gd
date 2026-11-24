extends SceneTree

# t_34481bf0 harness regression probe for the tutorial double-step.
#
# Question answered (physics HANDOFF.md, reports/tutorial_freeze_diag/): an in-tree main gets
# _process'd from TWO clocks in tutorial_flow_test — the harness's manual _main._process(1/60)
# in _run, AND Godot's idle-loop callback with real wall-clock delta on every
# `await process_frame`. Measured here (2026-11-22, HEAD 7200822): OLD pattern +1 auto-call per
# awaited frame with deltas like 0.015278 s and 0.029822 s — NOT 1/60 — CONFIRMED. The fix is
# harness-side: tutorial_flow_test now calls set_process(false) on _main and on every tutorial
# instance it creates, so the manual _run drive is the only clock. This probe pins all four
# facts so a future refactor cannot silently reintroduce the double-step:
#   OLD/awaits   auto-calls > 0   (an in-tree node IS auto-processed — that's why opt-out is needed)
#   OLD/manual   manual calls are the calls you made, no more
#   FIX/awaits   auto-calls == 0  (set_process(false) really kills the idle callback)
#   FIX/manual   manual drive still works (direct calls bypass set_process)
# Read-only on _main._frame (the pre-existing product counter, +1 per _process call). The main
# scene is only booted, never driven into saves or the tutorial, so user:// content is untouched.
#
# Run: godot --headless --path . -s tools/diagnostics/double_step_probe.gd

var _main: Node


func _f() -> int:
	return _main._frame


func _init() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await process_frame
	await process_frame
	print("== OLD pattern (pre-fix harness): in-tree main, automatic callback on ==")
	var f0: int = _f()
	for i in 10:
		await process_frame
	var auto_old: int = _f() - f0
	print("OLD: 10 awaits -> auto-calls=%d (want >0: the double-step this card fixed)" % auto_old)
	var m0: int = _f()
	for i in 60:
		_main._process(1.0 / 60.0)
	var manual_old: int = _f() - m0
	print("OLD: 60 manual sync calls -> +%d (want 60)" % manual_old)
	print("== FIX pattern (tutorial_flow_test now): set_process(false), manual drive only ==")
	_main.set_process(false)
	var g0: int = _f()
	for i in 10:
		await process_frame
	var auto_fix: int = _f() - g0
	print("FIX: 10 awaits -> auto-calls=%d (want 0)" % auto_fix)
	var m1: int = _f()
	for i in 60:
		_main._process(1.0 / 60.0)
	var manual_fix: int = _f() - m1
	print("FIX: 60 manual calls -> +%d (want 60)" % manual_fix)
	var ok: bool = auto_old > 0 and manual_old == 60 and auto_fix == 0 and manual_fix == 60
	print("RESULT: " + ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)
