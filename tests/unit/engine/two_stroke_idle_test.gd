extends SceneTree

# RED: a two-stroke must hold its idle at a closed throttle after the starter releases.
# The preset declares idle_target_rpm and the four-stroke path runs the ECU idle loop, so an engine
# that hunts between 600 and 1350 rpm without settling is a defect and not "no idle control yet".
# Starter: 5 s of cranking at 0.15 throttle (the free engine revs far past idle), 12 s closed to come back down, then a 5 s hold.
# Exits 1 on any failure. Run: godot --headless --path . -s res://tests/unit/engine/two_stroke_idle_test.gd

const DT := 1.0 / 60.0
const CRANK_S := 5.0
const SETTLE_S := 12.0
const HOLD_S := 5.0
const BAND := 0.15 # the idle may swing this much either side of idle_target_rpm

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	for id in ["yamaha_rd350"]:
		var spec := EngineSpec.new()
		var p: Dictionary = Presets.PRESETS[id]
		for key in p.keys():
			spec.set(key, p[key])
		var sim := EngineSim.new()
		sim.audio_enabled = false
		var target: float = spec.idle_target_rpm
		check(target > 0.0, "%s declares an idle_target_rpm (%.0f)" % [id, target])

		for frame in int(CRANK_S / DT):
			sim.step(DT, spec, 0.15, true, true, false, false, 1.0) # cranking
		var cranked := sim.rpm
		check(sim.running, "%s runs when the starter releases (rpm %.0f)" % [id, cranked])

		for frame in int(SETTLE_S / DT):
			sim.step(DT, spec, 0.0, true, false, false, false, 1.0)

		var lo := INF
		var hi := 0.0
		var stalled := false
		for frame in int(HOLD_S / DT):
			sim.step(DT, spec, 0.0, true, false, false, false, 1.0) # closed throttle, ignition on
			lo = minf(lo, sim.rpm)
			hi = maxf(hi, sim.rpm)
			stalled = stalled or not sim.running

		var want_lo := target * (1.0 - BAND)
		var want_hi := target * (1.0 + BAND)
		print("%s: idle_target_rpm %.0f, cranked to %.0f, %.0f s closed throttle -> rpm %.0f (want %.0f..%.0f), hold range %.0f..%.0f" % [
			id, target, cranked, HOLD_S, sim.rpm, want_lo, want_hi, lo, hi])
		check(not stalled, "%s does not stall over %.0f s at a closed throttle" % [id, HOLD_S])
		check(lo >= want_lo and hi <= want_hi,
			"%s holds its idle inside %.0f..%.0f for the whole hold (range %.0f..%.0f)" % [id, want_lo, want_hi, lo, hi])
		check(absf(sim.rpm - target) <= target * BAND,
			"%s settles on its idle_target_rpm (%.0f, want %.0f..%.0f)" % [id, sim.rpm, want_lo, want_hi])

		# Yves's other two candidate symptoms: bogs when you open it, flat up top. Open the throttle
		# from the idle it failed to hold and see which way the revs go.
		var open_lo := INF
		var open_hi := 0.0
		var died_open := false
		for frame in int(3.0 / DT):
			sim.step(DT, spec, 0.5, true, false, false, false, 1.0)
			open_lo = minf(open_lo, sim.rpm)
			open_hi = maxf(open_hi, sim.rpm)
			died_open = died_open or not sim.running
		print("%s: 3 s at 50%% throttle from there -> rpm %.0f (range %.0f..%.0f), running %s" % [
			id, sim.rpm, open_lo, open_hi, str(not died_open)])
		check(not died_open, "%s does not die when the throttle opens from idle" % id)
		check(sim.rpm > target * 1.5,
			"%s climbs when the throttle opens (%.0f, want > %.0f)" % [id, sim.rpm, target * 1.5])

	print("two_stroke_idle_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(0 if _fails == 0 else 1)
