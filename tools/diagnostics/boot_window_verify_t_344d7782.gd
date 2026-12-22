extends SceneTree

# t_344d7782 — second claim under test: tutorial_flow_test.gd:80-83 asserts that
# set_process(false) issued immediately after add_child is a SILENT NO-OP, because
# main enables its own _process one frame later. If true, the "fixed" harness still
# gets real-delta automatic _process calls during the boot window (add_child -> the
# set_process(false) at :83), i.e. a residual sliver of double-step at boot.
#
# Run: godot --headless --path . -s tools/diagnostics/boot_window_verify_t_344d7782.gd

func _init() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var f_at_add: int = main._frame
	print("immediately after add_child: is_processing()=%s _frame=%d" % [main.is_processing(), f_at_add])
	main.set_process(false) # the "too-early" call the test says is a no-op
	print("after early set_process(false): is_processing()=%s" % main.is_processing())
	await process_frame
	print("after 1 frame: is_processing()=%s auto_calls_so_far=%d" % [main.is_processing(), main._frame - f_at_add])
	await process_frame
	print("after 2 frames: is_processing()=%s auto_calls_so_far=%d" % [main.is_processing(), main._frame - f_at_add])
	main.set_process(false) # the call the test actually relies on
	print("after late set_process(false): is_processing()=%s" % main.is_processing())
	var f0: int = main._frame
	for i in 5:
		await process_frame
	print("5 frames after the late disarm -> auto_calls=%d (want 0)" % (main._frame - f0))
	var silent_noop: bool = (main._frame - f_at_add) > 0
	print("EARLY_SET_PROCESS_IS_NOOP=%s" % ("CONFIRMED" if silent_noop else "FALSIFIED"))
	quit(0)
