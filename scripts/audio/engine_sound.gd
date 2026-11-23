class_name EngineSound
extends AudioStreamPlayer3D

# Tail volume-flow from ExhaustGas is the source. Header length and backpressure are already in that flow.
# The exhaust pulse (edge, rasp, level) is made in ExhaustSound; this file convolves it with a per-engine exhaust body
# at the output rate: the recorded base is modified by the engine's own pipe geometry (ExhaustIr), or a measured
# per-bike IR replaces it through EngineSpec.exhaust_ir_path. The earlier version
# decimated the body to 16 kHz and kept only the first 8 ms (208 taps of a 219 ms recording): 10% of the IR's energy and
# nothing above 8 kHz. The convolution is native (AudioConvolver, 0.85% of one core at 1152 taps and /O2); the GDScript
# fallback uses a short kernel so the game still makes sound when the library is missing.
# Intake noise is mixed in at low level for realism at idle/part-throttle.

const RATE := 44100.0
# The generator tops the buffer up from _process, and it asks for whatever room is left: with the
# 0.25 s buffer empty that is 11 025 samples of a per-sample GDScript loop in ONE frame. One slow
# frame empties the buffer, the next frame then renders the whole buffer, which is slower still -
# the audio deadlocks the game at 3 fps (measured: cranking with sound on 3.4 fps, sound off 62.4).
# A block ceiling bounds the work per frame: 2048 samples is 46 ms, so a 60 fps frame (735 samples)
# still catches up on a starved buffer and a hitch can never snowball.
const MAX_BLOCK := 2048
# Even with a capped kernel the synth costs about 11 ms of CPU for one 60 Hz frame of four-cylinder
# sound on this class of phone, which is most of the frame on its own (measured: Kawasaki ZX-25R
# cranking at 16 fps with sound, 62 fps with it off). Rendering is therefore time-boxed: the frame
# gives audio a fixed slice and takes whatever has been mixed, so a slow synth makes the sound
# choppy instead of stopping the game. The proper fix - mixing on the audio thread - is a change to
# how the flow handoff works; this keeps the frame safe until then.
const AUDIO_BUDGET_USEC := 4000
const AUDIO_CHUNK := 512
const MAX_TAPS := 16384 # 372 ms at 44.1 kHz: longer than any bundled impulse response, so none is truncated
# The convolution runs once per rendered sample, so its cost is taps x samples: a 16 384-tap body measured
# 18.5 ms on the phone for one 60 Hz frame of audio (735 samples), which is more than the frame budget on
# its own. 2048 taps is 46 ms of tail, which keeps the muffler's body and early reflections; the rest of the
# 372 ms tail is room, and on a phone it is not worth 7x the frame time. Desktop keeps the full response.
const MOBILE_TAPS := 2048
const FALLBACK_TAPS := 64 # GDScript FIR when the native library is missing: short, but audible
const WET := 0.84
const BACKFIRE_DURATION := 0.02
# A real backfire, measured against the recorded ZX-6R clip in sound/Zx6r backfire.mp4: its spectrum is centred near 240 Hz
# with 62 % of the energy below 200 Hz, 35 % from 200 Hz to 1 kHz and almost nothing above 4 kHz, each bang rings for
# 0.1-0.3 s, and they arrive a few times a second - not 48. Our first version was 12 kHz bright and fired every cycle: a
# hiss. These constants are fitted to that recording, not guessed.
const POP_SECONDS := 0.18 # s, how long one bang rings
const POP_HZ := 70.0 # Hz, the thump under the crack
const POP_LP_HZ := 1200.0 # Hz, one-pole roll-off: a pipe bang is dark, and the recording is 62 % below 200 Hz
const POP_MIN_GAP := 0.11 # s, refractory: one bang masks the next, so 48 pops a second must not sum into a hiss
const POP_GAIN := 0.011 # output amplitude per sqrt(joule)
const POP_MAX := 0.18 # never louder than this, however big the bang
const IR_MUFFLER := "res://assets/ir/mild_exhaust.wav"
const IR_OPEN := "res://assets/ir/sharp_01.wav"
const INTAKE_MIX := 0.15 # intake noise level relative to exhaust
const INTAKE_HZ := 1400.0 # the intake honk, brighter than the muffled exhaust body
# Spatial falloff. The tailpipe is a point source: pressure falls as 1/r, 6.02 dB per doubling (SpatialFalloff has
# the model and why the inverse-SQUARE model would double-count). UNIT_SIZE is the 1/r reference distance, 1.8 m;
# MAX_DB caps the near field, so the engine is level inside 1.27 m and 1/r from there out; MAX_DISTANCE is Godot's
# linear cull to silence, placed 100x the reference (40 dB down, 180 m) so it never warps the audible curve.
const UNIT_SIZE := 18.0
const SoundTone := preload("res://scripts/audio/sound_tone.gd")
# Engine-borne sound against distance, pressure ~ r^-ENGINE_MIC_EXPONENT. Two recordings of the same Ninja 300 idle, the mic 0.15 m from the engine and about 1 m away at
# the exhaust, differ in their engine-borne 1 to 4 kHz level by at least 25 to 29 dB; 1/r gives 16 dB over that ratio of distances, so the exponent is at least 1.8. The distances are
# estimates (not measured), so this is an estimate too: 2.0.
const ENGINE_MIC_EXPONENT := 2.0
const MIC_REFERENCE_M := 1.1 # m, the listener distance the source levels are tuned at: the camera sits about 11 scene units (1.1 m) off the engine
const MAX_DB := 3.0
const MAX_DISTANCE := SpatialFalloff.CULL_FACTOR * UNIT_SIZE

