extends SceneTree

# Does the real main scene keep an engine running while the Cylinders control is changed, with no reload? Starts a preset, idles, then raises the
# panel's Cylinders spin box step by step and prints, after each change: the cylinders the sim runs, whether it still runs, the rpm, how long the
# rebuild took, and the firing angles. Restores user://last_engine.cfg afterwards. Read-only otherwise.
# Run: godot --headless --path . -s tools/diagnostics/tutorial_live_cylinders.gd -- kawasaki_ninja_300 2 3 4 6

const CFG := "user://last_engine.cfg"

var _main: Node


func _run(frames: int) -> void:
	for i in frames:
		_main._process(1.0 / 60.0)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var preset := args[0]
	var had := FileAccess.file_exists(CFG)
	var saved := FileAccess.get_file_as_string(CFG) if had else ""
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await process_frame
	await process_frame
	var ids: Array = _main._panel._preset_ids
	PanelPresets.select_preset(_main._panel, ids.find(preset))
	_main.flush_rebuild()
	_main._ignition = true
	_main._touch_starter = true
	_run(700)
	_main._touch_starter = false
	_run(600)
	print("%s idling: %d cylinders, running %s, %.0f rpm, rebuilds %d" % [preset, _main._sim.cylinders.size(), _main._sim.running, _main._sim.rpm, _main.rebuilds_done])
	for i in range(1, args.size()):
		var n := int(args[i])
		var before: int = _main.rebuilds_done
		var t0 := Time.get_ticks_usec()
		var spin = _main._panel._controls["cyl"]
		spin.value = n
		await process_frame # the panel emits its change deferred, once per frame
		_main.flush_rebuild()
		var rebuild_ms := (Time.get_ticks_usec() - t0) / 1000.0
		_run(30)
		var rpm_1: float = _main._sim.rpm
		_run(240)
		print("-> %d cylinders: sim has %d, running %s, rpm %.0f then %.0f, rebuild %.0f ms (%d rebuilds), firing %s, stalls %s" % [
			n, _main._sim.cylinders.size(), _main._sim.running, rpm_1, _main._sim.rpm, rebuild_ms, _main.rebuilds_done - before, str(_main.spec.fire_deg), str(not _main._sim.running)])
	if had:
		var f := FileAccess.open(CFG, FileAccess.WRITE)
		f.store_string(saved)
		f.close()
	elif FileAccess.file_exists(CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CFG))
	quit(0)
