class_name StarterLayer
extends SoundLayer

# A brush crossing a segment gives the housing an impulse. Its vibration
# lasts across impacts, so the whine follows the shaft but the resonances
# stay in the housing. Modal frequencies and decay times are estimates.
class Ring:
	var a: float
	var b: float
	var excitation: float
	var y := 0.0
	var previous := 0.0

	func _init(hz: float, seconds: float) -> void:
		var angle := TAU * hz / SoundLayer.RATE
		var decay := exp(-1.0 / (SoundLayer.RATE * seconds))
		a = 2.0 * decay * cos(angle)
		b = decay * decay
		excitation = sin(angle)

	func tick(force: float) -> float:
		var value := a * y - b * previous + force * excitation
		previous = y
		y = value
		return value

	func reset() -> void:
		y = 0.0
		previous = 0.0


const SEED := 4242
const RELEASE_S := 0.025
var _brush := Ring.new(1520.0, 0.00085)
var _case := Ring.new(2950.0, 0.00058)
var _drive := Ring.new(840.0, 0.0015)
var _relay := Ring.new(4670.0, 0.0011)
var _rng := RandomNumberGenerator.new()
var _segments_per_turn := 4.4 * 17.0
var _free_rpm := 900.0
var _speed := 0.0
var _phase := 0.0
var _load := 0.0
var _power := 0.0
var _button := false
var _contact := false
var _tail := 0
var _brush_level := 0.0
var _last_noise := 0.0


func _init() -> void:
	reset()


func configure(spec: EngineSpec) -> void:
	_segments_per_turn = maxf(spec.starter_reduction, 0.1) * maxf(spec.starter_segments, 1.0)
	_free_rpm = maxf(spec.starter_free_rpm, 1.0)
	reset()


func reset() -> void:
	_rng.seed = SEED
	for ring in [_brush, _case, _drive, _relay]:
		ring.reset()
	_speed = 0.0
	_phase = 0.0
	_load = 0.0
	_power = 0.0
	_button = false
	_contact = false
	_tail = 0
	_brush_level = 0.0
	_last_noise = 0.0


func render(frames: int, c: SoundContext) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(frames)
	if frames == 0:
		return out
	var modeled := c.starter_rpm >= 0.0
	var button := c.starter > 0.5
	var contact := c.starter_contact if modeled else button and not (c.running and c.rpm > _free_rpm)
	var speed := c.starter_rpm if modeled else (minf(c.rpm, _free_rpm) if contact else 0.0)
	var press := button and not _button
	var contact_changed := contact != _contact
	_button = button
	_contact = contact
	if press or contact_changed or contact or speed > 1.0:
		_tail = ceili(RELEASE_S * SoundLayer.RATE)
	elif _tail <= 0:
		return out
	# The control rate varies between gameplay and the audio lab. Interpolate
	# shaft velocity, keeping the fractional segment position across buffers.
	var speed_step := (speed - _speed) / frames
	var target_load := c.starter_load if modeled else (1.0 - speed / _free_rpm if contact else 0.0)
	var load_step := (target_load - _load) / frames
	var power_a := 1.0 - exp(-1.0 / (SoundLayer.RATE * 0.003))
	var brush_decay := exp(-1.0 / (SoundLayer.RATE * 0.00045))
	var contact_level := 1.0 if contact else 0.0
	var gain := 1.0 if modeled else 0.35
	for i in frames:
		_speed += speed_step
		_load += load_step
		_power += power_a * (contact_level - _power)
		var spin := clampf(_speed / _free_rpm, 0.0, 1.0)
		var noise := _rng.randf_range(-1.0, 1.0)
		var step := minf(_speed * _segments_per_turn / (60.0 * SoundLayer.RATE), 0.45)
		_phase += step
		var impact := 0.0
		if _phase >= 1.0:
			_phase -= 1.0
			# Back EMF reduces the current. Estimate acoustic amplitude
			# from the square root of the remaining current fraction.
			var brush_amp := sqrt(maxf(0.0, 1.0 - spin))
			# Contact force varies from one segment to the next. The motor
			# still brushes the commutator as the unpowered rotor coasts.
			impact = spin * (0.08 + 1.8 * brush_amp * _power) * (1.0 + 0.32 * noise)
			_brush_level = impact
		_brush_level *= brush_decay
		var scrape := (0.55 * noise + 0.45 * _last_noise) * _brush_level
		_last_noise = noise
		var force := impact + 0.36 * scrape
		var brush := _brush.tick(force)
		var housing := _case.tick(force + 0.30 * scrape)
		var gear := _drive.tick(noise * _load * spin)
		var click := 0.0
		if i == 0:
			if press:
				click += 0.17
			if contact_changed:
				click += 0.11 if contact else -0.022
		var relay := _relay.tick(click + 0.012 * scrape)
		var motor := (0.045 * brush + 0.04 * housing + 0.045 * scrape) * (0.76 + 2.0 * _load) + 0.016 * gear
		out[i] = clampf(gain * motor + relay, -1.0, 1.0)
	if not contact and speed <= 1.0:
		_tail -= frames
		if _tail <= 0:
			reset()
			_button = button
	return out
