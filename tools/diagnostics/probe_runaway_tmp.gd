extends SceneTree

# TEMP: reproduce the "starter held 11.7 s at closed throttle, then 15 s closed throttle
# sits at 8747 rpm" observation, and trace what the idle loop and intake are doing.
# Run: godot --headless --path . -s res://tools/diagnostics/probe_runaway_tmp.gd

const DT := 1.0 / 60.0


func _init() -> void:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["yamaha_rd350"]:
		spec.set(key, Presets.PRESETS["yamaha_rd350"][key])
	var sim := EngineSim.new()
	sim.audio_enabled = false
	var target: float = spec.idle_target_rpm
	print("target %d  decel_cut %s  header %s  chamber %s" % [int(target), str(spec.decel_cut), spec.header, str(spec.expansion_chamber)])
	for frame in 700 + 900:
		var starter := frame < 700
		sim.step(DT, spec, 0.0, true, starter, false, false, 1.0)
		var t := (frame + 1) * DT
		if frame % 60 == 59 or frame == 699 or frame == 1599:
			var p: float = sim.intake.pressure if sim.intake != null else -1.0
			print("%6.2f  rpm %7.0f  air %.3f  trim %6.1f  run %s  man_kPa %6.1f  starter %s" % [
				t, sim.rpm, sim.ecu.air_factor(), sim.ecu.trim, str(sim.running), p / 1000.0, str(starter)])
	print("final: running %s, rpm %.0f" % [str(sim.running), sim.rpm])
	quit(0)
