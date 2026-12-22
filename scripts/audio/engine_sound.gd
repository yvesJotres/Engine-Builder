class_name EngineSound
extends AudioStreamPlayer3D

# ExhaustNative advances the gas through the drawn pipes and samples outlet
# volume flow at 44.1 kHz. Radiate that flow once, then mix the live layers.

const RATE := 44100.0
const MAX_SAMPLE := 0.68 # leave room for the 3D player's +3 dB near field
# Pressure at 1.8 m that maps to one digital unit: the only volume in the mix, the same for every engine at every speed, like the
# recording level of one microphone. The loudest four-stroke, the Fireblade at its redline, peaks at 19.8 Pa and just fits under MAX_SAMPLE.
const FULL_SCALE_PA := 30.0
# Reserve capacity for large backend reads (4096 frames on Dummy).
# Fill only with live samples, never synthesize ahead to fill the ring.
const MAX_BLOCK := 2048
const MAX_PENDING := 2 * MAX_BLOCK # allow one missed render deadline before dropping input
const BUFFER_SECONDS := 0.10
const DUMMY_PULL := 4096 # headless backend drains 4096 samples at once
const START_RESERVE := 2560 # ~58 ms at 44.1 kHz, covering a 50 ms frame plus a mixer read
const AUDIO_BUDGET_USEC := 4000
const AUDIO_CHUNK := 512
var dropped_frames := 0
var _last_skips := 0
var _primed := false
var _reserve := START_RESERVE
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
const AIRBOX_TRANSMISSION := 0.025 # estimated pressure fraction radiated through the airbox
const INTAKE_HZ := 1400.0 # the intake honk, brighter than the muffled exhaust body
# Spatial falloff. The tailpipe is a point source: pressure falls as 1/r, 6.02 dB per doubling (SpatialFalloff has
# the model and why the inverse-SQUARE model would double-count). UNIT_SIZE is the 1/r reference distance, 1.8 m;
# MAX_DB caps the near field, so the engine is level inside 1.27 m and 1/r from there out; MAX_DISTANCE is Godot's
# linear cull to silence, placed 100x the reference (40 dB down, 180 m) so it never warps the audible curve.
const UNIT_SIZE := 18.0
const GaragePath := preload("res://scripts/audio/garage_acoustics.gd")
const PlaybackLimiter := preload("res://scripts/audio/playback_limiter.gd")
var _playback_limiter := PlaybackLimiter.new()
var _tail_path: GaragePath
var _engine_path: GaragePath
# Engine-borne sound against distance, pressure ~ r^-ENGINE_MIC_EXPONENT. Two recordings of the same Ninja 300 idle, the mic 0.15 m from the engine and about 1 m away at
# the exhaust, differ in their engine-borne 1 to 4 kHz level by at least 25 to 29 dB; 1/r gives 16 dB over that ratio of distances, so the exponent is at least 1.8. The distances are
# estimates (not measured), so this is an estimate too: 2.0.
const ENGINE_MIC_EXPONENT := 2.0
const MIC_REFERENCE_M := 1.1 # m, the listener distance the source levels are tuned at: the camera sits about 11 scene units (1.1 m) off the engine
const MAX_DB := 3.0
const MAX_DISTANCE := SpatialFalloff.CULL_FACTOR * UNIT_SIZE

var starved := false
var rpm := 900.0
# t_010212fa: latched when the live gate closes (clear_pending). While set, incoming
# flow is dropped — the consumer is paused and nothing drains the queue, so pushing
# would age into a stale backlog that replays ahead of the first fired pulse on
# restart. Cleared once the engine spins again (rpm > 1). Godot ignores
# stream_paused=true on a STOPPED player, so the pause flag alone cannot signal the
# stall hold; this latch can. Offline rendering never calls clear_pending, so it is
# never set there.
var _gate_closed := false
var audio_enabled := true
var master_gain := 1.0 # the player's volume, the same for every engine; the limiter catches what it pushes over the ceiling
var exh := ExhaustSound.new() # the exhaust pulse: edge, rasp and level

