extends SceneTree

# Stall -> restart audio lag probe (t_010212fa). Replicates the live audio chain of scripts/app/main.gd
# frame by frame at 60 fps: sim.step -> push_flow(take_blowdown) / push_intake_flow -> gate fade
# (SOUND_FADE_TIME 0.05 s) -> clear_pending at gate 0 -> EngineSound._process consumption.
# The audio thread + generator buffer are emulated deterministically: the buffer (0.25 s) drains at
# 44100 frames/s of wall time; _process refills min(room, MAX_BLOCK=2048) per frame. The 4 ms time
# budget is assumed not to cut (desktop, native convolver); the probe measures render cost to check.
#
# Method: tag the cumulative blowdown sample count G at the frame the sim first fires after the
# restart (sim.running false->true). The audio "hears" that fire when cumulative consumption C
# reaches G. Lag = (t_consume - t_fire_sim). Queue lag at fire = (G - C)/44100. Buffer fill adds
# fill/44100 of DAC latency on top (present in normal running too).
#
# Run: godot --headless --path . -s res://tests/unit/audio/stall_restart_lag_test.gd
# Post-fix assertions: STALL_LAG_ASSERT=1 godot ...

const FPS := 60.0
const DT := 1.0 / FPS
const RATE := 44100.0
const BUFFER_S := 0.25
const MAX_BLOCK := 2048
const FADE := 0.05 # main.gd SOUND_FADE_TIME
const HOLD_S := 2.0
# One audio render callback (EngineSound._process mixes in 512-sample chunks). The
# acceptance target "audio follows first fire within the audio-callback period" is
# about the render QUEUE picking up the fired pulse, not the speaker output: the
# generator buffer (buffer_length 0.25 s) adds a fixed DAC playback latency that is
# present in normal running too and is NOT the stall bug. The bug is the stale
# backlog queued AHEAD of the first fire, measured by queue lag at fire (fire_q).
const CB_MS := 512.0 / RATE * 1000.0

var _fails := 0
var _assert_mode := false
var _hold_s := HOLD_S # overridable via STALL_LAG_HOLD to prove the backlog no longer scales with stall time


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _spec(id: String) -> EngineSpec:
	var s := EngineSpec.new()
	for k in Presets.PRESETS[id]:
		s.set(k, Presets.PRESETS[id][k])
	return s


