class_name ValvetrainLayer
extends SoundLayer

# Valve seat impacts and cam chain rattle. Only four-stroke engines have poppet valves, so a two-stroke gets silence.
#
# A valve event is an impact: an impulse into a fixed structure, which rings its own modes. So each event is fed as an impulse
# into a few damped resonators, and what comes out is linear in the events (two events together sound as the two sounded alone).
# The size of the impulse follows the valve's speed through the cam card's 0.050 inch checking lift, where the cam ramp hands the
# valve to its seat: speed in metres per crank degree from the engine's own lift curve, times the crank's degrees per second,
# which is proportional to rpm. Impact momentum, so the amplitude, goes with that speed, up to the engine's redline.

const SEED := 4417 # fixed seed, so the same engine state always renders the same sound
const RING_TAU_S := 0.001 # how long a click rings, an estimate. Short enough that each mode is wider than the gap between the firing-order lines at any rpm, so the level follows rpm smoothly instead of jumping as a line crosses a mode (a real head has many overlapping modes)
const RING_HZ := [1500.0, 2450.0, 4000.0] # the head's ringing modes: not measured, three modes across the 1.5-4 kHz band the click always used
const ANCHOR := 0.30 # impulse size of one event on a four-valve engine at its redline. The one free constant: set so the layer's rms at
# 12000 rpm on the ZX-25R equals what the previous model gave there (-20.3 dBFS), anchoring the level where that model had not yet
# hit its ceiling. Not derived from physics: the sources fix the rise with rpm and the linearity, not the absolute level.
const FALLBACK_REDLINE_RPM := 12000.0 # a bare SoundContext, with no spec, has no redline
const FALLBACK_REL := [0.55, 0.95, 0.45, 1.20] # relative size of the four events without a spec, the earlier estimates
const CHAIN_GAIN := 0.08
const JITTER := 0.15 # click timing jitter, as a share of the event interval (the fallback grid only)
const LIMIT := 0.2 # soft ceiling, so overlapping clicks never pass the nominal peak
const CHAIN_MOD_SAMPLES := 2205.0 # the chain level picks a new target every 50 ms
const CHAIN_SMOOTH := 0.0005 # chain level glides to its target over about 45 ms
const NOISE_SIZE := 32768 # samples in the noise table; a power of two so the index wraps with a mask
const NOISE_MASK := NOISE_SIZE - 1
const CHAIN_NOISE_OFFSET := 12011 # the chain reads the table from somewhere else, so it is not the tick's noise
const SPEED_STEP_DEG := 0.25 # crank degrees between lift samples when looking for the checking lift
const SPEED_SPAN_DEG := 1.0 # and the span the valve speed is taken over

var _rng := RandomNumberGenerator.new()
var _clock := 0.0 # samples rendered so far
var _slot := 0.0 # grid position of the next valve event (fallback grid)
var _next_click := 0.0 # when the next click sounds, jittered off the grid (fallback grid)
var _a1 := PackedFloat32Array([0.0, 0.0, 0.0]) # the three resonators: y[n] = a1*y[n-1] + a2*y[n-2] + b*x[n]
var _a2 := PackedFloat32Array([0.0, 0.0, 0.0])
var _b := 0.0
var _y0a := 0.0
var _y0b := 0.0
var _y1a := 0.0
var _y1b := 0.0
var _y2a := 0.0
var _y2b := 0.0
var _chain_hp_a := 0.0
var _chain_hp_x := 0.0
var _chain_hp_y := 0.0
var _chain_lp_b := 0.0
var _chain_lp := 0.0
var _chain_am := 0.5 # slowly wandering chain level
var _chain_target := 0.5
var _chain_next := 0.0 # clock value at which the chain picks a new target
var _configured := false
var _redline := FALLBACK_REDLINE_RPM
var _intake_open := 0.0
var _intake_close := 0.0
var _exhaust_open := 0.0
var _exhaust_close := 0.0
var _clicks := PackedFloat32Array() # this block's impulses, by sample, from the valve events found in it
var _noise := PackedFloat32Array() # a fixed table of white noise for the chain: the fixed seed makes a render repeatable, the table makes it cheap
var _noise_at := 0
var _event_deg := PackedFloat32Array() # the four valve events, crank degrees
var _event_rel := PackedFloat32Array() # how big each event's impulse is, relative to the redline anchor
var _phases := PackedFloat64Array() # kept for the silent branch


