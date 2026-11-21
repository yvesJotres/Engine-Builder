extends SceneTree

# The sequence car_model_test runs on a car preset (start, idle, full throttle, release), with the engine's state printed along the
# way, to see what is happening when it stalls. "main=1" runs it through the real main scene with the preset picked from the panel,
# as the test does; without it, a bare EngineSim.
# Run: godot --headless --path . -s res://tools/diagnostics/stall_probe.gd -- preset=bugatti_centodieci main=1


func _init() -> void:
	await process_frame
	var preset_id := "bugatti_centodieci"
	var use_main := false
	var overrides := {}
	for a in OS.get_cmdline_user_args():
		var parts := a.split("=", true, 1)
		if parts.size() == 2 and parts[0] == "set":
			for pair in parts[1].split(","):
				var kv := pair.split(":")
				overrides[kv[0]] = float(kv[1]) if kv[1].is_valid_float() else kv[1]
		if parts.size() == 2 and parts[0] == "preset":
			preset_id = parts[1]
		elif parts.size() == 2 and parts[0] == "main":
			use_main = parts[1] == "1"
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[preset_id]:
		spec.set(key, Presets.PRESETS[preset_id][key])
	var sim: EngineSim
	var main = null
	if use_main:
		var library = EngineLibrary.get_instance()
		# experiment: the preset's data with some values changed to what the game used to hand the engine, before anything is built
		var edited: Dictionary = Presets.PRESETS.duplicate(true)
		for key in overrides:
			edited[preset_id][key] = overrides[key]
		library._library = edited
		library._ready = true
		main = load("res://scenes/main.tscn").instantiate()
		root.add_child(main)
		await process_frame
		main.set_process(false)
		main._panel._on_library_ready(edited)
		main._panel._on_preset_selected(main._panel._preset_ids.find(preset_id))
		for frame in 12:
			await process_frame
		sim = main._sim
		var fresh := EngineSpec.new()
		for key in Presets.PRESETS[preset_id]:
			fresh.set(key, Presets.PRESETS[preset_id][key])
		var diffs := []
		for prop in fresh.get_property_list():
			if not (prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE):
				continue
			var name: String = prop.name
			if str(fresh.get(name)) != str(main.spec.get(name)):
				diffs.append("%s: preset %s, in the game %s" % [name, str(fresh.get(name)), str(main.spec.get(name))])
		print("spec fields the game changes from the preset (%d): " % diffs.size() + " | ".join(diffs))
		print("rotating inertia: preset %.4f kg m2, in the game %.4f" % [fresh.rotating_inertia(), main.spec.rotating_inertia()])
		spec = main.spec
	else:
		for key in overrides:
			spec.set(key, overrides[key]) # experiment: what the game used to hand the engine in place of the preset's value
		sim = EngineSim.new()
		sim.fuel.set_kind(spec.fuel)
	print("%s (%s): idle target %.0f rpm, redline %.0f, physics_dt 1/%.0f, gear %s, vehicle %.0f kg" % [preset_id, "main scene" if use_main else "bare sim", spec.idle_target_rpm, spec.redline_rpm, 1.0 / sim.physics_dt, str(sim.gear.label()), spec.vehicle_kg])
	print("%5s %-9s %7s %5s %8s %9s %6s %7s %7s %6s %6s" % ["t s", "phase", "rpm", "run", "torque", "manifold", "boost", "lambda", "air_log", "trim", "kmh"])
	var frame := 0
	var phases := [["start", 180, 0.0, true], ["idle", 180, 0.0, false], ["throttle", 120, 1.0, false], ["release", 300, 0.0, false]]
	for ph in phases:
		for i in int(ph[1]):
			var starter: bool = ph[3] and i < 60
			sim.step(1.0 / 60.0, spec, float(ph[2]), true, starter, false, false, 1.0)
			frame += 1
			if frame % 12 == 0 or (not sim.running and i % 3 == 0 and ph[0] == "release" and i < 60):
				print("%5.2f %-9s %7.0f %5s %8.1f %9.0f %6.2f %7.2f %7.3f %6.1f %6.1f" % [frame / 60.0, ph[0], sim.rpm, str(sim.running), sim.torque, sim.intake.pressure, sim.intake.boost_ratio, sim.o2_lambda(), sim.ecu._air_log, sim.ecu.trim, sim.speed * 3.6])
	quit()
