extends SceneTree

# State guidance (t_fe5e25f3): a dead ignition must carry a persistent on-panel hint, not a flash. The hint is
# visible exactly while the switch reads OFF, says the fix in the button's own vocabulary ("IGNITION"), and clears
# the moment the ignition is back on RUN. The button's tooltip must no longer call it a kill switch.
# Run: godot --headless --path . -s res://tests/unit/ui/ignition_hint_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	var p: ControlPanel = ControlPanel.new()
	root.add_child(p)
	for i in 3:
		await process_frame
	var hint: Label = p._ignition_hint
	check(hint != null, "the panel carries an ignition hint label")
	check(not hint.visible, "RUN shows no hint: a live ignition needs no warning")
	p.toggle_kill()
	await process_frame
	check(hint.visible, "OFF keeps the hint visible (state-driven, not a timed flash)")
	var expected := "Ignition is off. " + ("" if OS.has_feature("mobile") else "Press K or ") + "tap IGNITION to turn it on."
	check(hint.text == expected, "the hint names the fix: \"%s\" (expected \"%s\")" % [hint.text, expected])
	check(p._kill_button.text.contains("IGNITION: OFF"), "the button reads OFF: " + p._kill_button.text)
	p.toggle_kill()
	await process_frame
	check(not hint.visible, "the hint clears the moment the ignition is back on RUN")
	check(not p._kill_button.tooltip_text.to_lower().contains("kill"), "the tooltip speaks ignition, not kill: " + p._kill_button.tooltip_text)
	# the hint shares the rider row's parent box: it must be a sibling right after it, not buried in a page
	check(hint.get_parent() == p._kill_button.get_parent().get_parent(), "the hint sits under the rider row, always in view")
	print("PASS ignition_hint_test" if _fails == 0 else "FAIL ignition_hint_test %d" % _fails)
	quit(1 if _fails > 0 else 0)