# One emulated live frame. Returns nothing; updates the trace state dictionary.
func _frame(sim: EngineSim, sound: EngineSound, spec: EngineSpec, st: Dictionary,
		throttle: float, starter: bool, clutch_held: bool, brake_held: bool) -> void:
	sim.step(DT, spec, throttle, true, starter, clutch_held, brake_held, 1.0)
	st.t += DT
	sound.rpm = sim.rpm
	sound.drive.update_from(sim, spec, throttle)
	sound.set_conditions(sim.o2_lambda(), sim.exhaust_temp_c(), sim.backpressure_pa())
	var flow: PackedFloat32Array
	if sim.uses_pipe_sound():
		flow = sim.exhaust.take_flow()
	else:
		flow = sim.take_blowdown()
	sound.push_flow(flow)
	var iflow := sim.take_intake_flow()
	sound.push_intake_flow(iflow)
	st.gen += flow.size()
	st.igen += iflow.size()
	# main.gd gate order: push first, then gate, then pause state
	var gate_target := 1.0 if sim.rpm > 1.0 else 0.0
	st.gate = move_toward(st.gate, gate_target, DT / FADE)
	if st.gate <= 0.0:
		if not st.cleared:
			sound.clear_pending()
			st.cleared = true
			# clear_pending wipes both queues AND stop()s the player (generator buffer cleared):
			# rebase the cumulative counters on the actual queues and empty the emulated buffer.
			st.gen = sound.exh._flow.size() - sound.exh._read
			st.igen = sound._intake_flow.size() - sound._intake_read
			st.consumed = 0
			st.iconsumed = 0
			st.fire_g = -1
			st.fill = 0.0
	else:
		st.cleared = false
	var paused: bool = st.gate <= 0.0
	sound.stream_paused = paused # main.gd:735 sets this after the push; next frame's push sees it
	# audio thread drains the generator buffer over the frame (only while playing)
	if not paused:
		st.fill = maxf(st.fill - RATE * DT, 0.0)
	if not paused:
		# EngineSound._process: chunks of 512, wall-clock budget 4 ms (MAX_RENDER_USEC)
		var room := int(BUFFER_S * RATE - st.fill)
		var started := Time.get_ticks_usec()
		var nchunks := 0
		while room > 0:
			var chunk := mini(512, room)
			var t0 := Time.get_ticks_usec()
			sound.render(chunk)
			var cu := Time.get_ticks_usec() - t0
			st.render_usec += cu
			st.phase_usec += cu
			st.max_chunk_usec = maxi(st.max_chunk_usec, cu)
			if cu > 8000:
				st.slow_chunks += 1
			st.rendered += chunk
			st.phase_samples += chunk
			st.fill += chunk
			st.consumed += chunk
			st.iconsumed += chunk
			room -= chunk
			nchunks += 1
			if Time.get_ticks_usec() - started >= 4000:
				break
		st.chunk_hist[nchunks] = int(st.chunk_hist.get(nchunks, 0)) + 1
	# queue depths (what is actually pending inside the sound engine)
	st.q = sound.exh._flow.size() - sound.exh._read
	st.iq = sound._intake_flow.size() - sound._intake_read
	st.qmax = maxi(st.qmax, st.q)
	# fire marker: first sim.running true after the restart crank began
	if st.cranking and not sim.running:
		st.fire_g = -1 # still motoring
	if st.cranking and sim.running and st.fire_g < 0:
		st.fire_g = st.gen # cumulative blowdown index containing the first fired pulse
		st.fire_t = st.t
		st.fire_q = st.q
		st.fire_fill = st.fill
	if st.fire_g >= 0 and st.consumed >= st.fire_g and st.fire_audio_t < 0.0:
		st.fire_audio_t = st.t
		st.fire_audio_fill = st.fill


func _new_state() -> Dictionary:
	return {
		t = 0.0, gate = 0.0, cleared = false, fill = 0.0,
		gen = 0, consumed = 0, igen = 0, iconsumed = 0,
		q = 0, iq = 0, qmax = 0, cranking = false,
		fire_g = -1, fire_t = -1.0, fire_q = 0, fire_fill = 0.0,
		fire_audio_t = -1.0, fire_audio_fill = 0.0,
		render_usec = 0, rendered = 0, phase_usec = 0, phase_samples = 0,
		chunk_hist = {}, slow_chunks = 0, max_chunk_usec = 0, conv = "",
	}


# Count pending queue samples in the float denormal range (0 < |x| < 1.18e-38): these stall the
# native float FIR (x86 microcode assist). Confirms whether the stale post-stall transient is denormal.
func _denormals(sound: EngineSound) -> int:
	var n := 0
	var f := sound.exh._flow
	for i in range(sound.exh._read, f.size()):
		var a := absf(f[i])
		if a > 0.0 and a < 1.18e-38:
			n += 1
	var g := sound._intake_flow
	for i in range(sound._intake_read, g.size()):
		var a := absf(g[i])
		if a > 0.0 and a < 1.18e-38:
			n += 1
	return n


func _phase_cost(st: Dictionary, tag: String) -> void:
	var ups: float = float(st.phase_usec) / maxf(float(st.phase_samples), 1.0)
	print("  [%s] render %.2f us/sample over %d samples (%s) chunks/frame %s slow>8ms %d maxchunk %d us" % [
		tag, ups, st.phase_samples, "keeps up" if ups * 735.0 < 4000.0 else "BUDGET-CUT",
		str(st.chunk_hist), st.slow_chunks, st.max_chunk_usec])
	st.phase_usec = 0
	st.phase_samples = 0
	st.chunk_hist = {}
	st.slow_chunks = 0
	st.max_chunk_usec = 0


