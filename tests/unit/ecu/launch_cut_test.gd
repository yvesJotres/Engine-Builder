extends SceneTree

# Launch control cut-off and resume rpm. Left at 0 they keep the original 1% band around the launch target; a positive
# setting replaces that band with the rider's own rpm.
# Run: godot --headless --path . -s res://tests/unit/ecu/launch_cut_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _spec(target: float) -> EngineSpec:
	var spec := EngineSpec.new()
	spec.launch_control = true
	spec.launch_rpm = target
	return spec


func _arm(spec: EngineSpec) -> ECU:
	var ecu := ECU.new()
	ecu.update(0.001, spec.launch_rpm * 0.5, 1.0, true, spec, 0.0, 1.0, 1)
	check(ecu.is_launch_active(), "launch control arms")
	check(is_equal_approx(ecu.get_launch_target_rpm(), spec.launch_rpm), "the target matches launch_rpm")
	return ecu


func _feed(ecu: ECU, spec: EngineSpec, rpm: float, dt := 0.001) -> bool:
	ecu.update(dt, rpm, 1.0, true, spec, 0.0, 1.0, 1)
	return ecu.overrun()


func _overrun(ecu: ECU, spec: EngineSpec, rpm: float) -> bool:
	return _feed(ecu, spec, rpm, 0.001)


func _init() -> void:
	await process_frame
	# default band: 1% over and under the target
	var spec := _spec(8000.0)
	var ecu := _arm(spec)
	check(not _overrun(ecu, spec, 8000.0), "no cut at the target")
	check(_overrun(ecu, spec, 8100.0), "the default cut is 1% over the target")
	check(_overrun(ecu, spec, 8000.0), "the cut stays on between cut and resume")
	check(not _overrun(ecu, spec, 7900.0), "the default resume is 1% under the target")
	check(not _overrun(ecu, spec, 8000.0), "fuel stays on above the resume point")

	# explicit rpm replaces the band
	spec = _spec(8000.0)
	spec.launch_cut_rpm = 8500.0
	spec.launch_resume_rpm = 8200.0
	ecu = _arm(spec)
	check(not _overrun(ecu, spec, 8400.0), "no cut below the chosen cut-off")
	check(_overrun(ecu, spec, 8600.0), "fuel cuts at the chosen cut-off")
	check(_overrun(ecu, spec, 8300.0), "fuel stays cut above the chosen resume")
	check(not _overrun(ecu, spec, 8100.0), "fuel returns at the chosen resume")

	# minimum cut hold: once the cut-off is crossed the fuel stays cut for the chosen time, even if the rpm drops
	spec = _spec(8000.0)
	spec.launch_cut_rpm = 8500.0
	spec.launch_resume_rpm = 8200.0
	spec.launch_cut_time = 0.05
	ecu = _arm(spec)
	check(_feed(ecu, spec, 8600.0), "the cut triggers")
	for i in 4:
		check(_feed(ecu, spec, 8000.0, 0.01), "the cut is held %d ms after the trigger" % ((i + 1) * 10))
	check(_feed(ecu, spec, 8000.0, 0.01), "the cut is still held at 50 ms")
	check(not _feed(ecu, spec, 8000.0, 0.01), "the cut ends after the hold, with the rpm below resume")

	print("launch_cut_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(0 if _fails == 0 else 1)
