extends SceneTree

# TEMP bisection: which dropped key (panel keeps EngineSpec default) turns the raw-JSON
# RD350 idle hunt into the panel path's stable 1187? Runs a 5 s closed-throttle hold for
# the raw spec, then with each candidate key defaulted, then all of them.
# Run: godot --headless --path . -s res://tools/diagnostics/probe_spec_bisect_tmp.gd

const DT := 1.0 / 60.0

const CANDIDATES := {
	"balancer_kg": 0.2,
	"flywheel_kg": 2.5,
	"flywheel_radius_mm": 75.0,
	"header": "4-2-1",
	"launch_rpm": 8000.0,
	"launch_speed_kmh": 30.0,
	"piston_kg": 0.09,
	"rod_big_fraction": 0.4,
	"rod_kg": 0.2,
	"rod_ratio": 1.6,
	"slant_deg": 20.0,
	"twin_pin_deg": 360.0,
}


func _hold(overrides: Dictionary) -> Dictionary:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["yamaha_rd350"]:
		spec.set(key, Presets.PRESETS["yamaha_rd350"][key])
	for key in overrides:
		spec.set(key, overrides[key])
	var sim := EngineSim.new()
	sim.audio_enabled = false
	var lo := 1e9
	var hi := 0.0
	for frame in 600:
		var starter := frame < 300
		var throttle := 0.15 if starter else 0.0
		sim.step(DT, spec, throttle, true, starter, false, false, 1.0)
		if frame >= 300:
			lo = minf(lo, sim.rpm)
			hi = maxf(hi, sim.rpm)
	return {"final": sim.rpm, "lo": lo, "hi": hi, "running": sim.running}


func _init() -> void:
	print("idle_target_rpm (raw) = %s" % str(EngineSpec.new().get("idle_target_rpm")))
	var base := _hold({})
	print("raw            : final %.0f  hold %.0f..%.0f  running %s" % [base.final, base.lo, base.hi, str(base.running)])
	for key in CANDIDATES:
		var r := _hold({key: CANDIDATES[key]})
		print("%-18s: final %.0f  hold %.0f..%.0f  running %s" % [key, r.final, r.lo, r.hi, str(r.running)])
	var all := _hold(CANDIDATES)
	print("ALL defaulted  : final %.0f  hold %.0f..%.0f  running %s" % [all.final, all.lo, all.hi, str(all.running)])
	quit(0)
