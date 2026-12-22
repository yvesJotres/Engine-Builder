extends SceneTree

# Backfire trigger instrumentation (t_19310ef6) must be measurement-only: with the log enabled, every
# physics output is bit-identical to the log-disabled run, and the records carry the event's HC mass,
# energy and inter-event interval at substep resolution. Three legs:
#   1. four-stroke overrun-pop coast (Harley): off/on parity of pops, energies, unlit totals, rpm trace
#   2. the log itself: one record per booked pop, gaps consistent with the timestamps, HC handoffs recorded
#   3. two-stroke booking path: an injected pop is booked and logged identically with the log on/off
# Run: godot --headless --path . --quit-after 6000 -s res://tests/unit/engine/backfire_instrumentation_test.gd

const DT := 1.0 / 60.0

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _spec(pop: bool) -> EngineSpec:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["harley_sportster_883"].keys():
		spec.set(key, Presets.PRESETS["harley_sportster_883"][key])
	spec.decel_cut = not pop # an ECU with no decel cut keeps fuelling on the overrun; whether that charge pops is the engine's doing
	return spec


# Same drive as the old overrun pop test: start, neutral WOT wind-up, snap shut, 4 s coast. Returns the coast
# rpm trace plus the counters, so off/on parity is checked frame by frame, not just at the end.
func _run(log_on: bool) -> Dictionary:
	var spec := _spec(true)
	var sim := EngineSim.new()
	sim.audio_enabled = false
	sim.backfire_log_enabled = log_on
	for i in 240:
		sim.step(DT, spec, 0.0, true, i < 60, false, false, 1.0)
	sim.gear.gear = 0
	sim.clutch_pull = 1.0
	for i in 600:
		sim.step(DT, spec, 1.0, true, false, false, false, 1.0)
	sim.backfire_log_clear()
	var count0 := sim.backfire_count
	var trace: Array = []
	var per_second := [0, 0, 0, 0]
	var last := sim.backfire_count
	for second in 4:
		for frame in 60:
			sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
			trace.append(sim.rpm)
			if sim.backfire_count > last:
				per_second[second] += sim.backfire_count - last
			last = sim.backfire_count
	return {
		"trace": trace, "per_second": per_second,
		"count": sim.backfire_count - count0, "last_j": sim.last_backfire_j,
		"unlit_kg": sim.unlit_kg_total, "unlit_j": sim.unlit_j_total,
		"log": sim.backfire_log, "hc_log": sim.backfire_hc_log,
	}


func _two_stroke(log_on: bool) -> Dictionary:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["yamaha_rd350"].keys():
		spec.set(key, Presets.PRESETS["yamaha_rd350"][key])
	var sim := EngineSim.new()
	sim.audio_enabled = false
	sim.backfire_log_enabled = log_on
	for i in 30:
		sim.step(DT, spec, 0.0, true, true, false, false, 1.0)
	# inject a known pop into cylinder 0: the booking path must count it, log it, and spend it
	sim.cylinders[0].backfire_j = 100.0
	sim.backfire_log_clear()
	var count0 := sim.backfire_count
	sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
	return {
		"count": sim.backfire_count - count0, "last_j": sim.last_backfire_j,
		"log": sim.backfire_log,
	}


func _init() -> void:
	var off := _run(false)
	var on := _run(true)
	check(off.count > 0, "the coast pops at all (%d)" % off.count)
	check(off.count == on.count, "pop count unchanged by logging (%d vs %d)" % [off.count, on.count])
	check(off.per_second == on.per_second, "per-second pop shape unchanged (%s vs %s)" % [str(off.per_second), str(on.per_second)])
	check(off.last_j == on.last_j, "last event energy unchanged (%.6f vs %.6f J)" % [off.last_j, on.last_j])
	check(off.unlit_kg == on.unlit_kg, "unlit mass total unchanged (%s vs %s kg)" % [str(off.unlit_kg), str(on.unlit_kg)])
	check(off.unlit_j == on.unlit_j, "unlit heat total unchanged (%.6f vs %.6f J)" % [off.unlit_j, on.unlit_j])
	var trace_ok := true
	for i in off.trace.size():
		if off.trace[i] != on.trace[i]:
			trace_ok = false
			break
	check(trace_ok, "coast rpm trace bit-identical frame by frame (%d frames)" % off.trace.size())

	# the log: one record per booked pop, with HC mass, energy, and consistent intervals
	check(on.log.size() == on.count, "one log record per booked pop (%d vs %d)" % [on.log.size(), on.count])
	var prev_t := -1.0
	var records_ok := true
	var hc_ok := true
	for e in on.log:
		if e.path != "valve" or e.energy_j <= 0.0 or e.hc_charge_kg <= 0.0 or e.hc_heat_j <= 0.0:
			records_ok = false
		if e.t <= prev_t:
			records_ok = false
		if prev_t >= 0.0 and absf(e.gap_s - (e.t - prev_t)) > 1.0e-9:
			records_ok = false
		if e.gap_s < 0.0 and prev_t >= 0.0:
			records_ok = false
		prev_t = e.t
	check(records_ok, "every record carries path/energy/HC mass and a consistent substep interval")
	var ignited := 0
	for h in on.hc_log:
		if h.ignited:
			ignited += 1
		if h.hc_charge_kg <= 0.0:
			hc_ok = false
	check(on.hc_log.size() >= on.log.size(), "HC handoffs recorded even when the gate does not fire (%d handoffs, %d pops)" % [on.hc_log.size(), on.log.size()])
	check(ignited == on.count, "ignited handoffs match the booked pops (%d vs %d)" % [ignited, on.count])
	check(hc_ok, "every handoff carries a positive HC charge mass")

	# two-stroke booking path
	var ts_off := _two_stroke(false)
	var ts_on := _two_stroke(true)
	check(ts_off.count == 1 and ts_on.count == 1, "the injected two-stroke pop is booked once (%d/%d)" % [ts_off.count, ts_on.count])
	check(ts_off.last_j == ts_on.last_j, "two-stroke event energy unchanged by logging (%.3f vs %.3f J)" % [ts_off.last_j, ts_on.last_j])
	check(ts_on.log.size() == 1, "the two-stroke pop is logged (%d records)" % ts_on.log.size())
	if ts_on.log.size() == 1:
		check(ts_on.log[0].path == "two_stroke" and ts_on.log[0].energy_j == 100.0, "the record carries the path and the injected energy")

	print("backfire_instrumentation_test: %s" % ("PASS" if _fails == 0 else "FAIL"))
	quit(0 if _fails == 0 else 1)