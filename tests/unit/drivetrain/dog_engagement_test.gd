extends SceneTree
# Regression for the dog-ring engagement gate (t_3cc0fbf1). Two layers:
#  1. The pure force balance Gearbox.dog_gate — pins the equation and its physical asymmetry (drive vs coast
#     flank, downshift-butts / upshift-rides inertial direction K, clutch unlock, neutral has no dogs).
#  2. The model wiring — a refused request latches a fork attempt that the SAME physics completes on a clutch
#     pull, a torque cut (quickshifter) or a matched-rpm blip; legacy/DCT paths stay raw; street-drum dead click.
# Driven with controlled sim state (no combustion spin-up): deterministic and fast. The full riding scenarios
# (start, launch, WOT pull) live in tools/probe_dog_engagement.gd with WAV evidence.

var _fails := 0
const G := preload("res://scripts/drivetrain/gearbox.gd")


func _init() -> void:
	_static_force_balance()
	_model_wiring()
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)


func check(ok: bool, message: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + message)


func near(a: float, b: float, tol: float = 1e-6) -> bool:
	return absf(a - b) <= tol


# ---- layer 1: the equation ---------------------------------------------------------------------------
func _static_force_balance() -> void:
	var phi := atan(G.DOG_MU)
	var drive_tan := tan(deg_to_rad(G.DOG_DRIVE_ANGLE_DEG) + phi)
	var t_ref := G.SHIFT_FORK_FORCE_N * G.DOG_RADIUS_M / drive_tan

	# Neutral has no dogs: nothing to wedge, nothing to clash into — always passes.
	var n: Dictionary = G.dog_gate(50.0, -100.0, 1.0, false, false)
	check(near(n["f_wedge"], 0.0) and near(n["f_clash"], 0.0) and n["engages"], "neutral dogs carry no force")

	# Drive-flank wedge, exact: |T|/r * tan(alpha_drive + atan(mu)).
	var w: Dictionary = G.dog_gate(30.0, 0.0, 1.0, true, false)
	check(near(w["f_wedge"], 30.0 / G.DOG_RADIUS_M * drive_tan, 1e-4), "drive wedge = |T|/r*tan(8deg+phi)")
	check(near(w["f_clash"], 0.0), "no entry dogs -> no clash term")

	# Coast flank is near-straight (3deg) so the same |T| wedges LESS than the drive back-cut (8deg).
	var coast: Dictionary = G.dog_gate(-30.0, 0.0, 1.0, true, false)
	check(coast["f_wedge"] < w["f_wedge"], "coast flank (3deg) wedges less than drive (8deg)")

	# Downshift (slip<0) butts at FULL clash even at zero torque: engine inertia resists being spun up.
	var down: Dictionary = G.dog_gate(0.0, -100.0, 1.0, true, true)
	check(near(down["f_clash"], G.DOG_CLASH_DAMPING * 100.0 * G.DOG_RADIUS_M, 1e-4),
		"downshift clash is full at zero torque (K=1)")

	# Upshift (slip>0) at zero torque rides the chamfers: K=0, no clash — this is the QS asymmetry, derived.
	var up0: Dictionary = G.dog_gate(0.0, 100.0, 1.0, true, true)
	check(near(up0["f_clash"], 0.0), "upshift clash vanishes at zero torque (K=0)")

	# Upshift K rises with torque to 1 at t_ref (the torque whose drive wedge alone reaches the fork budget).
	var up_ref: Dictionary = G.dog_gate(t_ref, 100.0, 1.0, true, true)
	var up_half: Dictionary = G.dog_gate(t_ref * 0.5, 100.0, 1.0, true, true)
	check(near(up_ref["f_clash"], G.DOG_CLASH_DAMPING * 100.0 * G.DOG_RADIUS_M, 1e-3), "upshift K=1 at t_ref")
	check(near(up_half["f_clash"], up_ref["f_clash"] * 0.5, 1e-3), "upshift K scales linearly with torque")

	# Clutch unlocked decouples the slider from the engine: no clash regardless of slip.
	var open: Dictionary = G.dog_gate(0.0, -100.0, 0.0, true, true)
	check(near(open["f_clash"], 0.0), "clutch pulled kills the clash term")

	# The fork threshold is exactly t_ref on the drive flank with no slip.
	check(G.dog_gate(t_ref * 0.99, 0.0, 1.0, true, false)["engages"], "just under t_ref engages")
	check(not G.dog_gate(t_ref * 1.05, 0.0, 1.0, true, false)["engages"], "just over t_ref refuses")

	# Monotonic: a bigger downshift mismatch needs more fork force.
	var s1: Dictionary = G.dog_gate(10.0, -50.0, 1.0, true, true)
	var s2: Dictionary = G.dog_gate(10.0, -150.0, 1.0, true, true)
	check(s2["f_req"] > s1["f_req"], "downshift force rises with mismatch")


