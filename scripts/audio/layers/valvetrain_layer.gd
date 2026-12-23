class_name ValvetrainLayer
extends SoundLayer

# Valve seat impacts, desmo rocker-to-rocker knocks and cam chain rattle. Only four-stroke engines have poppet valves, so a two-stroke gets silence.
#
# A valve event is an impact: an impulse into a fixed structure, which rings its own modes. So each event is fed as an impulse
# into a few damped resonators, and what comes out is linear in the events (two events together sound as the two sounded alone).
# Estimate each impulse from the moving valve heads' momentum. The ideal cam curve itself comes to rest at the seat.
# In the absence of lash and contact dynamics, speed at checking lift is a proxy for how fast the flank loads the head.

const SEED := 4417 # fixed seed, so the same engine state always renders the same sound
const RING_TAU_S := 0.001 # how long a click rings, an estimate. Short enough that each mode is wider than the gap between the firing-order lines at any rpm, so the level follows rpm smoothly instead of jumping as a line crosses a mode (a real head has many overlapping modes)
const RING_HZ := [1500.0, 2450.0, 4000.0] # the head's ringing modes: not measured, three modes across the 1.5-4 kHz band the click always used
const ANCHOR := 0.30 # existing acoustic scale, not a measured transfer from valve momentum to sound pressure
# The old anchor's four-valve reference has ~20 mm heads and ~48 micrometres/degree at 17000 rpm (~5 m/s).
# Use that same physical reference for all engines, independent of each engine's configured limiter.
const REFERENCE_DIAMETER_MM := 20.0
const REFERENCE_SPEED_M_S := 5.0
const FALLBACK_REDLINE_RPM := 12000.0 # a bare SoundContext, with no spec, has no redline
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
var _clicks := PackedFloat32Array() # this block's impulses, by sample, from the valve events found in it
var _noise := PackedFloat32Array() # a fixed table of white noise for the chain: the fixed seed makes a render repeatable, the table makes it cheap
var _noise_at := 0
var _event_deg := PackedFloat32Array() # the four valve events, crank degrees
var _event_rel := PackedFloat32Array() # configured impulse relative to the anchor per crank degree/second


func _init() -> void:
	_rng.seed = SEED
	_fill_noise()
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
	_event_deg = PackedFloat32Array([spec.intake_open_deg(), spec.intake_close_deg(),
			spec.exhaust_open_deg(), spec.exhaust_close_deg()])
	_event_rel.clear()
	# As in EngineModel._build_valves, the faces have constant thickness, so equal-density head masses scale
	# with area. Neglect the stems and followers. Each pair acts together, with the extra valve on the intake.
	var count := maxi(spec.valves_per_cylinder, 2)
	var intakes := ceili(count * 0.5)
	for intake: bool in [true, false]:
		var diameter := spec.intake_valve_mm if intake else spec.exhaust_valve_mm
		var together := intakes if intake else count - intakes
		var mass_ratio := 0.5 * together * pow(maxf(diameter, 0.0) / REFERENCE_DIAMETER_MM, 2.0)
		for opening: bool in [true, false]:
			_event_rel.append(mass_ratio * _flank_speed(spec, intake, opening) / REFERENCE_SPEED_M_S)
		if spec.desmo_play_mm > 0.0:
			for t in _desmo_transfers(spec, intake):
				_event_deg.append(t.x)
				_event_rel.append(mass_ratio * t.y / REFERENCE_SPEED_M_S)
	reset()