static var _kernels := {}
static var _generated_irs := {} # per-engine bodies built from the base IR + ExhaustIr

var starved := false
var rpm := 900.0
var _note_per_rpm := 1.0 / 60.0 # firing frequency per rpm, set in setup
# t_010212fa: latched when the live gate closes (clear_pending). While set, incoming
# flow is dropped — the consumer is paused and nothing drains the queue, so pushing
# would age into a stale backlog that replays ahead of the first fired pulse on
# restart. Cleared once the engine spins again (rpm > 1). Godot ignores
# stream_paused=true on a STOPPED player, so the pause flag alone cannot signal the
# stall hold; this latch can. Offline rendering never calls clear_pending, so it is
# never set there.
var _gate_closed := false
var audio_enabled := true # the convolution runs only while something is listening
var exh := ExhaustSound.new() # the exhaust pulse: edge, rasp and level

var _flow := PackedFloat32Array()
var _intake_flow := PackedFloat32Array()
var _intake_read := 0
var _intake_q := 0.0
var _intake_lp := 0.0
var _intake_dc := 0.0
var _dc_a := 0.001
var _rasp_scale := 1.0 # from the panel: multiplies the rasp noise level
var _intake_scale := 1.0 # from the panel: multiplies the intake noise level
var _intake_a := 0.0
var _ir := PackedFloat32Array()
var _ir_amount := 1.0 # panel: how much of a measured exhaust IR is played (1) against the plain pulse (0)
var _tone := SoundTone.new() # panel: low and high shelf on the final mix
var _tone_on := false
var _mic_exhaust := 1.0 # linear gain of the exhaust outlet at the listener, against the tuned listener distance
var _mic_engine := 1.0 # the same for the engine-borne sources (intake, valvetrain, mechanical, driveline), which sit at the engine
var _ir_gain := 1.0 # measured IR only: 1 / its energy, so the IR leaves the excitation's broadband power unchanged (the loader's sum-abs scaling would make a resonant IR several times quieter)
var _layout: ExhaustLayout = null # what setup was given, so the IR can be rebuilt when the picker changes it
var _ir_path := "" # the exhaust_ir_path the current _ir was loaded for
var _ir_measured := false # a measured per-bike IR (exhaust_ir_path) is the whole exhaust body: it already holds the direct sound, so nothing bypasses it
var _conv: Object = null # AudioConvolver, the native full-rate convolution; null falls back to the GDScript kernel
var _hist := PackedFloat32Array()
var _hp := 0
var _fire_frames := 0.0 # audio frames since the engine started firing
var _flow_scale := ExhaustSound.BASE_FLOW_SCALE
var _delay := PackedFloat32Array()
var _dp := 0
var _pop_left := 0.0 # s of bang left
var _pop_amp := 0.0
var _pop_phase := 0.0
var _pop_gap := 0.0 # s left of the refractory period
var _pop_lp := 0.0 # one-pole low-pass state
var _pop_seed := 12345
var compressor_load := 0.0
var output_rms := 0.0 # level of the last rendered block, for the SPL meter at 1 m
var _compressor_phase := 0.0
var _compressor_blades := 9.0
var drive := SoundContext.new() # what the sound layers need to know: the game fills it every frame
var _layers := LayerBank.new() # valve tick, bottom end, driveline, turbo and knock, added to the mix