func _report(tag: String, st: Dictionary, crank_t: float, stall_t: float) -> void:
	var lag_ms: float = (st.fire_audio_t - st.fire_t) * 1000.0 if st.fire_audio_t >= 0.0 else -1.0
	var queue_lag_ms: float = float(st.fire_q) / RATE * 1000.0
	var sim_crank_ms: float = (st.fire_t - crank_t) * 1000.0 if st.fire_t >= 0.0 else -1.0
	var dac_ms: float = st.fire_audio_fill / RATE * 1000.0 if st.fire_audio_t >= 0.0 else -1.0
	var usec_per_sample: float = float(st.render_usec) / maxf(float(st.rendered), 1.0)
	print("%s: stall@%.3fs crank@%.3fs sim_fire@%.3fs (crank->fire %.0f ms) audio_fire@%.3fs" % [
		tag, stall_t, crank_t, st.fire_t, sim_crank_ms, st.fire_audio_t])
	print("%s: LAG audio-vs-sim first fire = %.1f ms | queue lag at fire = %.1f ms (%d samples) | DAC buffer at audio fire = %.1f ms | max queue = %d samples (%.0f ms)" % [
		tag, lag_ms, queue_lag_ms, st.fire_q, dac_ms, st.qmax, float(st.qmax) / RATE * 1000.0])
	print("%s: render cost %.2f us/sample (%d samples, budget headroom %s)" % [
		tag, usec_per_sample, st.rendered, "OK" if usec_per_sample * MAX_BLOCK < 4000.0 else "CUT by 4ms budget"])
	if _assert_mode:
		check(st.fire_t >= 0.0, tag + ": engine fires after restart")
		check(st.fire_audio_t >= 0.0, tag + ": audio reaches the first fire")
		# The fix target: no stale backlog ahead of the first fire. Queue lag at fire
		# must sit within one render callback. (Total heard-lag lag_ms additionally
		# carries the fixed 0.25 s generator-buffer DAC latency, inherent to normal
		# running, so it is reported but not asserted here.)
		check(queue_lag_ms >= 0.0 and queue_lag_ms <= CB_MS + 1.0, tag + ": first fire queued within one audio callback (queue lag %.1f ms, heard lag %.1f ms incl DAC)" % [queue_lag_ms, lag_ms])
		check(st.qmax <= 2 * MAX_BLOCK, tag + ": no growing backlog (max queue %d samples)" % st.qmax)


