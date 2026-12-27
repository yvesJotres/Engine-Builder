extends SceneTree

# The driven axle inside EngineSim, for a rear-wheel-drive car that gives its load figures (rear_load_share, cg_height_m).
#  1. A spec without the figures keeps the rigid driveline: the axle never runs.
#  2. With the figures and grip so large that no wheel can slip, the result equals the rigid driveline's: below the tyre limit the axle
#     changes nothing.
#  3. A full-throttle launch on a slippery surface makes the wheels spin: the road speed is lower and the engine revs higher than with grip.
#  4. On split grip an open differential spins one wheel and a locked one does not, and the locked car is the faster.
# Run: godot --headless --path . -s res://tests/unit/sim/driven_axle_sim_test.gd

var _fails := 0
const PRESET := "amg_v6_w17" # a rear-wheel-drive car with its own mass (733 kg); the other one runs on the simulator's default bike mass


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _spec(given: bool, diff := "open") -> EngineSpec:
	var s := EngineSpec.new()
	for k in Presets.PRESETS[PRESET]:
		s.set(k, Presets.PRESETS[PRESET][k])
	if given:
		s.rear_load_share = 0.55 # test value for this test only; no preset has one
		s.cg_height_m = 0.3
	s.differential_type = diff
	return s


# Starts the engine, selects first gear, then holds `throttle` for `seconds`. Returns the sim.
func _launch(spec: EngineSpec, throttle: float, seconds: float, grip_l := 1.0, grip_r := 1.0) -> EngineSim:
	var sim := EngineSim.new()
	sim.physics_dt = 1.0 / 2400.0
	sim.fuel.set_kind(spec.fuel)
	sim.surface_grip_left = grip_l
	sim.surface_grip_right = grip_r
	var guard := 0
	while (not sim.running or sim.rpm < spec.idle_target_rpm * 1.2) and guard < 40 * 2400:
		sim.step(sim.physics_dt, spec, 0.0, true, true, false, false, 1.0)
		guard += 1
	sim.gear.gear = 1
	for i in int(seconds / sim.physics_dt):
		sim.step(sim.physics_dt, spec, throttle, true, false, false, false, 1.0)
	return sim


func _init() -> void:
	await process_frame
	check(not _spec(false).driven_axle_given() and _spec(true).driven_axle_given(), "the axle is given only with both load figures")
	# the regression gate: with grip so large the tyres never limit the drive, the axle must give the rigid driveline's result exactly
	var a := _launch(_spec(false), 1.0, 2.0)
	check(a.axle.all_stuck(), "no load figures: the axle stays resynced with the road")
	var b := _launch(_spec(true), 1.0, 2.0, 100.0, 100.0)
	check(b.axle.all_stuck(), "with unlimited grip the wheels never slip")
	check(absf(a.speed - b.speed) < 1e-9 * maxf(a.speed, 1.0) and absf(a.omega - b.omega) < 1e-9 * maxf(a.omega, 1.0),
		"below the tyre limit the axle changes nothing: %.9f vs %.9f m/s" % [a.speed, b.speed])

	var grip := _launch(_spec(true), 1.0, 2.0, 1.0, 1.0)
	var ice := _launch(_spec(true), 1.0, 2.0, 0.1, 0.1)
	check(not ice.axle.all_stuck(), "a launch on a slippery surface spins the wheels")
	check(ice.speed < grip.speed, "less grip, less speed (%.2f vs %.2f m/s)" % [ice.speed, grip.speed])
	check(ice.axle.carrier_omega() * ice.axle.radius_m > ice.speed, "the spinning wheels run faster than the road")

	# the dogs feel what the clutch really carries: a spinning tyre takes little, not the clutch's whole capacity
	var cap := ice.clutch_capacity(_spec(true))
	check(absf(ice.gearbox_load) < cap * 0.5, "spinning on ice the gearbox load is the tyre's, %.0f of %.0f N.m capacity" % [ice.gearbox_load, cap])
	var open := _launch(_spec(true, "open"), 1.0, 2.0, 1.0, 0.1)
	var locked := _launch(_spec(true, "locked"), 1.0, 2.0, 1.0, 0.1)
	check(open.axle.omega[1] > open.axle.omega[0] * 1.2, "open, split grip: the slippery side spins up (%.1f vs %.1f rad/s)" % [open.axle.omega[1], open.axle.omega[0]])
	check(absf(locked.axle.omega[0] - locked.axle.omega[1]) < 1e-6, "locked: both wheels turn together")
	check(locked.speed > open.speed, "locked is faster than open on split grip (%.2f vs %.2f m/s)" % [locked.speed, open.speed])
	print("driven_axle_sim_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(1 if _fails > 0 else 0)
