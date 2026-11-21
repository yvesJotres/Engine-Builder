extends SceneTree

# TEMP instrumentation: trace air_factor / bypass_area / trim vs rpm for yamaha_rd350 across
# starter release to confirm or refute the START_BOOST/CATCH latch limit cycle.
# Run: godot --headless --path . -s res://tools/diagnostics/probe_idle_trace_tmp.gd

const DT := 1.0 / 60.0


func _init() -> void:
	var spec := EngineSpec.new()
	var preset: Dictionary = Presets.PRESETS["yamaha_rd350"]
	for key in preset:
		spec.set(key, preset[key])
	var sim := EngineSim.new()
	sim.audio_enabled = false
	print("target %d" % spec.idle_target_rpm)
	print("%5s %8s %10s %10s %12s %8s" % ["t", "rpm", "air_factor", "ln(af)", "bypass_area", "trim"])
	var peak_rpm := 0.0
	var trough_rpm := 1e9
	var peak_airlog := -1e9
	var trough_airlog := 1e9
	for frame in 600:
		var starter := frame < 300
		var throttle := 0.15 if starter else 0.0
		sim.step(DT, spec, throttle, true, starter, false, false, 1.0)
		var t := (frame + 1) * DT
		if t >= 5.0 and frame % 3 == 2:
			var af := sim.ecu.air_factor()
			var airlog := log(af)
			print("%5.2f %8.0f %10.3f %10.3f %14.8f %8.1f" % [
				t, sim.rpm, af, airlog, sim.intake.bypass_area, sim.ecu.trim])
		if t >= 5.0:
			peak_rpm = maxf(peak_rpm, sim.rpm)
			trough_rpm = minf(trough_rpm, sim.rpm)
			peak_airlog = maxf(peak_airlog, log(sim.ecu.air_factor()))
			trough_airlog = minf(trough_airlog, log(sim.ecu.air_factor()))
	print("hold window: rpm %.0f..%.0f, ln(air_factor) %.3f..%.3f" % [
		trough_rpm, peak_rpm, trough_airlog, peak_airlog])
	print("final: running %s, rpm %.0f" % [str(sim.running), sim.rpm])
	quit(0)
