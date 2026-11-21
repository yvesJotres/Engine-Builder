extends SceneTree

# A row is marked changed (a hot square, bright label) when its value differs from what the selected preset set, and the mark clears
# when the value goes back or the page is reset.
# Run: godot --headless --path . -s res://tests/unit/controls/changed_marks_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 8:
		await process_frame
	main.set_process(false)
	var panel: ControlPanel = main._panel
	panel._set_baseline()
	var bore: SpinBox = panel._controls["bore"]
	var label: Label = panel._label_of(bore)
	check(not label.get_meta("changed", false), "a fresh preset has no changed rows")
	var original := bore.value
	bore.value = original + 2.0
	panel._refresh_changed_marks()
	check(label.get_meta("changed", false), "a changed bore is marked")
	bore.value = original
	panel._refresh_changed_marks()
	check(not label.get_meta("changed", false), "putting it back clears the mark")
	bore.value = original + 2.0
	panel._reset_category(0)
	panel._refresh_changed_marks()
	check(not label.get_meta("changed", false), "Reset engine clears the mark")
	print("PASS changed_marks_test" if _fails == 0 else "FAIL changed_marks_test %d" % _fails)
	quit(1 if _fails > 0 else 0)
