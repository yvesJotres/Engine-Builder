extends SceneTree

# A fixed run of the simulator for a few presets, printed to many digits: run it before and after a change to the intake and compare the text, to
# prove a change that is meant to leave every existing bike alone does. Run: godot --headless --path . -s res://tools/diagnostics/intake_baseline.gd
# Prints one line per preset: id, rpm, manifold pressure, torque and fuel flow after 3 s at idle and 3 s at 60% throttle in neutral.

const IDS := ["honda_cbr1000rrr_sp", "kawasaki_ninja_300", "yamaha_rd350", "kawasaki_zx25r"]


func _init() -> void:
	for id in IDS:
		var spec := EngineSpec.new()
		var preset: Dictionary = Presets.PRESETS[id]
		for key in preset.keys():
			spec.set(key, preset[key])
		spec.individual_throttles = OS.get_environment("ITB") == "1" # set ITB=1 to run the same sequence on a throttle body per cylinder
		var sim := EngineSim.new()
		sim._sync_wheels(spec)
		print("start ", id)
		var dt := 1.0 / 60.0
		for i in 180:
			sim.step(dt, spec, 0.0, true, i < 60, false, false, 1.0)
		for i in 180:
			sim.step(dt, spec, 0.6, true, false, false, false, 1.0)
		print("%s rpm=%.9f p=%.6f torque=%.9f fuel=%.9f" % [id, sim.rpm, sim.intake.pressure, sim.torque, sim.fuel_flow])
	quit(0)