# ---- layer 2: the wiring -----------------------------------------------------------------------------
func _fresh() -> EngineSim:
	var sim := EngineSim.new() # _init attaches the gearbox weakly
	var spec := EngineSpec.new() # defaults: motorcycle, manual, K45R ratios
	spec.rear_tire_width_mm = 140.0
	spec.rear_tire_aspect = 0.7
	spec.rear_rim_in = 17.0
	spec.quickshifter = false
	sim.last_spec = spec
	sim.running = true
	sim.gear.gear_ratios = spec.gear_ratios
	return sim


func _set_gear_raw(sim: EngineSim, g: int) -> void:
	sim.gear.engagement_gate_enabled = false
	sim.gear.gear = g
	sim.gear.engagement_gate_enabled = true
	sim.gear.drain_events()


func _blip_down(blip := true) -> EngineSim:
	var sim := _fresh()
	sim.last_spec.quickshifter = true
	_set_gear_raw(sim, 3)
	sim.speed = 45.0
	sim.gearbox_input_omega = _target_omega(sim, 3)
	sim.gearbox_load = -3.0
	sim.clutch_engage = 1.0
	sim.gear.gear = 2
	if blip:
		sim.ecu.trigger_quickshifter_downshift(sim.last_spec)
	sim.gear.tick(1.0 / 60.0)
	return sim


func _target_omega(sim: EngineSim, g: int) -> float:
	var spec: EngineSpec = sim.last_spec
	return sim.speed / EngineSim.tire_radius_m(spec) * spec.final_drive * sim.gear.ratio_at(g)