func setup(_spec: EngineSpec, layout: ExhaustLayout = null) -> void:
	stop()
	_layout = layout
	_flow = PackedFloat32Array()
	_intake_flow = PackedFloat32Array()
	_intake_read = 0
	_intake_q = 0.0
	_intake_lp = 0.0
	_intake_dc = 0.0
	_hp = 0
	_dp = 0
	_compressor_phase = 0.0
	starved = false
	exh.reset()
	_compressor_blades = maxf(_spec.compressor_blade_count, 1.0)
	_note_per_rpm = _spec.cylinders / (60.0 if _spec.stroke_type == "two_stroke" else 120.0)
	_dc_a = ExhaustSound.alpha(ExhaustSound.DC_HZ)
	_intake_a = ExhaustSound.alpha(INTAKE_HZ)
	_layers = LayerBank.standard()
	_layers.configure(_spec)
	apply_levels(_spec) # the bank exists now, so the panel levels can scale it
	# The leveler sets the loudness. Volume flow already grows with displacement, and scaling by it
	# again pushed a large engine past the clipper, which turned the firing ripple into a buzz.
	_flow_scale = ExhaustSound.BASE_FLOW_SCALE
	_conv = null
	_reload_ir(_spec)
	_hist = PackedFloat32Array()
	_hist.resize(_fallback_taps())
	_hp = 0
	_delay = PackedFloat32Array()
	_delay.resize(32)
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.25
	stream = gen
	# The camera sits about 11 scene units off the engine (1 unit = 10 cm), inside the UNIT_SIZE near field, so the
	# seat keeps its old level to within 1.2 dB: +2.95 dB here, +1.72 dB with the old 80-unit cull pulling the far end
	# down. From the cap (12.7 units, 1.27 m) out it is pure 1/r. The model is stated once, in SpatialFalloff.
	attenuation_model = ATTENUATION_INVERSE_DISTANCE
	unit_size = UNIT_SIZE
	max_db = MAX_DB
	max_distance = MAX_DISTANCE
	# No Godot distance filter: its default is a -24 dB shelf above 5 kHz that closes with distance, thousands of times the real
	# air absorption (about 0.03 dB/m at 5 kHz, ISO 9613-1), so it dulled the engine long before 1/r made it quiet.
	attenuation_filter_db = 0.0


# Puts the listener (or a microphone) at a distance from each source. A point source's pressure falls as 1/r (SpatialFalloff), so a source
# nearer than MIC_REFERENCE_M is louder against the rest, and a source farther is quieter. exhaust_m: mic to the tailpipe mouth; engine_m: mic to the
# engine, where the intake, valvetrain, mechanical and driveline sounds come from. A distance of 0 or less leaves that source at the tuned level.
func set_mic(exhaust_m: float, engine_m: float, reference_m: float = MIC_REFERENCE_M) -> void:
	_mic_exhaust = mic_gain(exhaust_m, reference_m)
	_mic_engine = mic_gain(engine_m, reference_m, ENGINE_MIC_EXPONENT)