func _init() -> void:
	_rng.seed = SEED
	_fill_noise()
	_set_events(0.0, 0.0, 0.0, 0.0, FALLBACK_REL)
	var r := exp(-1.0 / (RING_TAU_S * SoundLayer.RATE))
	for k in 3:
		var theta := TAU * float(RING_HZ[k]) / SoundLayer.RATE
		_a1[k] = 2.0 * r * cos(theta)
		_a2[k] = -r * r
	# a unit impulse into one mode peaks near 1/3, so the three together peak near 1
	_b = sin(TAU * float(RING_HZ[1]) / SoundLayer.RATE) / 3.0
	# the chain: high-pass at 800 Hz and low-pass at 3 kHz
	_chain_hp_a = _pole(800.0)
	_chain_lp_b = 1.0 - _pole(3000.0)


func configure(spec: EngineSpec) -> void:
	_intake_open = spec.intake_open_deg()
	_intake_close = spec.intake_close_deg()
	_exhaust_open = spec.exhaust_open_deg()
	_exhaust_close = spec.exhaust_close_deg()
	_redline = maxf(spec.redline_rpm, 1000.0)
	_configured = true
	# the valve's speed at the checking lift on each of the four events, from the engine's own lift curve
	var speeds: Array[float] = [
		_flank_speed(spec, true, true), _flank_speed(spec, true, false),
		_flank_speed(spec, false, true), _flank_speed(spec, false, false),
	]
	var mean: float = (speeds[0] + speeds[1] + speeds[2] + speeds[3]) * 0.25
	var rel: Array = FALLBACK_REL
	if mean > 0.0:
		# the valves of one kind seat together, so their impacts add: a four-valve engine (two of each kind) is the reference
		var together := maxf(float(spec.valves_per_cylinder) * 0.5, 1.0) * 0.5
		rel = [speeds[0] / mean * together, speeds[1] / mean * together, speeds[2] / mean * together, speeds[3] / mean * together]
	_set_events(_intake_open, _intake_close, _exhaust_open, _exhaust_close, rel)
	reset()


# Valve speed, metres per crank degree, where the lift crosses the 0.050 inch checking height: on the opening flank, or on the
# closing one. Zero if the lobe never reaches it.
func _flank_speed(spec: EngineSpec, intake: bool, opening: bool) -> float:
	var open_deg := spec.intake_open_deg() if intake else spec.exhaust_open_deg()
	var close_deg := spec.intake_close_deg() if intake else spec.exhaust_close_deg()
	var phi := open_deg
	var at := NAN
	while phi <= close_deg:
		if Cylinder.valve_lift(spec, intake, phi) >= Cylinder.CHECK_LIFT_M:
			if is_nan(at) or not opening:
				at = phi # first crossing going up, or the last one going down
			if opening:
				break
		phi += SPEED_STEP_DEG
	if is_nan(at):
		return 0.0
	var half := SPEED_SPAN_DEG * 0.5
	return absf(Cylinder.valve_lift(spec, intake, at + half) - Cylinder.valve_lift(spec, intake, at - half)) / SPEED_SPAN_DEG


func _fill_noise() -> void:
	_noise.resize(NOISE_SIZE)
	for i in NOISE_SIZE:
		_noise[i] = _rng.randf_range(-1.0, 1.0)
	_rng.seed = SEED + 1 # the chain target draws from its own stream


func _set_events(intake_open: float, intake_close: float, exhaust_open: float, exhaust_close: float, rel: Array) -> void:
	_event_deg = PackedFloat32Array([intake_open, intake_close, exhaust_open, exhaust_close])
	_event_rel = PackedFloat32Array([rel[0], rel[1], rel[2], rel[3]])


func _pole(hz: float) -> float:
	return exp(-2.0 * PI * hz / SoundLayer.RATE)


func reset() -> void:
	_rng.seed = SEED
	_fill_noise()
	_noise_at = 0
	_clock = 0.0
	_slot = 0.0
	_next_click = 0.0
	_y0a = 0.0
	_y0b = 0.0
	_y1a = 0.0
	_y1b = 0.0
	_y2a = 0.0
	_y2b = 0.0
	_chain_hp_x = 0.0
	_chain_hp_y = 0.0
	_chain_lp = 0.0
	_chain_am = 0.5
	_chain_target = 0.5
	_chain_next = 0.0
	_phases = PackedFloat64Array()