var _intake_flow := PackedFloat32Array()
var _intake_read := 0
var _intake_q := 0.0
var _intake_lp := 0.0
var _mouth_q := 0.0
var _mouth_flow_ready := false
var _mouth_scale := 0.0
var _airbox := false # the intake flow comes from the airbox model, already at the snorkel mouth
var pressure_peak_pa := 0.0
var output_guard_samples := 0
var _intake_scale := 1.0 # from the panel: multiplies the intake noise level
var _intake_a := 0.0
var _mic_exhaust := 1.0 # linear gain of the exhaust outlet at the listener, against the tuned listener distance
var _mic_engine := 1.0 # the same for the engine-borne sources (intake, valvetrain, mechanical, driveline), which sit at the engine
const PHYSICAL_REF_M := UNIT_SIZE * 0.1 # m: the distance UNIT_SIZE stands for, where the physical body is pressure
var _fire_frames := 0.0 # audio frames since the engine started firing
var _pop_left := 0.0 # s of bang left
var _pop_amp := 0.0
var _pop_phase := 0.0
var _pop_gap := 0.0 # s left of the refractory period
var _pop_lp := 0.0 # one-pole low-pass state
var _pop_seed := 12345
var compressor_load := 0.0
var output_rms := 0.0 # estimated pressure at the reference distance, before playback gain
var _compressor_phase := 0.0
var _compressor_blades := 9.0
var drive := SoundContext.new() # what the sound layers need to know: the game fills it every frame
var _layers := LayerBank.new() # valve tick, bottom end, driveline, turbo and knock, added to the mix


func setup(_spec: EngineSpec, layout: ExhaustLayout = null) -> void:
	_tail_path = null
	_engine_path = null
	clear_pending()
	_gate_closed = false
	dropped_frames = 0
	pressure_peak_pa = 0.0
	output_guard_samples = 0
	_airbox = _spec.sound_pressure_playback and _spec.stroke_type == "four_stroke"
	_compressor_phase = 0.0
	_compressor_blades = maxf(_spec.compressor_blade_count, 1.0)
	# The sim sends mean volume flow per cylinder, positive into the engine.
	_mouth_scale = -_spec.cylinders * ExhaustSound.PRESSURE_SCALE
	if not _airbox:
		_mouth_scale *= AIRBOX_TRANSMISSION
	_intake_a = ExhaustSound.alpha(INTAKE_HZ)
	_layers = LayerBank.standard()
	_layers.configure(_spec)
	apply_levels(_spec) # the bank exists now, so the panel levels can scale it
	exh.outlet_area_m2 = 0.0
	exh.outlet_radius_m = 0.0
	if layout != null and not layout.pipes.is_empty() and layout.pipes[-1].kind == "tail":
		exh.outlet_area_m2 = layout.insert_area_m2
		if layout.insert_area_m2 <= 0.0:
			for pipe in layout.pipes:
				if pipe.kind == "tail":
					exh.outlet_area_m2 += pipe.area_m2()
		exh.outlet_radius_m = sqrt((layout.insert_area_m2 if layout.insert_area_m2 > 0.0 else layout.pipes[-1].area_m2()) / PI)
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	var dummy := AudioServer.get_driver_name() == "Dummy"
	_reserve = START_RESERVE + (DUMMY_PULL if dummy else 0)
	gen.buffer_length = 2.0 * BUFFER_SECONDS if dummy else BUFFER_SECONDS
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
	_tail_path = null
	_engine_path = null
	_mic_exhaust = mic_gain(exhaust_m, reference_m)
	_mic_engine = mic_gain(engine_m, reference_m, ENGINE_MIC_EXPONENT)


func set_garage_mic(size: Vector3, tail: Vector3, block: Vector3, mic: Vector3) -> void:
	var tail_m := tail.distance_to(mic)
	var block_m := block.distance_to(mic)
	set_mic(tail_m, block_m)
	var nearest := minf(tail_m, block_m)
	_tail_path = GaragePath.new()
	_engine_path = GaragePath.new()
	_tail_path.configure(size, tail, mic, 1.0, nearest)
	_engine_path.configure(size, block, mic, ENGINE_MIC_EXPONENT, nearest)


# exponent 1 is the free-field point source (SpatialFalloff). The engine is not a point: the valve gear, chain and gears are spread over the casing and shadowed
# by it, and the recordings fall faster than 1/r (see ENGINE_MIC_EXPONENT).
static func mic_gain(distance_m: float, reference_m: float = MIC_REFERENCE_M, exponent: float = 1.0) -> float:
	if distance_m <= 0.0:
		return 1.0
	return db_to_linear(exponent * SpatialFalloff.free_field_db(distance_m, reference_m))


func push_flow(samples: PackedFloat32Array) -> void:
	if rpm > 1.0 or drive.starter > 0.0:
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
	if rpm > 1.0 or drive.starter > 0.0:
		_gate_closed = false
	if samples.is_empty():
		return
	if _gate_closed or stream_paused: # t_010212fa: see push_flow — no backlog while gated off
		return
	if _intake_read > 4096:
		_intake_flow = _intake_flow.slice(_intake_read)
		_intake_read = 0
	_intake_flow.append_array(samples)


func set_cylinders(_cylinders: Array[Cylinder]) -> void:
	pass


# The sound levels from the panel. Called at setup and whenever the panel changes, so the sliders work while the engine runs.
func apply_levels(spec: EngineSpec) -> void:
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


