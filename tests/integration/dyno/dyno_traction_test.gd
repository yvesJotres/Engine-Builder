extends SceneTree

# A dyno pull measures the engine, so traction control must not touch it: the same pull with the rider's switch on or off,
# and the switch as the rider left it, during the pull, after it and after a cancelled one.
# Run: godot --headless --path . -s res://tests/integration/dyno/dyno_traction_test.gd (exit code 1 on failure)

const DT := 1.0 / 60.0
const BIKE := "yamaha_yzf_r1m" # spins its rear tyre in first, where traction control used to take a fifth of the pull

var _fails := 0


func check(ok: bool, msg: String) -> void:
	print(("ok   " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1


# First gear only. cancel_s > 0 stops the pull there, as the rider's button does.
func _pull(tc: bool, cancel_s := 0.0) -> Dictionary:
	var spec := DynoRunner.spec_for(BIKE)
	spec.traction_control_enabled = tc
	var sim := EngineSim.new()
	sim.fuel.set_kind(spec.fuel)
	sim.audio_enabled = false
	sim.set_audio_layout(ExhaustLayout.build(spec), spec.cylinders)
	var dyno := DynoTest.new()
	dyno.max_gears = 1
	dyno.start(spec, sim)
	var held := true
	var frames := 0
	while dyno.active() and frames < 60 * 300:
		dyno.advance(DT, sim, spec, 1.0, true)
		held = held and spec.traction_control_enabled == tc
		frames += 1
		if cancel_s > 0.0 and frames * DT >= cancel_s:
			dyno.cancel()
	check(held and spec.traction_control_enabled == tc, "the switch stays %s%s" % ["on" if tc else "off", ", cancelled" if cancel_s > 0.0 else ""])
	return dyno.result()


func _init() -> void:
	await process_frame
	var on := _pull(true)
	var off := _pull(false)
	print("switch on %.2f hp, off %.2f hp" % [on.peak_hp.hp, off.peak_hp.hp])
	check(on.ok and on.curve.size() > 20, "the pull runs to its end with %d points" % on.curve.size())
	check(on.curve == off.curve, "the curve is the same with the switch on or off")
	_pull(true, 12.0)
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)
