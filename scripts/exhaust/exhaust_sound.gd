class_name ExhaustSound
extends RefCounted

# Far-field monopole pressure p = rho/(4 pi r) * dQ/dt. Q is total tail
# volume flow, including travel, losses and reflections in ExhaustNative.
const AIR_DENSITY := 1.204 # kg/m3 at 20 C
const RATE := 44100.0
var starved := false # set when the flow runs out mid-sound; EngineSound copies it out and clears it
var outlet_noise := 0.0 # Pa at the reference distance: broadband noise of the gas leaving the pipe
var insert_area_m2 := 0.0
var outlet_area_m2 := 0.0 # the opening the gas leaves through, 0 when unknown: no gas noise then
var outlet_radius_m := 0.0 # radius of one outlet; 0 when unknown
# Noise of a steady gas jet, W = AIR_DENSITY A U^3 (JET_K6 M^3 + JET_K8 M^5) with M = U / SOUND_SPEED: ambient density, whatever the gas temperature.
# JET_K8: free jet mixing, von Glahn, NASA TM X-68059 (1972), data 3e-5 to 6e-5. JET_K6: the lip of a plain pipe, which takes over at low speed,
# set from the measured 2 inch pipe in Gordon, NASA SP-189 paper 22, fig. 4 (70 dB at 51 m/s, 80 dB at 73 m/s).
# ESTIMATE: the pulsing outflow makes at each instant the noise of a steady jet at that speed, equally in all directions.
const SOUND_SPEED := 343.0
const JET_K8 := 3.0e-5
const JET_K6 := 8.5e-6
const JET_STROUHAL := 0.2 # f D / U at the spectrum's peak
# Corners, against the peak frequency, of three one-pole filters that follow the fine-scale jet spectrum G of Tam, Golebiowski and Seiner, AIAA 96-1716, eq. 6.
const JET_HIGH_PASS := 0.15
const JET_LOW_PASS := 2.66
const JET_LOW_PASS_2 := 25.0
const JET_BLOCK := 32 # samples between filter updates
var _jet_u := 0.0
var _jet_count := 0
var _jet_gain := 0.0 # brings the filtered noise to an rms of 1
var _jet_hp := 0.0
var _jet_lp := 0.0
var _jet_lp2 := 0.0
var _jet_low := 0.0
var _jet_s1 := 0.0
var _jet_s2 := 0.0

var _flow := PackedFloat32Array()
var _read := 0
var _q := 0.0
var _prev_f := 0.0
var _mouth := 0.0 # Pa, the radiated pressure after the outlet's own low-pass
var _pressure_flow_ready := false
var _rng := 1
var _last_white := 0.0
const PRESSURE_SCALE := AIR_DENSITY * RATE / (4.0 * PI * EngineSound.PHYSICAL_REF_M)


func _init() -> void:
	reset()


func reset() -> void:
	_flow = PackedFloat32Array()
	_read = 0
	_q = 0.0
	_prev_f = 0.0
	_mouth = 0.0
	_pressure_flow_ready = false
	_rng = 1
	outlet_noise = 0.0
	_jet_count = 0
	_jet_low = 0.0
	_jet_s1 = 0.0
	_jet_s2 = 0.0
	starved = false


# Appends tail flow samples to the queue the sound reads from.
func push(samples: PackedFloat32Array) -> void:
	if _read > 4096:
		_flow = _flow.slice(_read)
		_read = 0
	_flow.append_array(samples)


func pending() -> int:
	return _flow.size() - _read


func trim_pending(limit: int) -> void:
	var next := maxi(_read, _flow.size() - limit)
	if next != _read:
		# A dropped block breaks the flow history. Resume the derivative
		# from the new sample instead of radiating the jump as a pulse.
		_pressure_flow_ready = false
		_read = next


# One exhaust sample per audio sample: the pressure the outlet flow radiates. The gas noise is left beside it in outlet_noise.
func excite() -> float:
	var fresh := false
	if _read < _flow.size():
		fresh = true
		_q = _flow[_read]
		_read += 1
	elif not _flow.is_empty():
		starved = true
		_q += (0.0 - _q) * 0.02
	else:
		_q *= 0.98
	# At stream startup or after a gap, the first sample establishes the reference flow. There is no known physical step before it.
	var pressure := (_q - _prev_f) * PRESSURE_SCALE if fresh and _pressure_flow_ready else 0.0
	_pressure_flow_ready = fresh
	_prev_f = _q
	# Above c / a the opening is no longer small against the wave and stops gaining 6 dB an octave: the air-mass and resistance load of an unflanged
	# pipe (Levine and Schwinger, Phys. Rev. 73, 383, 1948), whose corner is 1 / 0.4076 of c / a. The gas solver loads the pipe the same way.
	if outlet_radius_m > 0.0:
		_mouth += (pressure - _mouth) * (1.0 - exp(-2.454 * SOUND_SPEED / outlet_radius_m / RATE))
		pressure = _mouth
	outlet_noise = _jet_noise(_q / outlet_area_m2) if fresh and outlet_area_m2 > 0.0 else 0.0
	return pressure


# Only outflow makes a jet outside the pipe.
func _jet_noise(speed: float) -> float:
	var u := maxf(speed, 0.0)
	if _jet_count == 0:
		_shape_jet(u)
	_jet_count = (_jet_count + 1) % JET_BLOCK
	_jet_low += _jet_hp * (_white() - _jet_low)
	var x := _last_white - _jet_low
	_jet_s1 += _jet_lp * (x - _jet_s1)
	_jet_s2 += _jet_lp2 * (_jet_s1 - _jet_s2)
	return _jet_s2 * _jet_gain * jet_pressure(u, outlet_area_m2)


# Rms pressure at the reference distance, from W = 4 pi r^2 p^2 / (rho c).
static func jet_pressure(u: float, area: float) -> float:
	var mach := u / SOUND_SPEED
	return AIR_DENSITY * u * u * u / SOUND_SPEED * sqrt(area / (4.0 * PI) * (JET_K6 + JET_K8 * mach * mach)) / EngineSound.PHYSICAL_REF_M


# The noise moves up in pitch with the gas speed and down with the size of the opening.
func _shape_jet(u: float) -> void:
	var peak_hz := maxf(JET_STROUHAL * u / sqrt(4.0 * outlet_area_m2 / PI), 1.0)
	_jet_hp = 1.0 - exp(-TAU * JET_HIGH_PASS * peak_hz / RATE)
	_jet_lp = 1.0 - exp(-TAU * JET_LOW_PASS * peak_hz / RATE)
	_jet_lp2 = 1.0 - exp(-TAU * JET_LOW_PASS_2 * peak_hz / RATE)
	# Steady variance of the three filters fed white noise of variance 1/3: the two low-passes, less what the high-pass takes away.
	_jet_gain = 1.0 / sqrt((_pair_power(_jet_lp, _jet_lp2) * _jet_lp / (_jet_lp + _jet_hp - _jet_lp * _jet_hp)) / 3.0)


static func _pair_power(a: float, b: float) -> float:
	var p := 1.0 - a
	var q := 1.0 - b
	return a * a * b * b * (1.0 + p * q) / ((1.0 - p * p) * (1.0 - q * q) * (1.0 - p * q))


func _white() -> float:
	_rng = (_rng * 1103515245 + 12345) & 0x7fffffff
	_last_white = float(_rng) / 1073741823.5 - 1.0
	return _last_white


static func alpha(cutoff: float) -> float:
	var rc := 1.0 / (TAU * cutoff)
	var dt := 1.0 / RATE
	return dt / (rc + dt)

