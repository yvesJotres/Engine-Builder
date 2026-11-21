extends SceneTree

# Can a player pull away on the tutorial bike with the on-screen controls? Starts the preset in the real main scene, pulls the clutch, shifts up from neutral to first, then
# (SHIFT_DOWN=1 shifts down instead: on a motorcycle neutral sits between first and second, so up from neutral is second) releases the clutch over `release_s` seconds with `throttle` open, and prints the gear, speed and rpm every 0.5 s and whether the engine stalled. Restores last_engine.cfg.
# Run: godot --headless --path . -s tools/diagnostics/ride_probe.gd -- kawasaki_ninja_300 [release_s=1.5] [throttle=0.3] [rev_before=0]

const CFG := "user://last_engine.cfg"
var _main: Node


func _run(frames: int) -> void:
	for i in frames:
		_main._process(1.0 / 60.0)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var release_s := float(args[1]) if args.size() > 1 else 1.5
	var throttle := float(args[2]) if args.size() > 2 else 0.3
	var rev := float(args[3]) if args.size() > 3 else 0.0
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
	print("idle: running %s, %.0f rpm, gear %d" % [_main._sim.running, _main._sim.rpm, _main._sim.gear.gear])
	_main._touch_clutch = 1.0
	_run(30)
	_main._shift(OS.get_environment("SHIFT_DOWN") == "")
	_run(60)
	print("after the shift: gear %d, clutch pulled" % _main._sim.gear.gear)
	var steps := int(release_s * 60.0)
	_main._touch_throttle = throttle
	if rev > 0.0:
		_main._touch_throttle = rev
		_run(40)
		_main._touch_throttle = throttle
	var t := 0.0
	for i in steps:
		_main._touch_clutch = 1.0 - float(i + 1) / float(steps)
		_run(1)
	var stalled := false
	for k in 12:
		_run(30)
		if not _main._sim.running:
			stalled = true
		print("+%.1f s: speed %.1f km/h, %.0f rpm, gear %d, running %s" % [0.5 * (k + 1), _main._sim.speed * 3.6, _main._sim.rpm, _main._sim.gear.gear, _main._sim.running])
	print("RESULT release %.1f s, throttle %.2f: %s, %.1f km/h after 6 s" % [release_s, throttle, "STALLED" if stalled else "ok", _main._sim.speed * 3.6])
	if had:
		var f := FileAccess.open(CFG, FileAccess.WRITE)
		f.store_string(saved)
		f.close()
	elif FileAccess.file_exists(CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CFG))
	quit(0)
