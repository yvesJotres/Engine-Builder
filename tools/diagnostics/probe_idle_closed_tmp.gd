extends SceneTree

# TEMP: does the RD350 hold idle when cranked at CLOSED throttle, the way the game's
# starter button actually drives it? The existing probe/two_stroke_idle_test crank at
# 0.15 throttle, which revs it to 2356 and then the release looks like a hunt.
# Run: godot --headless --path . -s res://tools/diagnostics/probe_idle_closed_tmp.gd

const DT := 1.0 / 60.0


func _run(throttle_during_crank: float) -> Dictionary:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["yamaha_rd350"]:
		spec.set(key, Presets.PRESETS["yamaha_rd350"][key])
	var sim := EngineSim.new()
	sim.audio_enabled = false
	var lo := 1e9
	var hi := 0.0
	var crank_peak := 0.0
	for frame in 600:
		var starter := frame < 180  # 3 s crank, like the game
		var throttle := throttle_during_crank if starter else 0.0
		sim.step(DT, spec, throttle, true, starter, false, false, 1.0)
		if frame < 180:
			crank_peak = maxf(crank_peak, sim.rpm)
		if frame >= 180:
			lo = minf(lo, sim.rpm)
			hi = maxf(hi, sim.rpm)
	return {"crank_peak": crank_peak, "final": sim.rpm, "lo": lo, "hi": hi, "running": sim.running}


func _init() -> void:
	print("idle_target_rpm = %s" % str(Presets.PRESETS["yamaha_rd350"].get("idle_target_rpm", "?")))
	for thr in [0.0, 0.15]:
		var r := _run(thr)
		print("crank throttle %.2f: crank_peak %.0f  final %.0f  hold-after-release %.0f..%.0f  running %s" % [
			thr, r.crank_peak, r.final, r.lo, r.hi, str(r.running)])
	quit(0)
