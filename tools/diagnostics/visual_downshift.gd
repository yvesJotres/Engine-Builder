extends SceneTree

# Visual check of the real game window: the MC14 accelerates to 4th and decelerates, then a downshift to 3rd is made with no clutch and no throttle. Saves screenshots of
# the whole window (the HUD shows the gear) before the shift, just after, and a second later, and prints the gear and rpm each tenth of a second around it.
# Needs a window. Run: godot --path . -s res://tools/diagnostics/visual_downshift.gd
# Writes tools/diagnostics/out/visual_downshift_<n>_<label>.png

const PRESET := "honda_cbr250rr_mc14"
var _main: Node
var _shots := 0


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _seconds(s: float) -> void:
	var t := Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - t) < s * 1000.0:
		await process_frame


func _shot(label: String) -> void:
	await _frames(3)
	var path := ProjectSettings.globalize_path("res://tools/diagnostics/out/visual_downshift_%d_%s.png" % [_shots, label])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/diagnostics/out"))
	var img := root.get_texture().get_image()
	img.save_png(path)
	print("shot %s: gear %d, rpm %.0f, speed %.0f km/h" % [label, _main._sim.gear.gear, _main._sim.rpm, _main._sim.speed * 3.6])
	_shots += 1


func _upshift() -> void:
	_main._touch_throttle = 0.0
	_main._touch_clutch = 1.0 # a clutch upshift
	await _seconds(0.15)
	var before: int = _main._sim.gear.gear
	_main._shift(true)
	await _seconds(0.25)
	print("upshift %d -> %d" % [before, _main._sim.gear.gear])
	_main._touch_clutch = 0.0
	_main._touch_throttle = 1.0


func _init() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await _frames(4)
	var saved_engine := PanelPresets.last_engine()
	var index: int = _main._panel._preset_ids.find(PRESET)
	_main._panel._on_preset_selected(index)
	await _seconds(1.0)
	_main.flush_rebuild()
	await _frames(10)
	_main._ignition = true
	_main._panel.starter_changed.emit(true)
	await _seconds(3.0)
	_main._panel.starter_changed.emit(false)
	await _seconds(2.0)
	await _shot("idle_neutral")
	# first gear and up through the gears, lifting for each change as a rider without a quickshifter does
	_main._touch_throttle = 0.0
	_main._touch_clutch = 1.0 # lever in
	await _seconds(0.3)
	_main._shift(false) # from neutral a down press selects first
	await _seconds(0.6)
	_main._touch_throttle = 0.4
	for k in 20: # feed the lever out over 1 s
		_main._touch_clutch = 1.0 - float(k + 1) / 20.0
		await _seconds(0.05)
	_main._touch_throttle = 1.0
	await _seconds(1.5)
	for i in 3:
		await _upshift()
		await _seconds(1.6)
	print("cruise: gear %d, rpm %.0f, speed %.0f km/h" % [_main._sim.gear.gear, _main._sim.rpm, _main._sim.speed * 3.6])
	_main._touch_throttle = 0.0 # decelerate
	await _seconds(1.5)
	await _shot("decelerating")
	_main._shift(false)
	var log := ""
	for k in 12:
		await _seconds(0.1)
		log += "%d:%.0f " % [_main._sim.gear.gear, _main._sim.rpm]
		if k == 1:
			await _shot("just_after_downshift")
	print("gear:rpm every 0.1 s after the downshift: ", log)
	await _seconds(0.8)
	await _shot("a_second_later")
	print("final gear %d, running %s" % [_main._sim.gear.gear, str(_main._sim.running)])
	if saved_engine.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PanelPresets.LAST_ENGINE_FILE))
	else:
		PanelPresets.remember_engine(saved_engine)
	quit(0)