# A desmo valve has no spring holding it to one rocker: each time the cam's acceleration changes sign it crosses the play
# from one rocker to the other. Free flight at constant speed against a rocker under constant jerk J covers the play g
# after (6g/J)^(1/3) degrees and lands at J/2 * that squared. Gas load, oil and friction are left out.
# Only reversals above checking lift count: the fitted seat ramps have a wiggle of their own there, which no real cam has.
# Returns (crank degrees of the knock, metres per crank degree).
func _desmo_transfers(spec: EngineSpec, intake: bool) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var open_deg := spec.intake_open_deg() if intake else spec.exhaust_open_deg()
	var close_deg := spec.intake_close_deg() if intake else spec.exhaust_close_deg()
	var play_m := spec.desmo_play_mm * 0.001
	var h := SPEED_STEP_DEG * 2.0
	var last := 0.0
	var phi := open_deg + h
	while phi <= close_deg - h:
		var acc := (Cylinder.valve_lift(spec, intake, phi + h) - 2.0 * Cylinder.valve_lift(spec, intake, phi) \
				+ Cylinder.valve_lift(spec, intake, phi - h)) / (h * h)
		if last * acc < 0.0 and Cylinder.valve_lift(spec, intake, phi) > Cylinder.CHECK_LIFT_M:
			var jerk := absf(acc - last) / h
			var flight := pow(6.0 * play_m / jerk, 1.0 / 3.0)
			out.append(Vector2(phi + flight, 0.5 * jerk * flight * flight))
		last = acc
		phi += h
	return out


# Metres per crank degree at checking lift on each flank. For small lifts, use the cam card's half-lift limit.
func _flank_speed(spec: EngineSpec, intake: bool, opening: bool) -> float:
	var open_deg := spec.intake_open_deg() if intake else spec.exhaust_open_deg()
	var close_deg := spec.intake_close_deg() if intake else spec.exhaust_close_deg()
	var peak_mm := spec.intake_lift_mm if intake else spec.exhaust_lift_mm
	var check_m := minf(Cylinder.CHECK_LIFT_M, 0.0005 * peak_mm)
	if check_m <= 0.0:
		return 0.0
	var phi := open_deg
	var at := NAN
	while phi <= close_deg:
		if Cylinder.valve_lift(spec, intake, phi) >= check_m:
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
		return out

	# Each valve opens and closes once per two crank turns, so events per second = cylinders * valves * rpm / 60.
	var interval := SoundLayer.RATE * 60.0 / (float(maxi(c.cylinders, 1) * maxi(c.valves_per_cylinder, 1)) * c.rpm)
	interval = maxf(interval, 2.0)
	# Crank degrees per second convert the configured lift slopes to m/s.
	var scale := ANCHOR * c.rpm * 6.0
	# The chain rattle is the idle sound and fades out as the engine speeds up.
	var chain_gain := clampf(1.0 - c.rpm / 5000.0, 0.0, 1.0) * CHAIN_GAIN

	# With live cylinder phases, put the click on the real valve event. Otherwise keep the uniform grid
	# fallback, which is still useful for a bare SoundContext in tests.
	var use_phases := not _event_deg.is_empty() and not c.cylinder_phase_deg.is_empty()
	var step_deg := c.rpm * 6.0 / SoundLayer.RATE # crank degrees per sample
	if use_phases:
		# The valve events of this block, found once: for each cylinder and valve event, how many crank degrees until it
		# next happens, and so which sample it falls in. The per-sample loop below then has nothing to search.
		if _clicks.size() != frames:
			_clicks.resize(frames)
		_clicks.fill(0.0)
		var span := step_deg * float(frames)
		for ci in c.cylinder_phase_deg.size():
			var phase := fposmod(c.cylinder_phase_deg[ci] + c.phase_offset_deg, 720.0)
			for ev in _event_deg.size():
				var rel := fposmod(_event_deg[ev] - phase, 720.0)
				while rel <= span:
					if rel > 0.0:
						var index := clampi(int(ceil(rel / step_deg)) - 1, 0, frames - 1)
						_clicks[index] += _event_rel[ev] * scale
					rel += 720.0

	var chain_on := chain_gain > 0.0
	var fallback_scale := ANCHOR * c.rpm / FALLBACK_REDLINE_RPM * 0.79 # mean event size without a cam or phases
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
	_noise_at = (_noise_at + frames * 7) & NOISE_MASK
	return out