func _model_wiring() -> void:
	# (a) Loaded clutchless downshift refuses, latches the attempt, emits a clash. gear does NOT change.
	var sim := _fresh()
	_set_gear_raw(sim, 2)
	sim.speed = 20.0
	sim.gearbox_input_omega = _target_omega(sim, 2) # matched to 2nd, far below 1st -> big negative slip
	sim.gearbox_load = -5.0 # coasting: light enough that the slider unseats and reaches the target dogs
	sim.clutch_engage = 1.0
	sim.gear.gear = 1
	check(sim.gear.gear == 2, "loaded downshift refuses: gear stays 2")
	check(sim.gear.attempt_target() == 1, "refusal latches a fork attempt at 1st")
	check(not sim.gear.engagement_state()["engages"], "engagement_state observes the refusal")
	var ev := sim.gear.drain_events()
	check(ev.size() == 1 and ev[0]["type"] == "clash", "refusal emits a clash transient")

	# (a2) Under drive the wedge holds the slider: it never reaches the target dogs, so no clash. The dogs carry
	# crank torque times the primary reduction.
	sim.gearbox_load = 25.0
	sim.gear.gear = 1
	ev = sim.gear.drain_events()
	check(ev.size() == 1 and ev[0]["type"] == "held", "a wedged slider emits held, not clash")
	check(near(ev[0]["torque_nm"], 25.0 * sim.last_spec.primary_ratio, 1e-4), "dog torque is at the mainshaft")
	sim.gearbox_load = -5.0
	sim.gear.tick(1.0 / 60.0)
	ev = sim.gear.drain_events()
	check(ev.size() == 1 and ev[0]["type"] == "clash", "unloading lets the slider hit the mismatched dogs")

	# (b) The SAME attempt completes when the clutch is pulled (through-torque and clash collapse).
	sim.gearbox_load = 0.0
	sim.clutch_engage = 0.0
	sim.gear.tick(1.0 / 60.0)
	check(sim.gear.gear == 1, "clutch pull lets the latched attempt engage 1st")
	ev = sim.gear.drain_events()
	check(ev.size() == 1 and ev[0]["type"] == "engage", "completion emits an engage event")

	# (c) Matched-rpm blip goes straight in, clean (low intensity), no refusal.
	sim = _fresh()
	_set_gear_raw(sim, 2)
	sim.speed = 20.0
	sim.gearbox_input_omega = _target_omega(sim, 1) # blip matched the input shaft to 1st
	sim.gearbox_load = 5.0
	sim.clutch_engage = 1.0
	sim.gear.gear = 1
	check(sim.gear.gear == 1, "matched-rpm blip downshift engages")
	ev = sim.gear.drain_events()
	check(ev.size() == 1 and ev[0]["type"] == "engage" and ev[0]["intensity"] < 0.05,
		"blip engagement is clean (intensity ~ 0)")

	# (d) QS-style upshift: refuses under drive torque, the SAME attempt completes when torque is cut to zero.
	sim = _fresh()
	_set_gear_raw(sim, 2)
	sim.speed = 20.0
	sim.gearbox_input_omega = _target_omega(sim, 2) # above 3rd -> positive slip (upshift)
	sim.gearbox_load = 25.0
	sim.clutch_engage = 1.0
	sim.gear.gear = 3
	check(sim.gear.gear == 2 and sim.gear.attempt_target() == 3, "loaded clutchless upshift refuses")
	sim.gearbox_load = 0.0 # the quickshifter's torque cut
	sim.gear.tick(1.0 / 60.0)
	check(sim.gear.gear == 3, "torque cut lets the SAME upshift attempt engage (emergent QS)")
	ev = sim.gear.drain_events()
	var engaged_at_zero := false
	for e in ev:
		if e["type"] == "engage" and absf(e["torque_nm"]) < 1.0:
			engaged_at_zero = true
	check(engaged_at_zero, "QS upshift engages at ~zero through-torque (the cut did the work)")

	# Attempt times out if nothing relieves the load: a refuse event, gear unchanged.
	sim = _fresh()
	_set_gear_raw(sim, 2)
	sim.speed = 20.0
	sim.gearbox_input_omega = _target_omega(sim, 2)
	sim.gearbox_load = 25.0
	sim.clutch_engage = 1.0
	sim.gear.gear = 1
	for i in 40: # 40/60 s > SHIFT_ATTEMPT_TIME (0.5 s)
		sim.gear.tick(1.0 / 60.0)
	check(sim.gear.gear == 2 and sim.gear.attempt_target() == -1, "held refusal times out, gear unchanged")
	check(sim.gear.drain_events()[-1]["type"] == "refuse", "timeout emits a refuse event")

	# Auto-blip downshift: the slider waits in the gap so the blip can bring the input shaft up, then takes the gear.
	sim = _blip_down()
	check(sim.gear.gear == 0 and sim.gear.label() == "-", "a blipped downshift leaves the old gear and shows -")
	sim.gearbox_input_omega = _target_omega(sim, 2)
	sim.gear.tick(1.0 / 60.0)
	ev = sim.gear.drain_events()
	check(sim.gear.gear == 2 and ev[-1]["type"] == "engage" and ev[-1]["from"] == 3, "matched revs engage 2nd from 3rd")
	sim = _blip_down()
	for i in 40:
		sim.gear.tick(1.0 / 60.0)
	check(sim.gear.gear == 3 and sim.gear.label() == "3", "never matched: back in the old gear, not left in neutral")
	sim = _blip_down()
	sim.gear.gear = 2
	for i in 40:
		sim.gear.tick(1.0 / 60.0)
	check(sim.gear.gear == 3, "a second press in the gap does not strand the box in neutral")
	sim = _blip_down()
	sim.running = false
	sim.gear.tick(1.0 / 60.0)
	check(sim.gear.gear == 3, "a stall in the gap does not strand the box in neutral")
	sim = _blip_down(false)
	check(sim.gear.gear == 3, "without a blip the slider stays in the old gear")

	# Legacy bypass reproduces the old unconditional engagement (before/after evidence).
	sim = _fresh()
	_set_gear_raw(sim, 2)
	sim.speed = 20.0
	sim.gearbox_input_omega = _target_omega(sim, 2)
	sim.gearbox_load = 25.0
	sim.clutch_engage = 1.0
	sim.gear.engagement_gate_enabled = false
	sim.gear.gear = 1
	check(sim.gear.gear == 1, "gate disabled = legacy unconditional downshift (the old bug)")

	# DCT is not a rider-forced dog slider: raw engagement under load.
	sim = _fresh()
	sim.last_spec.transmission_type = "dual_clutch"
	_set_gear_raw(sim, 2)
	sim.gearbox_load = 100.0
	sim.clutch_engage = 1.0
	sim.gear.gear = 1
	check(sim.gear.gear == 1, "dual-clutch shifts under load (no dog gate)")

	# Street drum: a driven click down from 1st is a dead click, never neutral (wedge alone exceeds the fork).
	sim = _fresh()
	_set_gear_raw(sim, 1)
	sim.speed = 20.0
	sim.gearbox_input_omega = _target_omega(sim, 1)
	sim.gearbox_load = 40.0
	sim.clutch_engage = 1.0
	sim.gear.gear = 0
	check(sim.gear.gear == 1, "loaded down from 1st never passes through neutral")