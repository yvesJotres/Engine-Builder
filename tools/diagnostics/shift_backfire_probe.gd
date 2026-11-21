extends SceneTree

# What a quickshifter upshift does in the simulator: wide open in gear for HOLD s (so the port wall heats), then the ECU's spark cut for the preset's cut time.
# Prints, per frame around the cut: rpm, the throttle the ECU left, each cylinder's unlit fuel and port wall temperature, and the backfires (count, J).
# Run: godot --headless --path . -s res://tools/diagnostics/shift_backfire_probe.gd -- kawasaki_zx25r [hold_s=6] [gear=3]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var id := args[0] if args.size() > 0 else "kawasaki_zx25r"
	var hold := 6.0
	var gear := 3
	for a in args.slice(1):
		var kv := String(a).split("=")
		if kv[0] == "hold_s":
			hold = float(kv[1])
		elif kv[0] == "gear":
			gear = int(kv[1])
	var spec := EngineSpec.new()
	var preset: Dictionary = Presets.PRESETS[id]
	for key in preset.keys():
		spec.set(key, preset[key])
	var sim := EngineSim.new()
	sim._sync_wheels(spec)
	var dt := 1.0 / 240.0
	for i in 180: # start it and let it idle in neutral, as the fixed run does
		sim.step(1.0 / 60.0, spec, 0.0, true, i < 60, false, false, 1.0)
	sim.speed = 22.0 # rolling already, so the engaged clutch drives the engine up instead of dumping it
	sim._sync_wheels(spec)
	sim.gear.gear = gear
	var t := 0.0
	var upshifted := false
	var rows := 0
	print("preset %s, quickshifter %s, cut time %.3f s, hold %.1f s in gear %d" % [id, str(spec.quickshifter), spec.quickshifter_cut_time, hold, gear])
	print("idling at %.0f rpm, running %s" % [sim.rpm, str(sim.running)])
	while t < hold + 0.6:
		var shifting_at := t >= hold
		if shifting_at and not upshifted:
			upshifted = sim.ecu.trigger_quickshifter(spec)
		var before := sim.backfire_count
		sim.step(dt, spec, 1.0, true, false, false, false, 1.0)
		t += dt
		if int(t * 240.0) % 240 == 0 and not shifting_at:
			print("t=%.1f rpm %.0f speed %.1f" % [t, sim.rpm, sim.speed])
		if shifting_at and rows < 70:
			rows += 1
			var unlit := 0.0
			var heat := 0.0
			for c in sim.cylinders:
				unlit += c.fuel_unburnt_kg
				heat += c._port_heat
			print("t+%.3f rpm %6.0f qs %s unlit %s mg  port wall %.0f K  backfires %d (+%d)  last %.1f J" % [
				t - hold, sim.rpm, str(sim.ecu.is_quickshifter_active()), String.num(unlit * 1.0e6, 4), heat / sim.cylinders.size(), sim.backfire_count, sim.backfire_count - before, sim.last_backfire_j])
	quit(0)
