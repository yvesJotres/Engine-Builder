extends SceneTree

# TEMP: is the ~1 s idle oscillation expansion-chamber-driven? Toggle expansion_chamber on/off,
# and reed stiffness default vs preset, closed throttle, 12 s. Print hold band and series.
# Run: godot --headless --path . -s res://tools/diagnostics/probe_idle_chamber_tmp.gd

const DT := 1.0 / 60.0


func _run(overrides: Dictionary) -> Dictionary:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["yamaha_rd350"]:
		spec.set(key, Presets.PRESETS["yamaha_rd350"][key])
	for key in overrides:
		spec.set(key, overrides[key])
	var sim := EngineSim.new()
	sim.audio_enabled = false
	var lo := 1e9
	var hi := 0.0
	var series := []
	for frame in 720:
		var starter := frame < 180
		sim.step(DT, spec, 0.0, true, starter, false, false, 1.0)
		if frame >= 180:
			lo = minf(lo, sim.rpm)
			hi = maxf(hi, sim.rpm)
		if frame >= 180 and frame % 30 == 14:
			series.append(sim.rpm)
	return {"final": sim.rpm, "lo": lo, "hi": hi, "series": series}


func _init() -> void:
	for label in ["chamber-off", "chamber-on", "chamber-off+stock-reed"]:
		var overrides: Dictionary
		match label:
			"chamber-off":
				overrides = {"expansion_chamber": false}
			"chamber-on":
				overrides = {}
			"chamber-off+stock-reed":
				overrides = {"expansion_chamber": false, "reed_stiffness": 50000.0}
		var r := _run(overrides)
		print("%-22s final %.0f  hold %.0f..%.0f  series %s" % [label, r.final, r.lo, r.hi, " ".join(r.series.map(func(x): return "%.0f" % x))])
	quit(0)