func render(frames: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(frames)
	if not audio_enabled or frames <= 0:
		output_rms = 0.0
		return out
	# time since the engine started firing: the rpm-locked layers fade in over it, so a catch does not sweep like a spaceship
	_fire_frames = _fire_frames + frames if drive.running else 0.0
	drive.fire_time = _fire_frames / RATE
	# The sim reports the crank phase at the end of the queued audio.
	# Back up to this chunk so a split buffer never replays valve impacts.
	drive.phase_offset_deg = -exh.pending() * drive.rpm * 6.0 / RATE
	var layer_mix := _layers.render(frames, drive, true)
	var acc := 0.0
	var peak := 0.0
	for i in frames:
		var pressure := exh.excite()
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
		var tail := pressure + exh.outlet_noise
		var block := intake + whine + layer_mix[i]
		if _tail_path != null:
			tail = _tail_path.propagate(tail)
			block = _engine_path.propagate(block)
		var mix := tail * _mic_exhaust + block * _mic_engine
		var starter := _layers.starter_mix[i] * _mic_engine
		var pop := _pop_sample() * _mic_exhaust
		var source := mix + starter + pop
		acc += source * source
		peak = maxf(peak, absf(source))
		var sample := source / FULL_SCALE_PA
		if absf(sample) > MAX_SAMPLE:
			output_guard_samples += 1
		sample = _playback_limiter.process(sample * master_gain, MAX_SAMPLE) # only overloads: a bang, or a two-stroke, whose silencer is not modelled yet
		out[i] = Vector2(sample, sample)
	pressure_peak_pa = maxf(pressure_peak_pa, peak)
	if exh.starved:
		starved = true
		exh.starved = false
	output_rms = sqrt(acc / float(frames))
	return out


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
	_intake_flow = PackedFloat32Array()
	_intake_read = 0
	_intake_q = 0.0
	_intake_lp = 0.0
	_mouth_q = 0.0
	_mouth_flow_ready = false
	_playback_limiter.reset()
	exh.reset()
	if _tail_path != null:
		_tail_path.reset()
		_engine_path.reset()
	_last_skips = 0
	_primed = false
	_pop_left = 0.0
	_pop_gap = 0.0
	_fire_frames = 0.0
	output_rms = 0.0
	starved = false
	_layers.reset()


# Prime immediately when a playback is already available. Some 3D
# backends defer playback creation until the next physics tick.
func start_live() -> void:
	play()
	if has_stream_playback():
		var pb := get_stream_playback() as AudioStreamGeneratorPlayback
		if pb != null:
			_prime(pb)


func _prime(pb: AudioStreamGeneratorPlayback) -> void:
	var pad := PackedVector2Array()
	pad.resize(mini(pb.get_frames_available(), _reserve))
	if not pad.is_empty():
		_primed = pb.push_buffer(pad)


func _process(delta: float) -> void:
	if not audio_enabled or stream == null or not playing or stream_paused:
		return
	var pb := get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var skips := pb.get_skips()
	starved = skips > _last_skips
	_last_skips = skips
	# Bound latency while allowing a hitch to drain across successive frames.
	dropped_frames += maxi(0, exh.pending() - MAX_PENDING)
	exh.trim_pending(MAX_PENDING)
	var intake_start := maxi(_intake_read, _intake_flow.size() - MAX_PENDING)
	if intake_start != _intake_read:
		_mouth_flow_ready = false
		_intake_read = intake_start
	# Prime on start and after underruns. Filling all free space
	# with predicted flow would repeatedly fade and reattack the pulses.
	var available_samples := mini(exh.pending(), MAX_BLOCK)
	if not _primed or starved:
		_prime(pb)
	var room := mini(pb.get_frames_available(), available_samples)
	if available_samples == 0 and rpm <= 1.0 and drive.starter == 0.0:
		# Ring down only during the short stall fade.
		room = mini(pb.get_frames_available(), mini(MAX_BLOCK, roundi(delta * RATE)))
	if room <= 0:
		return
	var started := Time.get_ticks_usec()
	while room > 0:
		var chunk := mini(room, AUDIO_CHUNK)
		pb.push_buffer(render(chunk))
		room -= chunk
		if Time.get_ticks_usec() - started >= AUDIO_BUDGET_USEC:
			break


# The throttle and bypass have already limited runner flow at the mouth.
# Smooth the gas-step edges, then radiate the change in total flow as
# pressure. A steady air draw produces no periodic note.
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
	if _airbox:
		var step := _intake_q - _mouth_q if fresh and _mouth_flow_ready else 0.0
		_mouth_flow_ready = fresh
		_mouth_q = _intake_q
		return step * _mouth_scale * _intake_scale
	_intake_lp += _intake_a * (_intake_q - _intake_lp)
	var delta_q := _intake_a * (_intake_lp - _mouth_q)
	_mouth_q += delta_q
	return delta_q * _mouth_scale * _intake_scale
