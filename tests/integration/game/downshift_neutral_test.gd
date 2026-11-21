extends SceneTree

# A downshift while decelerating must not drop the gearbox into neutral. Before: with the clutch engaged and the throttle closed, a downshift whose
# target gear needed a higher rpm than the engine had (a mismatch over 300 rpm) put the gearbox in NEUTRAL to "match rpm" and waited for the rider
# to blip the throttle; the bike lost drive and engine braking, the gear showed N, and after 0.8 s the shift was refused. Now the shift completes into
# the lower gear (the clutch slips while the engine is brought up to speed), or, when the target gear would over-rev the engine, it is refused
# with the gear kept. Neutral is only ever selected by shifting into it.
# Runs the real main scene with the MC14 (no quickshifter) and a clutch-less 4 to 3 downshift in closed-throttle deceleration.
# Run: godot --headless --path . -s res://tests/integration/game/downshift_neutral_test.gd

const PRESET := "honda_cbr250rr_mc14"
const DT := 1.0 / 60.0

var _fails := 0
var _main: Node


func check(ok: bool, msg: String) -> void:
	print(("ok   " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1


func _run(frames: int, watch := false) -> Array:
	var gears := []
	for i in frames:
		_main._process(DT)
		if watch:
			gears.append(_main._sim.gear.gear)
	return gears


func _init() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await process_frame
	await process_frame
	_main._paused = false
	var saved_engine := PanelPresets.last_engine() # picking from the dropdown writes user://last_engine.cfg; put it back at the end
	var index: int = _main._panel._preset_ids.find(PRESET)
	check(index >= 0, "%s is in the panel's preset list" % PRESET)
	if index < 0:
		print("RESULT: FAIL")
		quit(1)
		return
	_main._panel._on_preset_selected(index)
	for i in 30:
		_main._process(DT)
	_main.flush_rebuild()
	_main._process(DT)
	_main._ignition = true
	_main._panel.starter_changed.emit(true)
	_run(240)
	_main._panel.starter_changed.emit(false)
	_run(240)
	check(_main._sim.running, "the engine runs")

	# 4th gear at about 4,500 rpm, clutch engaged, throttle closed: a deceleration. 3rd needs a higher rpm than the engine has.
	var spec: EngineSpec = _main.spec
	var ratio4: float = spec.primary_ratio * float(spec.gear_ratios[3]) * spec.final_drive
	var ratio3: float = spec.primary_ratio * float(spec.gear_ratios[2]) * spec.final_drive
	var speed: float = 4500.0 * TAU / 60.0 / ratio4 * EngineSim.tire_radius_m(spec)
	_main._sim.speed = speed
	_main._sim.gear.gear = 4
	_main._sim.clutch_engage = 1.0
	_main._touch_throttle = 0.0
	_run(30)
	var rpm_before: float = _main._sim.rpm
	var target_rpm: float = _main._sim.speed / EngineSim.tire_radius_m(spec) * ratio3 * 60.0 / TAU
	print("4th gear: engine %.0f rpm; 3rd would need %.0f rpm (a %.0f rpm mismatch, over the 300 the old rule tolerated)" % [rpm_before, target_rpm, target_rpm - rpm_before])
	check(target_rpm - rpm_before > 300.0, "the setup is a real mismatch")
	print("gearbox load %.2f N.m, unloaded limit %.2f, throttle %.2f" % [_main._sim.gearbox_load, maxf(0.5, _main._sim.clutch_capacity(spec) * 0.08), _main._throttle])
	_main._shift(false)
	var gears := _run(90, true)
	var went_neutral := gears.has(0)
	check(not went_neutral, "the gearbox never passes through neutral during the downshift (gears seen: %s)" % str(gears.slice(0, 12)))
	check(_main._sim.gear.gear == 3, "the downshift completes into 3rd (gear is %d)" % _main._sim.gear.gear)
	check(_main._sim.running, "the engine keeps running")

	# a downshift that would over-rev the engine is refused and the gear kept, not dropped to neutral
	_main._sim.speed = 0.85 * spec.redline_rpm * TAU / 60.0 / ratio3 * EngineSim.tire_radius_m(spec) # 3rd would need more than the redline
	_main._sim.gear.gear = 4
	_main._sim.clutch_engage = 1.0
	_run(10)
	_main._shift(false)
	var gears2 := _run(60, true)
	var target2: float = _main._sim.speed / EngineSim.tire_radius_m(spec) * ratio3 * 60.0 / TAU
	if target2 > spec.redline_rpm * 1.03:
		check(not gears2.has(0) and _main._sim.gear.gear == 4, "an over-revving downshift is refused and 4th is kept (gear %d)" % _main._sim.gear.gear)
	else:
		check(not gears2.has(0), "no neutral on the second downshift either")
	if saved_engine.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PanelPresets.LAST_ENGINE_FILE))
	else:
		PanelPresets.remember_engine(saved_engine)
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)