# exponent 1 is the free-field point source (SpatialFalloff). The engine is not a point: the valve gear, chain and gears are spread over the casing and shadowed
# by it, and the recordings fall faster than 1/r (see ENGINE_MIC_EXPONENT).
static func mic_gain(distance_m: float, reference_m: float = MIC_REFERENCE_M, exponent: float = 1.0) -> float:
	if distance_m <= 0.0:
		return 1.0
	return db_to_linear(exponent * SpatialFalloff.free_field_db(distance_m, reference_m))


func push_flow(samples: PackedFloat32Array) -> void:
	if rpm > 1.0:
		_gate_closed = false # engine spinning again: the gate is open, accept flow
	if samples.is_empty():
		return
	# t_010212fa: drop while the consumer is gated off. clear_pending() flushes once
	# at gate-down, but the live app keeps pushing every frame through the stall
	# hold; with the player paused nothing drains the queue, so those samples would
	# age into a stale backlog replaying ahead of the first fired pulse on restart
	# (the "sound delay after stalling"). _gate_closed covers the stall hold —
	# stream_paused cannot, because Godot drops stream_paused=true on a STOPPED
	# player; stream_paused covers user-pause / sound-off while playing. The sim
	# keeps its own state; the offline renderer never pauses, so it is unaffected.
	if _gate_closed or stream_paused:
		return
	exh.push(samples)


func push_intake_flow(samples: PackedFloat32Array) -> void:
	if rpm > 1.0:
		_gate_closed = false
	if samples.is_empty():
		return
	if _gate_closed or stream_paused: # t_010212fa: see push_flow — no backlog while gated off
		return
	if _intake_read > 4096:
		_intake_flow = _intake_flow.slice(_intake_read)
		_intake_read = 0
	var base := _intake_flow.size()
	_intake_flow.resize(base + samples.size())
	for i in samples.size():
		_intake_flow[base + i] = samples[i]


func set_cylinders(_cylinders: Array[Cylinder]) -> void:
	pass


# The sound levels from the panel. Called at setup and whenever the panel changes, so the sliders work while the engine runs.
func apply_levels(spec: EngineSpec) -> void:
	if spec.exhaust_ir_path != _ir_path:
		_reload_ir(spec)
	_rasp_scale = spec.sound_rasp
	_intake_scale = spec.sound_intake
	if _layers != null:
		_layers.set_scale("valvetrain", spec.sound_valvetrain)
		_layers.set_scale("mechanical", spec.sound_mechanical)
		drive.gear_whine = spec.sound_gear_whine
		_layers.set_scale("driveline", spec.sound_driveline)
		_layers.set_scale("turbo", spec.sound_turbo)
		_layers.set_scale("knock", spec.sound_knock)
		_layers.set_scale("structure", spec.sound_structure)
	set_mic(spec.sound_mic_exhaust_m, spec.sound_mic_engine_m)
	_ir_amount = spec.sound_ir_amount
	_tone.set_gains(spec.sound_tone_low_db, spec.sound_tone_high_db, RATE)
	_tone_on = _tone.active()


# Loads the IR for spec.exhaust_ir_path ("" builds one from the pipe layout) and the gain that goes with it. Called by setup and, when the picker changes the path, by apply_levels.
func _reload_ir(spec: EngineSpec) -> void:
	exh.physical_source = spec.sound_physical_pipe and _layout != null
	_ir = PhysicalPipeIr.build(_layout) if exh.physical_source else _load_ir(spec, _layout)
	if _ir.is_empty():
		exh.physical_source = false
		_ir = _load_ir(spec, _layout)
	_ir_path = spec.exhaust_ir_path
	_ir_measured = _ir_path != "" or exh.physical_source
	if OS.has_feature("mobile") and _ir.size() > MOBILE_TAPS:
		# Fade the cut end into silence over the last 64 samples, so truncating cannot click.
		var cut := _ir.slice(0, MOBILE_TAPS)
		var fade := mini(64, MOBILE_TAPS)
		for i in fade:
			cut[MOBILE_TAPS - fade + i] *= float(fade - i) / float(fade)
		_ir = cut
	_ir_gain = 1.0
	if _ir_measured:
		var energy := 0.0
		for tap in _ir:
			energy += tap * tap
		_ir_gain = 1.0 / sqrt(maxf(energy, 1.0e-12))
	if _conv == null and ClassDB.class_exists("AudioConvolver"):
		_conv = ClassDB.instantiate("AudioConvolver")
	if _conv != null:
		_conv.set_ir(_ir)
	_hist = PackedFloat32Array()
	_hist.resize(_fallback_taps())
	_hp = 0


