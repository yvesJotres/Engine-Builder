class_name SuperchargerLayer
extends SoundLayer

# Mechanical supercharger whine: a rotor tone locked to engine speed, louder under load. Silent unless the bike has
# mechanical_blower set.

const DRIVE_RATIO := 1.0 # default impeller/rotor turns per crank turn
const WHINE_GAIN := 0.04 # whine amplitude at full load
const LOAD_FLOOR := 0.3 # share of the whine that stays at zero load (the rotor still spins over)
const SMOOTH_S := 0.03 # one-pole time for pitch and level
const HARMONIC_GAIN := 0.3 # second harmonic, gives the whine its edge
const GEAR_GAIN := 0.25 # drive-gear mesh tone relative to the main whine

var _freq := 0.0
var _phase := 0.0
var _level := 0.0
var _gear_freq := 0.0
var _gear_phase := 0.0
var _drive_ratio := DRIVE_RATIO
var _lobes := 3.0
var _blades := 9.0
var _gear_teeth := 0.0
var _type := "roots"


func _init() -> void:
	reset()


func configure(spec: EngineSpec) -> void:
	_type = spec.supercharger_type
	_drive_ratio = maxf(spec.supercharger_drive_ratio, 0.0)
	_lobes = maxf(spec.supercharger_lobes, 1.0)
	_blades = maxf(spec.supercharger_blades, 1.0)
	_gear_teeth = maxf(spec.supercharger_gear_teeth, 0.0)
	reset()


func reset() -> void:
	_freq = 0.0
	_phase = 0.0
	_level = 0.0
	_gear_freq = 0.0
	_gear_phase = 0.0


func render(frames: int, c: SoundContext) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(frames)
	var target := 0.0
	if c.blower and c.running and c.rpm >= 1.0 and _type != "none":
		target = WHINE_GAIN * (LOAD_FLOOR + (1.0 - LOAD_FLOOR) * c.engine_load)
	# Nothing to play: no blower, or the whine has glided down to zero. The per-sample loop would only write zeros.
	if target <= 0.0 and _level < 1e-6:
		_level = 0.0
		return out
	var orders := _lobes if _type == "roots" else _blades
	var f := c.rpm / 60.0 * _drive_ratio * orders
	var f_gear := c.rpm / 60.0 * _drive_ratio * _gear_teeth if _gear_teeth > 0.0 else 0.0
	var k := 1.0 - exp(-1.0 / (SMOOTH_S * SoundLayer.RATE))
	var dt := 1.0 / SoundLayer.RATE
	for i in frames:
		_freq += (f - _freq) * k
		_gear_freq += (f_gear - _gear_freq) * k
		_level += (target - _level) * k
		_phase = fmod(_phase + TAU * _freq * dt, TAU)
		_gear_phase = fmod(_gear_phase + TAU * _gear_freq * dt, TAU)
		var gear := GEAR_GAIN * _audible(_gear_freq) * sin(_gear_phase) if _gear_teeth > 0.0 else 0.0
		out[i] = _level * (_audible(_freq) * sin(_phase) + HARMONIC_GAIN * _audible(2.0 * _freq) * sin(2.0 * _phase) + gear)
	return out


# Weight of one partial: 1 below 40% of the sample rate, fading to 0 at 45%, and 0 above, so no partial folds back.
static func _audible(freq: float) -> float:
	return clampf((RATE * 0.45 - freq) / (RATE * 0.05), 0.0, 1.0)