func render(frames: int, c: SoundContext) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(frames)
	if not c.four_stroke or not c.running or c.rpm < 1.0:
		# Move the grid up while silent, so a restart does not fire every click it missed at once.
		_clock += float(frames)
		_slot = _clock
		_next_click = _clock
		_y0a = 0.0
		_y0b = 0.0
		_y1a = 0.0
		_y1b = 0.0
		_y2a = 0.0
		_y2b = 0.0
		_phases = PackedFloat64Array()
		return out

	# Each valve opens and closes once per two crank turns, so events per second = cylinders * valves * rpm / 60.
	var interval := SoundLayer.RATE * 60.0 / (float(maxi(c.cylinders, 1) * maxi(c.valves_per_cylinder, 1)) * c.rpm)
	interval = maxf(interval, 2.0)
	# impulse size: the valve's speed through the checking lift goes with rpm, so the impulse is the redline anchor times rpm / redline
	var scale := ANCHOR * c.rpm / _redline
	# The chain rattle is the idle sound and fades out as the engine speeds up.
	var chain_gain := clampf(1.0 - c.rpm / 5000.0, 0.0, 1.0) * CHAIN_GAIN

	# With live cylinder phases, put the click on the real valve event. Otherwise keep the uniform grid
	# fallback, which is still useful for a bare SoundContext in tests.
	var use_phases := _configured and c.cylinder_phase_deg.size() > 0
	var step_deg := c.rpm * 6.0 / SoundLayer.RATE # crank degrees per sample
	if use_phases:
		# The valve events of this block, found once: for each cylinder and valve event, how many crank degrees until it
		# next happens, and so which sample it falls in. The per-sample loop below then has nothing to search.
		if _clicks.size() != frames:
			_clicks.resize(frames)
		_clicks.fill(0.0)
		var span := step_deg * float(frames)
		for ci in c.cylinder_phase_deg.size():
			var phase := fposmod(c.cylinder_phase_deg[ci], 720.0)
			for ev in 4:
				var rel := fposmod(_event_deg[ev] - phase, 720.0)
				while rel <= span:
					if rel > 0.0:
						var index := clampi(int(ceil(rel / step_deg)) - 1, 0, frames - 1)
						_clicks[index] += _event_rel[ev] * scale
					rel += 720.0

	var chain_on := chain_gain > 0.0
	var fallback_scale := scale * 0.79 # the mean of the fallback event sizes
	for i in frames:
		var x := 0.0
		if use_phases:
			x = _clicks[i]
		else:
			while _clock >= _next_click:
				x += fallback_scale
				_slot += interval
				_next_click = _slot + _rng.randf_range(-JITTER, JITTER) * interval
		# three damped resonators, unrolled: this runs once per sample
		var y0 := _b * x + _a1[0] * _y0a + _a2[0] * _y0b
		_y0b = _y0a
		_y0a = y0
		var y1 := _b * x + _a1[1] * _y1a + _a2[1] * _y1b
		_y1b = _y1a
		_y1a = y1
		var y2 := _b * x + _a1[2] * _y2a + _a2[2] * _y2b
		_y2b = _y2a
		_y2a = y2
		var v := y0 + y1 + y2

		if chain_on:
			if _clock >= _chain_next:
				_chain_target = _rng.randf_range(0.2, 1.0)
				_chain_next += CHAIN_MOD_SAMPLES
			_chain_am += (_chain_target - _chain_am) * CHAIN_SMOOTH
			var y := _noise[(_noise_at + i * 7 + CHAIN_NOISE_OFFSET) & NOISE_MASK]
			var chp := _chain_hp_a * (_chain_hp_y + y - _chain_hp_x)
			_chain_hp_x = y
			_chain_hp_y = chp
			_chain_lp += _chain_lp_b * (chp - _chain_lp)
			v += _chain_lp * _chain_am * chain_gain

		out[i] = LIMIT * tanh(v / LIMIT)
		_clock += 1.0
	_noise_at = (_noise_at + frames * 7 + 1) & NOISE_MASK
	return out