func set_conditions(lambda: float, egt_c: float, backpressure_pa: float) -> void:
	exh.set_conditions(lambda, egt_c, backpressure_pa, _rasp_scale)


func render(frames: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(frames)
	if not audio_enabled or frames <= 0:
		output_rms = 0.0
		return out
	# time since the engine started firing: the rpm-locked layers fade in over it, so a catch does not sweep like a spaceship
	exh.set_note_hz(rpm * _note_per_rpm)
	_fire_frames = _fire_frames + frames if drive.running else 0.0
	drive.fire_time = _fire_frames / RATE
	var layer_mix := _layers.render(frames, drive)
	# The body runs at the output rate, so the impulse response is neither decimated nor folded down at 8 kHz.
	var body := PackedFloat32Array()
	body.resize(frames)
	var direct := PackedFloat32Array()
	direct.resize(frames)
	for i in frames:
		body[i] = exh.excite()
		var intake := _intake_sample()
		# Estimated electric compressor whine, following load rather than crank speed.
		var whine := 0.0
		if compressor_load > 0.0:
			# Electric compressor: use its shaft speed when the model has one; the load-based pitch is only a fallback.
			var speed := drive.compressor_speed_rpm
			var whine_hz := speed / 60.0 * _compressor_blades if speed > 1000.0 else 900.0 + 2600.0 * compressor_load
			whine_hz = clampf(whine_hz, 100.0, RATE * 0.45)
			_compressor_phase = fposmod(_compressor_phase + TAU * whine_hz / RATE, TAU)
			whine = sin(_compressor_phase) * compressor_load * 0.012
		direct[i] = (intake + whine + layer_mix[i]) * _mic_engine
	var wet := _convolve(body)
	for i in frames:
		# Keep a small direct edge alongside the convolved body.
		var plain := wet[i] * WET + body[i] * (1.0 - WET) + body[i] * 0.40
		var measured := wet[i] * _ir_gain * _ir_amount + body[i] * (1.0 - _ir_amount)
		var mix := (measured if _ir_measured else plain) * _mic_exhaust
		var sample := exh.shape(mix + direct[i], drive.running)
		if _tone_on:
			sample = _tone.process(sample)
		sample += _pop_sample() * _mic_exhaust # the bang sits on top of the shaped note, after the shaper's gain
		_delay[_dp] = sample
		var side := _delay[(_dp + 18) % 32]
		_dp = (_dp + 1) % 32
		out[i] = Vector2(sample, sample * 0.7 + side * 0.3)
	if exh.starved:
		starved = true
		exh.starved = false
	var acc := 0.0
	for i in frames:
		acc += out[i].x * out[i].x
	output_rms = sqrt(acc / float(frames))
	return out


# Convolve the exhaust body with the impulse response. Native when the library is present.
func _convolve(body: PackedFloat32Array) -> PackedFloat32Array:
	if _conv != null:
		return _conv.process(body)
	var taps := _fallback_taps()
	if taps <= 0:
		return body
	var n := body.size()
	var wet := PackedFloat32Array()
	wet.resize(n)
	var ir := _ir
	for i in n:
		_hist[_hp] = body[i]
		var acc := 0.0
		var at := _hp
		for k in taps:
			acc += ir[k] * _hist[at]
			at -= 1
			if at < 0:
				at = taps - 1
		wet[i] = acc
		_hp += 1
		if _hp >= taps:
			_hp = 0
	return wet


func _fallback_taps() -> int:
	return mini(FALLBACK_TAPS, _ir.size())


# With no gas solver bound, a backfire is a short volume-flow pulse so the pop is still audible.
# When ExhaustGas is running, the energy is already in the pipe and this does not add a second one.
# A backfire, mixed in AFTER the exhaust shaping: an event on top of the note, never a replacement for it. Writing it into the
# volume flow (as this used to) made a crackle take over most of the stream, and the shaper's gain then ducked the engine's own
# note - turning decel pops on muted everything else.
func backfire(energy_j: float, _cylinder_index: int = 0) -> void:
	if energy_j <= 0.0:
		return
	if _pop_gap > 0.0:
		return # still inside the last bang: one bang per event, not one per cycle
	_pop_amp = clampf(POP_GAIN * sqrt(energy_j), 0.0, POP_MAX)
	_pop_left = POP_SECONDS
	_pop_gap = POP_MIN_GAP


# One bang: a low body with a short crack on it. Deterministic (fixed-seed LCG), so a render is reproducible to the sample.
func _pop_sample() -> float:
	_pop_gap = maxf(_pop_gap - 1.0 / RATE, 0.0)
	if _pop_left <= 0.0:
		return 0.0
	_pop_left = maxf(_pop_left - 1.0 / RATE, 0.0)
	var env := _pop_left / POP_SECONDS
	env *= env
	_pop_phase = fposmod(_pop_phase + TAU * POP_HZ / RATE, TAU)
	# the pipe's own low resonance above the thump: the 200-1k band that the recording carries 35 % of
	var thump := sin(_pop_phase) * 0.8 + sin(_pop_phase * 4.7) * 0.45
	# noise through a one-pole low pass: the body of the bang, not a hiss
	var noise := _pop_noise()
	_pop_lp += (noise - _pop_lp) * (1.0 - exp(-TAU * POP_LP_HZ / RATE))
	return _pop_amp * env * (thump + _pop_lp * 1.1)


func _pop_noise() -> float:
	_pop_seed = (_pop_seed * 1103515245 + 12345) & 0x7fffffff
	return float(_pop_seed) / 1073741823.5 - 1.0


func clear_pending() -> void:
	stop()
	_gate_closed = true # t_010212fa: gate is down; drop incoming flow until the engine spins again
	_flow = PackedFloat32Array()
	_intake_flow = PackedFloat32Array()
	_intake_read = 0
	_intake_q = 0.0
	_intake_lp = 0.0
	_intake_dc = 0.0
	exh.reset()
	_hist.fill(0.0)
	_delay.fill(0.0)
	output_rms = 0.0
	_hp = 0
	_dp = 0
	if _conv != null:
		_conv.reset()
	starved = false
	_layers.reset()


func _process(_delta: float) -> void:
	if not audio_enabled or stream == null or not playing or stream_paused:
		return
	var pb := get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var room := pb.get_frames_available()
	starved = room > int(stream.buffer_length * RATE * 0.9)
	room = mini(room, MAX_BLOCK)
	if room <= 0:
		return
	var started := Time.get_ticks_usec()
	while room > 0:
		var chunk := mini(room, AUDIO_CHUNK)
		pb.push_buffer(render(chunk))
		room -= chunk
		if Time.get_ticks_usec() - started >= AUDIO_BUDGET_USEC:
			break


# The intake is not run through the muffler. It is the valve flow itself, duller than a raw pulse and quieter than the tail.
func _intake_sample() -> float:
	var fresh := false
	if _intake_read < _intake_flow.size():
		fresh = true
		_intake_q = _intake_flow[_intake_read]
		_intake_read += 1
	elif not _intake_flow.is_empty():
		_intake_q += (0.0 - _intake_q) * 0.02
	else:
		_intake_q = 0.0
	_intake_lp += _intake_a * (_intake_q - _intake_lp)
	_intake_dc += _dc_a * (_intake_lp - _intake_dc)
	var flow := (_intake_lp - _intake_dc) * _flow_scale * INTAKE_MIX * _intake_scale
	return flow * exh.air_factor(fresh)


# Measured per-bike override wins. Otherwise the recorded base is modified by the engine's own pipe geometry,
# so every engine gets a distinct effective body instead of sharing one muffler can.
static func _load_ir(spec: EngineSpec, layout: ExhaustLayout) -> PackedFloat32Array:
	if spec.exhaust_ir_path != "":
		return _kernel(spec.exhaust_ir_path)
	var base_path := _base_ir_path(layout)
	var key := _ir_key(spec, layout, base_path)
	if _generated_irs.has(key):
		return _generated_irs[key]
	var base := _kernel(base_path)
	var body := ExhaustIr.modify(base, spec, layout)
	if body.is_empty():
		body = base
	_generated_irs[key] = body
	return body


static func _base_ir_path(layout: ExhaustLayout) -> String:
	if layout == null:
		return IR_MUFFLER
	for pipe in layout.pipes:
		if pipe.kind == "muffler":
			return IR_MUFFLER
	return IR_OPEN


static func _ir_key(spec: EngineSpec, layout: ExhaustLayout, base_path: String) -> String:
	var layout_key := ""
	if layout != null:
		for pipe in layout.pipes:
			layout_key += "%s:%.4f:%.6f;" % [pipe.kind, pipe.length_m(), pipe.area_m2()]
	return "%s|%d|%.2f|%.2f|%.2f|%s|%.2f|%s|%.1f|%s" % [
		base_path, spec.cylinders, spec.displacement_cc, spec.bore_mm, spec.stroke_mm, spec.header,
		spec.header_primary_mm, spec.muffler_style, spec.redline_rpm, layout_key,
	]


static func generated_ir_count() -> int:
	return _generated_irs.size()


static func clear_generated_irs() -> void:
	_generated_irs.clear()


static func _kernel(path: String) -> PackedFloat32Array:
	if _kernels.has(path):
		return _kernels[path]
	var pcm := _read_wav(path)
	var taps := MAX_TAPS
	if not pcm.is_empty():
		taps = mini(pcm.size(), MAX_TAPS)
	var kernel := PackedFloat32Array()
	kernel.resize(taps)
	if pcm.is_empty():
		for i in taps:
			var t := float(i) / RATE
			kernel[i] = exp(-t * 90.0) * sin(TAU * 240.0 * t)
	else:
		# the recording plays at the output rate: every sample is a tap, up to MAX_TAPS
		for i in taps:
			kernel[i] = pcm[i]
	var weight := 0.0
	for i in taps:
		weight += absf(kernel[i])
	if weight > 0.0:
		for i in taps:
			kernel[i] /= weight
	_kernels[path] = kernel
	return kernel


static func _read_wav(path: String) -> PackedFloat32Array:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return PackedFloat32Array()
	file.get_buffer(12)
	var pcm := PackedByteArray()
	var bits := 16
	while file.get_position() + 8 <= file.get_length():
		var chunk := file.get_buffer(4).get_string_from_ascii()
		var size := file.get_32()
		if chunk == "fmt ":
			file.get_16()
			file.get_16()
			file.get_32()
			file.get_32()
			file.get_16()
			bits = file.get_16()
			if size > 16:
				file.seek(file.get_position() + size - 16)
		elif chunk == "data":
			pcm = file.get_buffer(size)
			break
		else:
			file.seek(file.get_position() + size)
	file.close()
	if bits != 16 or pcm.size() < 2:
		return PackedFloat32Array()
	var count := pcm.size() >> 1
	var samples := PackedFloat32Array()
	samples.resize(count)
	var end := 0
	for i in count:
		var value := pcm[i * 2] | (pcm[i * 2 + 1] << 8)
		if value >= 32768:
			value -= 65536
		samples[i] = float(value)
		if value != 0:
			end = i + 1
	# keep the whole recording: the quiet tail is the sound of the canister and the room, and trimming it at an
	# absolute level (-50 dBFS here) was throwing away the part that gives the pipe its depth
	end = clampi(end, 0, mini(count, MAX_TAPS))
	if end == 0:
		return PackedFloat32Array()
	return samples.slice(0, end)
