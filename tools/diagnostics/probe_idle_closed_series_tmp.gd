extends SceneTree

# TEMP: time-resolved closed-throttle crank + hold for yamaha_rd350 (raw JSON spec),
# to see whether it settles or oscillates, and against idle_target_rpm.
# Run: godot --headless --path . -s res://tools/diagnostics/probe_idle_closed_series_tmp.gd

const DT := 1.0 / 60.0


func _init() -> void:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["yamaha_rd350"]:
		spec.set(key, Presets.PRESETS["yamaha_rd350"][key])
	var sim := EngineSim.new()
	sim.audio_enabled = false
	var target: float = spec.idle_target_rpm
	print("target %d" % int(target))
	for frame in 600:
		var starter := frame < 180
		var throttle := 0.0
		sim.step(DT, spec, throttle, true, starter, false, false, 1.0)
		var t := (frame + 1) * DT
		if t >= 3.0 and (frame % 30 == 14):
			print("%5.2f  rpm %7.0f  air_factor %.3f  trim %6.1f" % [t, sim.rpm, sim.ecu.air_factor(), sim.ecu.trim])
	print("final: running %s, rpm %.0f" % [str(sim.running), sim.rpm])
	quit(0)