func _run_bike(id: String) -> void:
	var spec := _spec(id)
	var sim := EngineSim.new()
	sim.physics_dt = 1.0 / 1200.0 # live default (Fast)
	sim.fuel.set_kind(spec.fuel)
	sim.audio_enabled = true
	var sound := EngineSound.new()
	sound.setup(spec)
	print("%s: native convolver %s, IR taps %d" % [id, "yes" if sound._conv != null else "NO (GDScript fallback)", sound._ir.size()])
	var st := _new_state()
	# 1. normal start from rest (control path)
	st.cranking = true # arm the first-fire marker
	var started := -1.0
	while st.t < 12.0 and started < 0.0:
		_frame(sim, sound, spec, st, 0.0, true, false, false)
		if sim.running and sim.rpm > spec.idle_target_rpm * 0.8:
			started = st.t
	if started < 0.0:
		print("%s: NEVER STARTED — abort" % id)
		sound.free()
		return
	# let the audio reach the first fire before reading the control lag
	var guard := 0
	while st.fire_audio_t < 0.0 and guard < 600:
		_frame(sim, sound, spec, st, 0.0, false, false, false)
		guard += 1
	var normal_fire_t: float = st.fire_t
	var normal_fire_q: int = st.fire_q
	var normal_lag_ms: float = (st.fire_audio_t - st.fire_t) * 1000.0 if st.fire_audio_t >= 0.0 else -1.0
	print("%s: normal start: fire@%.3fs audio lag %.1f ms (queue at fire %d samples)" % [
		id, normal_fire_t, normal_lag_ms, normal_fire_q])
	_phase_cost(st, "normal start")
	# settle at idle 1 s
	for i in int(1.0 / DT):
		_frame(sim, sound, spec, st, 0.0, false, false, false)
	print("%s: idle settle: queue %d samples, buffer fill %.0f frames (render keeps up: %s)" % [
		id, st.q, st.fill, "yes" if st.q < 2000 else "NO — growing backlog in normal running"])
	_phase_cost(st, "idle 1s")
	# 2. stall: first gear, clutch engaged, brake held, throttle closed -> lugs down
	sim.gear.gear = 1
	sim.clutch_engage = 1.0
	var stall_t := -1.0
	var was_running := sim.running
	while st.t < 30.0:
		_frame(sim, sound, spec, st, 0.0, false, false, true)
		if was_running and not sim.running and stall_t < 0.0:
			stall_t = st.t
		was_running = sim.running
		if sim.rpm < 1.0 and stall_t >= 0.0:
			break
	if stall_t < 0.0:
		print("%s: DID NOT STALL under load — abort" % id)
		sound.free()
		return
	_phase_cost(st, "stall decay")
	# back to neutral, clutch pulled, release brake: the rider's recovery posture
	sim.gear.gear = 0
	sim.clutch_engage = 0.0
	# 3. hold (engine dead, audio gated off)
	var hold_q0: int = st.q
	for i in int(_hold_s / DT):
		_frame(sim, sound, spec, st, 0.0, false, true, false)
	print("%s: hold %.1fs: queue %d -> %d samples (growth %d), rpm %.2f, denormal samples pending %d" % [
		id, _hold_s, hold_q0, st.q, st.q - hold_q0, sim.rpm, _denormals(sound)])
	_phase_cost(st, "hold")
	# 4. restart via starter; rider releases once the engine catches (audio-independent, as in the app)
	st.cranking = true
	st.fire_g = -1
	st.fire_t = -1.0
	st.fire_audio_t = -1.0
	var crank_t: float = st.t
	while st.t < crank_t + 12.0:
		var held := not (sim.running and sim.rpm > spec.idle_target_rpm * 0.9)
		_frame(sim, sound, spec, st, 0.0, held, true, false)
		if sim.running and sim.rpm > spec.idle_target_rpm * 0.9:
			break
	_phase_cost(st, "crank->catch")
	# recovery: 3 s at idle, starter off, clutch pulled — watch the backlog drain (or grow)
	st.cranking = false
	for i in int(3.0 / DT):
		_frame(sim, sound, spec, st, 0.0, false, true, false)
	_phase_cost(st, "recovery idle 3s")
	print("%s: recovery end: queue %d samples, audio fire %s" % [
		id, st.q, "reached" if st.fire_audio_t >= 0.0 else "NOT reached"])
	_report(id + " stall->restart", st, crank_t, stall_t)
	if _assert_mode:
		check(normal_fire_q <= 512, id + ": normal start unchanged (queue at fire %d samples, heard lag %.1f ms)" % [normal_fire_q, normal_lag_ms])
	sound.free()


func _init() -> void:
	# Assertions ON by default so the suite guards the fix; STALL_LAG_ASSERT=0 for measurement-only.
	_assert_mode = OS.get_environment("STALL_LAG_ASSERT") != "0"
	var hold_env := OS.get_environment("STALL_LAG_HOLD")
	if hold_env != "":
		_hold_s = float(hold_env)
	await process_frame
	var bikes := ["honda_cbr1000rrr_sp", "ducati_panigale_v4", "kawasaki_ninja_300"]
	var sel := OS.get_environment("STALL_LAG_BIKES")
	if sel != "":
		bikes = sel.split(",")
	for id in bikes:
		_run_bike(id)
	print("stall_restart_lag_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(1 if _fails > 0 else 0)
