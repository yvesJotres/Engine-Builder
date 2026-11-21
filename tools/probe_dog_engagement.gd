extends SceneTree

# Dog-ring engagement acceptance probe (t_3cc0fbf1). Drives the SIM directly — no app layer — so the gearbox is
# the only authority on engagement. Five scenarios, each run twice: gate ON (after) and gate OFF (before, the
# legacy unconditional engagement). Writes logs + WAV evidence to reports/gearbox_load_lockout/.
#
#   a  WOT, clutch out, non-QS: downshift requested, gear must NOT change; clash transient (WAV)
#   a2 Yves: high rpm, throttle RELEASED, clutch out: downshift must still refuse (coast wedge + clash)
#   b  same moment, clutch pulled: engages (attempt completes as the plates open)
#   c  feathered-clutch throttle blip, request at matched rpm: engages cleanly (low intensity)
#   d  QS bike, WOT, no clutch: upshift engages via the ECU torque cut, emergent (delayed, not instant)

const ENGINE_SIM := preload("res://scripts/sim/engine_sim.gd")
const ENGINE_SPEC := preload("res://scripts/sim/engine_spec.gd")
const PRESETS := preload("res://scripts/presets/presets.gd")
const CLASH_SOUND := preload("res://scripts/audio/dog_clash_sound.gd")
const WAV_WRITER := preload("res://scripts/audio/wav_writer.gd")

const DT := 1.0 / 60.0
const OUT_DIR := "res://reports/gearbox_load_lockout/"
const NON_QS := "honda_cbr250rr_mc14"
const QS_BIKE := "yamaha_yzf_r1m"

