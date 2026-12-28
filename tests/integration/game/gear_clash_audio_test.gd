extends SceneTree

# Dog-ring rider feedback in the APP request path (t_6fc3d062). The physics card (t_3cc0fbf1) proved the fork
# force balance at the sim level; this test closes the loop the app owns:
#  - a clutch-out loaded downshift press reaches the gearbox setter (no app veto, no coast pre-filter),
#    the dogs refuse, and the gear stays put;
#  - the press is FELT: the clash event is played once (held-lever re-presses stay suppressed), and the
#    lever-feel toast "DOGS LOADED" shows — the app only observes the sim saying no;
#  - pulling the clutch collapses the balance and the SAME held request engages, with its click;
#  - the played stream is inside the synth's 0.89 peak and the voice gain keeps the mix under full scale.
# Run: godot --headless --path . -s res://tests/integration/game/gear_clash_audio_test.gd

const DT := 1.0 / 60.0
const GearEventAudio := preload("res://scripts/app/gear_event_audio.gd")
const PRESET := "honda_cbr250rr_mc14" # a non-QS street bike: the press goes straight to the dogs, no cut

var _fails := 0


func check(ok: bool, msg: String) -> void:
	print(("ok   " if ok else "FAIL ") + msg)
	if not ok:
		_fails += 1


# A first-time clip builds on a worker thread and that one occurrence is dropped: build it before draining.
func _warm(sim: EngineSim) -> void:
	for ev in sim.gear.events:
		while GearEventAudio.stream(ev) == null:
			await process_frame


func _init() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main._on_volume_changed(0.0) # the player's saved volume is not a test input
	# The app opens on the last-used engine; pin the MC14 and take the spec through the panel, as the game does.
	main._panel._on_preset_selected(main._panel._preset_ids.find(PRESET))
	main._panel.apply_to(main.spec)
	var spec: EngineSpec = main.spec
	var sim := EngineSim.new()
	main._sim = sim
	sim.gear.gear_ratios = spec.gear_ratios
	sim.gear.gear = 3 # engine stopped: the setter is ungated, so place the gear, then build the live state
	sim.speed = 27.0 # fast enough that the revs mismatch keeps the dogs from taking 2nd
	var ratio3: float = spec.primary_ratio * float(spec.gear_ratios[2]) * spec.final_drive
	sim.rpm = sim.speed / EngineSim.tire_radius_m(spec) * ratio3 * 60.0 / TAU
	sim.running = true
	main._throttle = 1.0
	for frame in 40: # WOT in 3rd: real drive load and a clutch-locked input shaft, no hand-set numbers
		sim.step(DT, spec, main._throttle, true, false, false, false, 1.0)
	var before_gear: int = sim.gear.gear
	check(before_gear == 3 and sim.gearbox_load > 5.0,
		"set up loaded: gear 3 at %.0f rpm, gearbox load %.1f N.m" % [sim.rpm, sim.gearbox_load])

	main._throttle = 0.0 # throttle shut: the wedge lets go, the slider reaches the faster-spinning dogs
	for frame in 30:
		sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
	# Coasting load swings frame to frame and sits near the fork's limit, so a press on any one frame can go either
	# way. Press on a frame whose dogs clearly refuse: 10 percent over what the fork has.
	var need := 0.0
	for frame in 120:
		var ctx: Dictionary = sim.gear._context()
		need = float(sim.gear.dog_gate(ctx["torque"], sim.gear._slip_for(2, ctx), ctx["engage"], true, true)["f_req"])
		if need > 1.1 * sim.gear.SHIFT_FORK_FORCE_N:
			break
		sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
	check(need > 1.1 * sim.gear.SHIFT_FORK_FORCE_N, "coasting with the dogs clearly loaded: %.0f N against the fork's %.0f N" % [need, sim.gear.SHIFT_FORK_FORCE_N])

	# --- the press: lever hits while coasting, clutch out. The app must not veto; the dogs do. ---
	main._shift(false) # 3 -> 2; _shift runs _update_shift_request(0.0) once, like the first frame of the press
	check(sim.gear.gear == 3, "the loaded downshift is refused and the gear stays put")
	check(main._pending_shift == -1, "the request stays pending: the held lever keeps pressing the fork")
	var bal: Dictionary = sim.gear.engagement_state()
	check(bool(bal.get("armed", false)) and float(bal.get("f_req", 0.0)) > float(bal.get("f_avail", 1e9)),
		"engagement_state() shows the refusal (F_req %.0f N > fork %.0f N)" % [
		float(bal.get("f_req", 0.0)), float(bal.get("f_avail", 0.0))])

	# --- rider feedback: the clash sounds once, the toast warns, re-presses do not machine-gun. ---
	await _warm(sim)
	main.drain_gear_events()
	check(main._dog_plays == 1, "the clash is played once on the press")
	var voices: Array = main._dog.get_children()
	check(voices.size() > 0 and voices[0].stream != null, "the clash stream exists")
	if voices.size() > 0 and voices[0].stream is AudioStreamWAV:
		var data: PackedByteArray = (voices[0].stream as AudioStreamWAV).data
		var peak := 0
		for i in range(0, data.size(), 2):
			peak = maxi(peak, absi(data.decode_s16(i)))
		var amp := peak / 32768.0
		var mixed := amp * db_to_linear(float(voices[0].volume_db))
		check(amp <= 0.891, "stream peak %.3f is inside the synth's 0.89 limit" % amp)
		check(mixed < 0.5, "the voiced mix sits at %.3f: headroom over the running engine, no clipping" % mixed)
	check(not main._hud._toast_label.text.contains("FAILED"), "no failure toast while the lever can still succeed")
	check(main._hud.is_refusal("REVS MISMATCHED: SHIFT FAILED"), "a failed shift gets the phone's refusal style")
	main._update_shift_request(DT) # the lever is still held: the fork re-presses and re-emits its clash
	main.drain_gear_events()
	check(main._dog_plays == 1, "a re-pressed clash inside the grind does not re-trigger (no machine-gun)")

	# --- the skilled escape: pull the clutch and the SAME held request goes in, with a click. ---
	sim.clutch_engage = 0.0
	sim.gearbox_load = 0.0 # physically: the open clutch cuts the through-torque that loaded the dogs
	main._dog_clock += 0.35 # the first grind has ended; the press window is still open
	main._update_shift_request(DT)
	check(sim.gear.gear == 2, "with the clutch pulled the held downshift engages")
	check(main._pending_shift == 0, "the engaged shift completes and releases the request")
	await _warm(sim)
	main.drain_gear_events()
	check(main._dog_plays >= 2, "the engagement click is heard (plays: %d)" % main._dog_plays)
	var heard_refuse := false
	for ev in sim.gear.drain_events(): # nothing must be left to leak into a later frame
		if str(ev.get("type", "")) == "refuse":
			heard_refuse = true
	check(not heard_refuse, "the completed attempt expired before any refuse event queued")
	main.free()
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS"))
	quit(1 if _fails > 0 else 0)
