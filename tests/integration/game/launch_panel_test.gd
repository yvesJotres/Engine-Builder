extends SceneTree

# Does the game follow the launch settings typed on the control panel?
# Loads the real main scene, picks the ZX-25R, sets a 6,000 rpm target with a 6,400 cut-off and 6,200 resume in the
# panel, then arms launch control in the live engine and checks the ECU holds the typed target. A fresh ECU fed the
# same spec (the game's spec) checks the fuel cut and resume at those RPMs.
# Run: godot --headless --path . -s res://tests/integration/game/launch_panel_test.gd

const PRESET := "kawasaki_zx25r"
const DT := 1.0 / 60.0
const TARGET := 6000.0
const CUT := 6400.0
const RESUME := 6200.0

var _fails := 0
var _main: Node


func check(ok: bool, msg: String) -> void:
	print(("ok   " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1


func _run(frames: int) -> void:
	for i in frames:
		_main._process(DT)


func _cut_state(ecu: ECU, spec: EngineSpec, rpm: float) -> bool:
	ecu.update(0.001, rpm, 1.0, true, spec, 0.0, 1.0, 1)
	return ecu.overrun()


func _init() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await process_frame
	await process_frame
	_main._paused = false
	var saved_engine := PanelPresets.last_engine()
	var panel = _main._panel
	var index: int = panel._preset_ids.find(PRESET)
	check(index >= 0, "%s is in the panel's preset list" % PRESET)
	if index < 0:
		print("RESULT: FAIL")
		quit(1)
		return
	panel._on_preset_selected(index)
	_run(30)
	_main.flush_rebuild()
	_main._process(DT)

	panel._controls["launch_control"].select(1)
	panel._controls["launch_rpm"].value = TARGET
	panel._controls["launch_cut_rpm"].value = CUT
	panel._controls["launch_resume_rpm"].value = RESUME
	_main._on_panel_changed()
	_main._process(DT)
	check(_main.spec.launch_control, "launch control is on in the game spec")
	check(is_equal_approx(_main.spec.launch_rpm, TARGET), "the panel's %.0f target reaches the game spec (%.0f)" % [TARGET, _main.spec.launch_rpm])
	check(is_equal_approx(_main.spec.launch_cut_rpm, CUT), "the panel's %.0f cut-off reaches the game spec (%.0f)" % [CUT, _main.spec.launch_cut_rpm])
	check(is_equal_approx(_main.spec.launch_resume_rpm, RESUME), "the panel's %.0f resume reaches the game spec (%.0f)" % [RESUME, _main.spec.launch_resume_rpm])

	# Start the engine in the real scene, then pull in the clutch in first and open the throttle.
	_main._ignition = true
	_main._touch_starter = true
	_run(700)
	_main._touch_starter = false
	_run(900)
	check(_main._sim.running, "the engine runs in the game")
	_main._sim.gear.gear = 1
	_main._touch_clutch = 1.0
	_main._touch_throttle = 1.0
	var armed := false
	for i in 240:
		_run(1)
		if _main._sim.ecu.is_launch_active():
			armed = true
			break
	check(armed, "launch control arms in the live game")
	var live: float = _main._sim.ecu.get_launch_target_rpm() if armed else 0.0
	check(absf(live - TARGET) < 1.0, "the live launch target is the panel's %.0f rpm (got %.0f)" % [TARGET, live])

	# The same game spec, driven directly, must cut and resume at the typed RPMs.
	var spec: EngineSpec = _main.spec
	var ecu := ECU.new()
	ecu.update(0.001, spec.launch_rpm * 0.5, 1.0, true, spec, 0.0, 1.0, 1)
	check(ecu.is_launch_active(), "the game spec arms launch control")
	check(absf(ecu.get_launch_target_rpm() - TARGET) < 1.0, "the game spec's launch target is %.0f rpm" % TARGET)
	check(not _cut_state(ecu, spec, CUT - 100.0), "no fuel cut at %.0f rpm, below the panel's %.0f cut-off" % [CUT - 100.0, CUT])
	check(_cut_state(ecu, spec, CUT + 100.0), "fuel cuts at %.0f rpm, above the panel's %.0f cut-off" % [CUT + 100.0, CUT])
	check(_cut_state(ecu, spec, RESUME + 100.0), "the cut holds at %.0f rpm, above the panel's %.0f resume" % [RESUME + 100.0, RESUME])
	check(not _cut_state(ecu, spec, RESUME - 100.0), "fuel returns at %.0f rpm, below the panel's %.0f resume" % [RESUME - 100.0, RESUME])

	# The same panel can hold the cut for a chosen time after the trigger.
	panel._controls["launch_cut_time"].value = 50.0
	_main._on_panel_changed()
	_main._process(DT)
	check(is_equal_approx(_main.spec.launch_cut_time, 0.05),
		"the panel's 50 ms fuel cut hold reaches the game spec (%.3f s)" % _main.spec.launch_cut_time)
	var hold_ecu := ECU.new()
	hold_ecu.update(0.001, spec.launch_rpm * 0.5, 1.0, true, spec, 0.0, 1.0, 1)
	check(hold_ecu.is_launch_active(), "the cut-hold spec arms launch control")
	hold_ecu.update(0.001, CUT + 100.0, 1.0, true, spec, 0.0, 1.0, 1)
	check(hold_ecu.overrun(), "the cut triggers above the cut-off")
	for i in 4:
		hold_ecu.update(0.01, RESUME - 200.0, 1.0, true, spec, 0.0, 1.0, 1)
		check(hold_ecu.overrun(), "the cut is held %d ms after the trigger" % ((i + 1) * 10))
	hold_ecu.update(0.01, RESUME - 200.0, 1.0, true, spec, 0.0, 1.0, 1)
	check(hold_ecu.overrun(), "the cut is still held at 50 ms")
	hold_ecu.update(0.01, RESUME - 200.0, 1.0, true, spec, 0.0, 1.0, 1)
	check(not hold_ecu.overrun(), "the cut ends after the hold")

	# The panel is live: retuning the target while the launch is held must move the hold with it.
	panel._controls["launch_rpm"].value = 6500.0
	_main._on_panel_changed()
	_run(1)
	var retuned: float = _main._sim.ecu.get_launch_target_rpm()
	check(absf(retuned - 6500.0) < 1.0, "retuning the target during a launch moves the live hold to 6500 rpm (got %.0f)" % retuned)

	PanelPresets.remember_engine(saved_engine)
	_main.queue_free()
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)
