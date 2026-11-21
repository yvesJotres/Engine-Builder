extends SceneTree

# Does the real main scene keep an engine running while any panel control is changed live (no reload)? Starts a preset, idles, then sets each control=value in turn
# (a SpinBox takes a number, an OptionButton the text of its item) and prints: whether it still runs, the rpm 0.5 s and 4 s later, the rebuild time, the firing
# angles and the pipe-related fields. Restores user://last_engine.cfg afterwards.
# Run: godot --headless --path . -s tools/diagnostics/tutorial_live_controls.gd -- kawasaki_ninja_300 twin=270 twin=360 in_dur=270 muffler_style=sport

const CFG := "user://last_engine.cfg"

var _main: Node


func _run(frames: int) -> void:
	for i in frames:
		_main._process(1.0 / 60.0)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var had := FileAccess.file_exists(CFG)
	var saved := FileAccess.get_file_as_string(CFG) if had else ""
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await process_frame
	await process_frame
	PanelPresets.select_preset(_main._panel, _main._panel._preset_ids.find(args[0]))
	_main.flush_rebuild()
	_main._ignition = true
	_main._touch_starter = true
	_run(700)
	_main._touch_starter = false
	_run(600)
	print("%s idling: running %s, %.0f rpm, fire %s, muffler %s, in_dur %.0f" % [args[0], _main._sim.running, _main._sim.rpm, str(_main.spec.fire_deg), _main.spec.muffler_style, _main.spec.intake_duration_deg])
	for i in range(1, args.size()):
		var kv: PackedStringArray = args[i].split("=")
		var control = _main._panel._controls[kv[0]]
		var t0 := Time.get_ticks_usec()
		if control is OptionButton:
			var index := -1
			for j in control.item_count:
				if control.get_item_text(j) == kv[1]:
					index = j
			control.select(index)
			control.item_selected.emit(index)
		else:
			control.value = float(kv[1])
		await process_frame
		await process_frame
		_main.flush_rebuild()
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		_run(30)
		var r1: float = _main._sim.rpm
		_run(240)
		print("-> %s = %s: running %s, rpm %.0f then %.0f, rebuild %.0f ms, fire %s, twin_pin %.0f, muffler %s, in_dur %.0f" % [kv[0], kv[1], _main._sim.running, r1, _main._sim.rpm, ms,
			str(_main.spec.fire_deg), _main.spec.twin_pin_deg, _main.spec.muffler_style, _main.spec.intake_duration_deg])
	if had:
		var f := FileAccess.open(CFG, FileAccess.WRITE)
		f.store_string(saved)
		f.close()
	elif FileAccess.file_exists(CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CFG))
	quit(0)
