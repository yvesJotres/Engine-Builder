extends SceneTree

# TEMP: does dropping the 4 reciprocating masses (as PanelSpec.apply still does) actually
# stabilize the closed-throttle idle over a LONG window, or did @builder's 2 s tail just not
# run long enough to see the oscillation? raw JSON vs raw+panel-masses, 10 s, closed throttle.
# Run: godot --headless --path . -s res://tools/diagnostics/probe_idle_masses_tmp.gd

const DT := 1.0 / 60.0

const PANEL_MASSES := {
	"piston_kg": 0.09,
	"rod_kg": 0.2,
	"rod_big_fraction": 0.4,
	"balancer_kg": 0.2,
}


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
	for frame in 720:  # 12 s: 3 s crank + 9 s closed
		var starter := frame < 180
		sim.step(DT, spec, 0.0, true, starter, false, false, 1.0)
		if frame >= 180:
			lo = minf(lo, sim.rpm)
			hi = maxf(hi, sim.rpm)
		if frame >= 180 and frame % 30 == 14:
			series.append(sim.rpm)
	return {"final": sim.rpm, "lo": lo, "hi": hi, "series": series}


func _init() -> void:
	var raw := _run({})
	print("raw         : final %.0f  hold %.0f..%.0f  series %s" % [raw.final, raw.lo, raw.hi, " ".join(raw.series.map(func(x): return "%.0f" % x))])
	var masses := _run(PANEL_MASSES)
	print("panel-masses: final %.0f  hold %.0f..%.0f  series %s" % [masses.final, masses.lo, masses.hi, " ".join(masses.series.map(func(x): return "%.0f" % x))])
	quit(0)