var log_lines: Array = []
var failures: Array = []


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR + "logs/"))
	var ok := true
	ok = scenario_a() and ok
	ok = scenario_a2() and ok
	ok = scenario_b() and ok
	ok = scenario_c() and ok
	ok = scenario_d() and ok
	say("")
	say("FAILURES: " + ("none" if failures.is_empty() else str(failures)))
	var f := FileAccess.open(OUT_DIR + "logs/scenarios.log", FileAccess.WRITE)
	f.store_string("\n".join(log_lines) + "\n")
	f.close()
	print("RESULT: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)


func say(s: String) -> void:
	print(s)
	log_lines.append(s)


func fail(scenario: String, why: String) -> bool:
	failures.append(scenario + ": " + why)
	say("  FAIL [" + scenario + "] " + why)
	return false


func make_spec(bike_id: String) -> EngineSpec:
	var spec := ENGINE_SPEC.new()
	var preset: Dictionary = PRESETS.PRESETS[bike_id]
	var props := {}
	for p in spec.get_property_list():
		props[p.name] = true
	for key in preset:
		if props.has(key):
			spec.set(key, preset[key])
	spec.launch_control = false # the probe drives the clutch itself
	return spec


# Start the engine, settle to idle, launch in 1st (a 2nd-gear idle launch stalls — real), then walk up to `gear`
# with light-throttle upshifts through the same dog gate, and finally pull to `rpm_target` at `throttle`.
func spin_up(bike_id: String, gear: int, rpm_target: float, throttle: float) -> Dictionary:
	var spec := make_spec(bike_id)
	var sim := ENGINE_SIM.new()
	var t := 0.0
	# Hold the starter until the engine actually fires AND is turning fast enough to sustain itself: `running`
	# latches at first combustion (~400 rpm), and releasing the starter there stalls it (the app cranks ~2 s).
	while (not sim.running or sim.rpm < 1200.0) and t < 5.0:
		sim.step(DT, spec, 0.0, true, true, true, false, 1.0)
		t += DT
	if not sim.running:
		return {"ok": false, "why": "engine did not start"}
	# Starter off, clutch still pulled: let the idle governor settle before any load goes on.
	for i in 90:
		sim.step(DT, spec, 0.0, true, false, true, false, 1.0)
	sim.gear.gear = 1 # idle engagement, clutch pulled: inside the fork budget, no stall
	for i in 6:
		sim.step(DT, spec, 0.0, true, false, true, false, 1.0)
	# Clutch out at idle in 1st: the bike creeps, the governor holds the idle.
	for i in 12:
		sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
	if not sim.running:
		return {"ok": false, "why": "stalled at idle engagement (rpm %.0f)" % sim.rpm}
	# Walk up to the requested gear: light throttle to a shift point, close it, request the next gear.
	var shift_rpm := 0.3 * spec.redline_rpm
	for g in range(2, gear + 1):
		t = 0.0
		while sim.rpm < shift_rpm and t < 20.0:
			sim.step(DT, spec, 0.3, true, false, false, false, 1.0)
			t += DT
		for i in 6:
			sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
		sim.gear.gear = g
		for i in 12:
			sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
		if sim.gear.gear != g:
			return {"ok": false, "why": "light-load upshift %d->%d refused (rpm %.0f, load %.2f)" % [g - 1, g, sim.rpm, sim.gearbox_load]}
	t = 0.0
	while sim.rpm < rpm_target and t < 30.0:
		sim.step(DT, spec, throttle, true, false, false, false, 1.0)
		t += DT
	return {"ok": sim.rpm >= rpm_target * 0.97, "sim": sim, "spec": spec,
		"rpm": sim.rpm, "speed": sim.speed, "torque": sim.gearbox_load, "t": t}


func state_line(sim: EngineSim, spec: EngineSpec) -> String:
	return "rpm %.0f, speed %.1f m/s, gearbox_load %.2f N.m, clutch_engage %.3f, gear %d" % [
		sim.rpm, sim.speed, sim.gearbox_load, sim.clutch_engage, sim.gear.gear]


# Run the same scripted request with the gate disabled: the legacy behavior, for the before/after table.
func before_run(bike_id: String, gear: int, rpm_target: float, request: int, qs: bool) -> Dictionary:
	var st := spin_up(bike_id, gear, rpm_target, 1.0)
	if not st.ok:
		return st
	var sim: EngineSim = st.sim
	var spec: EngineSpec = st.spec
	sim.gear.engagement_gate_enabled = false
	var g0 := sim.gear.gear
	sim.gear.gear = request
	if qs:
		sim.ecu.trigger_quickshifter(spec)
	var changed_instantly := sim.gear.gear == request
	for i in 30:
		sim.step(DT, spec, 1.0, true, false, false, false, 1.0)
	return {"ok": true, "from": g0, "to": sim.gear.gear, "instant": changed_instantly}


func write_wav(name: String, event: Dictionary) -> bool:
	var samples: PackedVector2Array = CLASH_SOUND.render(event)
	var again: PackedVector2Array = CLASH_SOUND.render(event)
	if samples.size() != again.size():
		return fail("wav:" + name, "render size mismatch")
	var peak := 0.0
	var mean := 0.0
	for i in samples.size():
		if samples[i] != again[i]:
			return fail("wav:" + name, "render not deterministic at sample %d" % i)
		peak = maxf(peak, absf(samples[i].x))
		mean += samples[i].x
	mean /= float(samples.size())
	if peak >= 1.0:
		return fail("wav:" + name, "clipping: peak %.4f" % peak)
	if absf(mean) > 1e-4:
		return fail("wav:" + name, "DC offset %.6f" % mean)
	var w := WAV_WRITER.new()
	var err := w.open(OUT_DIR + name, CLASH_SOUND.SAMPLE_RATE, 2, 16)
	if err != "":
		return fail("wav:" + name, err)
	w.write_header()
	w.store_samples(samples)
	w.finish()
	say("WAV %s: %d samples, peak %.3f, mean %.6f (deterministic, no clip, no DC)" % [name, samples.size(), peak, mean])
	return true


func first_event(events: Array, type: String) -> Dictionary:
	for e in events:
		if e.type == type:
			return e
	return {}


# ---- a: WOT downshift refusal, non-QS ----
func scenario_a() -> bool:
	say("== a: WOT clutchless downshift, non-QS (MC14 2->1 @ ~11000 rpm) ==")
	var before := before_run(NON_QS, 2, 11000.0, 1, false)
	var st := spin_up(NON_QS, 2, 11000.0, 1.0)
	if not st.ok:
		return fail("a", "spin-up failed: " + str(st.get("why", "rpm short")))
	var sim: EngineSim = st.sim
	var spec: EngineSpec = st.spec
	say("  state at request: " + state_line(sim, spec))
	var g0 := sim.gear.gear
	sim.gear.gear = 1 # the request; the sim must say NO
	var events := sim.gear.drain_events()
	var refused := sim.gear.gear == g0
	var clash := first_event(events, "clash")
	say("  after request: gear %d (requested 1), events %d, clash F_req %.0f N vs fork %.0f N" % [
		sim.gear.gear, events.size(), float(clash.get("f_req_n", -1)), float(clash.get("f_avail_n", -1))])
	# Hold WOT for the whole attempt window: it must never go in.
	for i in 40:
		sim.step(DT, spec, 1.0, true, false, false, false, 1.0)
	var still := sim.gear.gear == g0
	var ev2 := sim.gear.drain_events()
	say("  after 0.67 s WOT hold: gear %d, refuse events %d" % [sim.gear.gear, ev2.size()])
	say("  BEFORE (gate off): gear %d -> %d instantly=%s" % [before.from, before.to, before.instant])
	var ok := true
	if not refused:
		ok = fail("a", "gear changed under WOT load")
	if not still:
		ok = fail("a", "gear changed during the WOT attempt window")
	if clash.is_empty():
		ok = fail("a", "no clash event emitted")
	elif not write_wav("clash_wot.wav", clash):
		ok = false
	if not before.instant:
		ok = fail("a", "before-run did not reproduce the legacy instant shift")
	return ok


# ---- a2: Yves' exact case — throttle released, rpm still high, lever held ----
func scenario_a2() -> bool:
	say("== a2: Yves — high rpm, throttle RELEASED, clutch out, downshift held (MC14 2->1) ==")
	var st := spin_up(NON_QS, 2, 11000.0, 1.0)
	if not st.ok:
		return fail("a2", "spin-up failed")
	var sim: EngineSim = st.sim
	var spec: EngineSpec = st.spec
	# Close the throttle; engine braking begins. Request the downshift immediately: rpm is still high.
	sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
	say("  state at request (throttle 0): " + state_line(sim, spec))
	var g0 := sim.gear.gear
	sim.gear.gear = 1
	var events := sim.gear.drain_events()
	var clash := first_event(events, "clash")
	var refused := sim.gear.gear == g0
	say("  after request: gear %d, clash F_req %.0f N (wedge %.0f + clash %.0f)" % [
		sim.gear.gear, float(clash.get("f_req_n", -1)),
		float(clash.get("f_wedge_n", -1)), float(clash.get("f_clash_n", -1))])
	# Hold the lever (the latched attempt) through the window with the throttle closed.
	for i in 40:
		sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
	var still := sim.gear.gear == g0
	say("  after 0.67 s coast hold: gear %d, rpm %.0f" % [sim.gear.gear, sim.rpm])
	var ok := true
	if not refused or not still:
		ok = fail("a2", "coast downshift went in while rpm still high — Yves' bug not fixed")
	if clash.is_empty():
		ok = fail("a2", "no clash event")
	elif not write_wav("clash_coast.wav", clash):
		ok = false
	return ok


# ---- b: clutch pulled at the same moment ----
func scenario_b() -> bool:
	say("== b: same state, clutch pulled at the request moment (MC14 2->1) ==")
	var st := spin_up(NON_QS, 2, 11000.0, 1.0)
	if not st.ok:
		return fail("b", "spin-up failed")
	var sim: EngineSim = st.sim
	var spec: EngineSpec = st.spec
	sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
	var g0 := sim.gear.gear
	sim.gear.gear = 1 # request...
	var clutch_held := true # ...and the clutch comes in at the same moment
	var engage_frame := -1
	for i in 60:
		sim.step(DT, spec, 0.0, true, false, clutch_held, false, 1.0)
		if sim.gear.gear == 1 and engage_frame < 0:
			engage_frame = i
	var events := sim.gear.drain_events()
	var eng := first_event(events, "engage")
	say("  engaged at frame %d (%.0f ms), final gear %d, engage slip %.1f rad/s" % [
		engage_frame, engage_frame * DT * 1000.0, sim.gear.gear, float(eng.get("slip_omega", -999))])
	var ok := true
	if engage_frame < 0:
		ok = fail("b", "clutch-pulled downshift never engaged")
	elif engage_frame > 20:
		ok = fail("b", "engagement took >333 ms after the clutch pull")
	return ok


# ---- c: feathered-clutch blip, request at matched rpm ----
func scenario_c() -> bool:
	say("== c: clutchless blip-down with feathered clutch, matched rpm (MC14 2->1) ==")
	var st := spin_up(NON_QS, 2, 11000.0, 1.0)
	if not st.ok:
		return fail("c", "spin-up failed")
	var sim: EngineSim = st.sim
	var spec: EngineSpec = st.spec
	# Coast a moment, then feather the clutch into the friction zone and blip.
	for i in 10:
		sim.step(DT, spec, 0.0, true, false, false, false, 1.0)
	sim.clutch_pull = 0.85 # grip = (0.9 - 0.85) / 0.4 = 0.125: the plates mostly slip
	var rpm_target := sim.speed / ENGINE_SIM.tire_radius_m(spec) * spec.final_drive * sim.gear.ratio_at(1) * spec.primary_ratio * 60.0 / TAU
	say("  feathered at rpm %.0f; blip target (1st at this speed) %.0f rpm" % [sim.rpm, rpm_target])
	var engage_frame := -1
	var requested := false
	var intensity := -1.0
	var engage_event := {}
	for i in 180:
		sim.step(DT, spec, 1.0, true, false, false, false, 1.0) # WOT blip, clutch still feathered
		if not requested and sim.rpm >= rpm_target:
			sim.gear.gear = 1 # the skilled moment: revs matched, through-torque low
			requested = true
			var ev := sim.gear.drain_events()
			var eng := first_event(ev, "engage")
			if not eng.is_empty():
				engage_frame = i
				intensity = float(eng.get("intensity", -1))
				engage_event = eng
		if requested and sim.gear.gear == 1 and engage_frame < 0:
			engage_frame = i # completed via the latched attempt on a later substep
			var ev := sim.gear.drain_events()
			var eng := first_event(ev, "engage")
			if not eng.is_empty():
				intensity = float(eng.get("intensity", -1))
				engage_event = eng
		if engage_frame >= 0:
			break
	# Release the clutch and settle: the gear must hold.
	sim.clutch_pull = 0.0
	for i in 30:
		sim.step(DT, spec, 0.3, true, false, false, false, 1.0)
	say("  requested=%s, engaged at frame %d, intensity %.3f, final gear %d" % [
		requested, engage_frame, intensity, sim.gear.gear])
	var ok := true
	if not requested:
		ok = fail("c", "blip never reached the matched rpm")
	elif engage_frame < 0 or sim.gear.gear != 1:
		ok = fail("c", "matched-rpm blip-down did not engage — skilled play blocked")
	elif intensity > 0.2:
		ok = fail("c", "engagement not clean: intensity %.3f" % intensity)
	if engage_frame >= 0 and not engage_event.is_empty():
		if not write_wav("engage_blip.wav", engage_event):
			ok = false
	return ok


# ---- d: QS bike WOT upshift, emergent via the torque cut ----
func scenario_d() -> bool:
	say("== d: QS bike WOT clutchless upshift (R1M 3->4 @ ~11000 rpm) ==")
	var before := before_run(QS_BIKE, 3, 11000.0, 4, true)
	var st := spin_up(QS_BIKE, 3, 11000.0, 1.0)
	if not st.ok:
		return fail("d", "spin-up failed")
	var sim: EngineSim = st.sim
	var spec: EngineSpec = st.spec
	say("  state at request: " + state_line(sim, spec))
	say("  QS: has=%s enabled=%s cut=%.0f ms min_rpm=%.0f" % [
		spec.has_quickshifter, spec.quickshifter, spec.quickshifter_cut_time * 1000.0, spec.quickshifter_min_rpm])
	var g0 := sim.gear.gear
	var wot_torque := sim.gearbox_load
	sim.gear.gear = 4 # the app's order: write the gear...
	var instant := sim.gear.gear == 4
	var cut_ok := sim.ecu.trigger_quickshifter(spec) # ...then trigger the cut
	var engage_frame := -1
	var torque_at_engage := -999.0
	var engage_event := {}
	for i in 30:
		sim.step(DT, spec, 1.0, true, false, false, false, 1.0)
		var bal := sim.gear.engagement_state()
		if bal.get("armed", false):
			say("  f%02d rpm %6.0f T %7.2f slip %6.1f | wedge %5.0f clash %5.0f req %5.0f / %3.0f %s" % [
				i, sim.rpm, float(bal["torque_nm"]), float(bal["slip_omega"]),
				float(bal["f_wedge"]), float(bal["f_clash"]), float(bal["f_req"]), float(bal["f_avail"]),
				"IN" if bal["engages"] else "out"])
		if sim.gear.gear == 4 and engage_frame < 0:
			engage_frame = i
			var ev := sim.gear.drain_events()
			var eng := first_event(ev, "engage")
			torque_at_engage = float(eng.get("torque_nm", -999))
			engage_event = eng
	var events := sim.gear.drain_events()
	say("  cut triggered=%s, instant=%s, engaged at frame %d (%.0f ms), torque at engage %.2f N.m, final gear %d" % [
		cut_ok, instant, engage_frame, engage_frame * DT * 1000.0, torque_at_engage, sim.gear.gear])
	say("  BEFORE (gate off): gear %d -> %d instantly=%s" % [before.from, before.to, before.instant])
	var ok := true
	if not cut_ok:
		ok = fail("d", "ECU refused the quickshifter trigger")
	if instant:
		ok = fail("d", "gear changed instantly — the gate did not load-lock the WOT upshift")
	if engage_frame < 0:
		ok = fail("d", "QS upshift never completed inside the cut")
	elif engage_frame > 12:
		ok = fail("d", "engagement took >200 ms — outside the cut window")
	if torque_at_engage > maxf(15.0, 0.25 * absf(wot_torque)):
		ok = fail("d", "engaged while torque still high (%.1f N.m vs WOT %.1f) — not the cut doing the work" % [torque_at_engage, wot_torque])
	var eng := first_event(events, "engage")
	if eng.is_empty():
		eng = engage_event
	if not eng.is_empty() and not write_wav("engage_qs.wav", eng):
		ok = false
	return ok