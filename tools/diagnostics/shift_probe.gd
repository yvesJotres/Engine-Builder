extends SceneTree

# One upshift at wide open throttle, done the two ways the game offers: with the clutch (lever in, gear, lever out, throttle lifted for the change) and clutchless
# with the quickshifter (ignition cut, gear change, throttle held). Reports when the drive is back (clutch locked, slip under 100 rpm) and how much road speed the
# change cost against a run that never shifted gear's drive. Diagnostic only; it replays the sim's own calls, not main.gd's input handling.
# Run: godot --headless --path . -s res://tools/diagnostics/shift_probe.gd -- honda_cbr250rr_2020 3 clutch

func _init() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var preset := args[0]
	var from_gear := int(args[1])
	var mode := args[2] # clutch | quick
	var spec := EngineSpec.new()
	for k in Presets.PRESETS[preset]:
		spec.set(k, Presets.PRESETS[preset][k])
	for i in range(3, args.size()):
		var kv := args[i].split("=")
		spec.set(kv[0], float(kv[1]))
	var sim := EngineSim.new()
	sim.physics_dt = 1.0 / 2400.0
	sim.fuel.set_kind(spec.fuel)
	var g := 0
	while (not sim.running or sim.rpm < spec.idle_target_rpm * 1.5) and g < 40 * 2400:
		sim.step(sim.physics_dt, spec, 0.0, true, true, false, false, 1.0)
		g += 1
	var ratio: float = spec.primary_ratio * float(spec.gear_ratios[from_gear - 1]) * spec.final_drive
	sim.speed = 7000.0 * TAU / 60.0 / ratio * EngineSim.tire_radius_m(spec)
	sim.gear.gear = from_gear
	sim.clutch_engage = 1.0
	var shift_at := 1.5 # seconds into the run; it is at wide open throttle and climbing before that
	var lever_in := 0.15 # s the lever stays pulled
	var t := 0.0
	var dt := sim.physics_dt
	var shifted := false
	var released_at := -1.0
	var locked_at := -1.0
	var settled_at := -1.0
	var speed_at_shift := 0.0
	var trace := []
	var total := 5.0
	while t < total:
		var throttle := 1.0
		var clutch_held := false
		if mode == "clutch" and t >= shift_at and t < shift_at + lever_in:
			clutch_held = true
			throttle = 0.0 # the rider lifts for the change
		if t >= shift_at and not shifted:
			shifted = true
			speed_at_shift = sim.speed
			if mode == "quick":
				sim.gear.gear = from_gear + 1
				sim.ecu.trigger_quickshifter(spec)
			else:
				pass
		if mode == "clutch" and t >= shift_at + lever_in * 0.5 and sim.gear.gear == from_gear:
			sim.gear.gear = from_gear + 1
		if mode == "clutch" and t >= shift_at + lever_in and released_at < 0.0:
			released_at = t
		sim.step(dt, spec, throttle, true, false, clutch_held, false, 1.0)
		t += dt
		var slip_rpm: float = absf((sim.omega - sim.gearbox_input_omega * spec.primary_ratio) * 60.0 / TAU)
		if shifted and locked_at < 0.0 and t > shift_at + 0.05 and sim.clutch_engage > 0.95 and slip_rpm < 100.0 and sim.gear.gear == from_gear + 1:
			locked_at = t
		# how fast the engine falls to the new gear's speed: within 4 percent of road speed x the new overall ratio
		if shifted and settled_at < 0.0 and sim.gear.gear == from_gear + 1:
			var new_ratio: float = spec.primary_ratio * float(spec.gear_ratios[from_gear]) * spec.final_drive
			var target_rpm := sim.speed / EngineSim.tire_radius_m(spec) * new_ratio * 60.0 / TAU
			if absf(sim.rpm - target_rpm) <= 0.04 * target_rpm:
				settled_at = t
		if int(t / 0.25) != int((t - dt) / 0.25):
			trace.append("%.2f:%.0fkm/h,%.0frpm" % [t, sim.speed * 3.6, sim.rpm])
	var back := (locked_at - shift_at) if locked_at > 0.0 else -1.0
	var settle := (settled_at - shift_at) if settled_at > 0.0 else -1.0
	print("%s %s upshift %d->%d: engine within 4%% of the new gear's rpm %.2f s after the shift began; drive back %.2f s; speed %.1f km/h at the shift, %.1f km/h 3.5 s later; trace %s"
			% [preset, mode, from_gear, from_gear + 1, settle, back, speed_at_shift * 3.6, sim.speed * 3.6, str(trace.slice(5, 14))])
	quit(0)

