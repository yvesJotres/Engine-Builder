class_name ExhaustSound
extends RefCounted

# Far-field monopole pressure p = rho/(4 pi r) * dQ/dt. Q is total tail
# volume flow, including travel, losses and reflections in ExhaustNative.
const AIR_DENSITY := 1.204 # kg/m3 at 20 C
const RATE := 44100.0
var starved := false # set when the flow runs out mid-sound; EngineSound copies it out and clears it
var outlet_radius_m := 0.0 # radius of one outlet; 0 when unknown
const SOUND_SPEED := 343.0

var _flow := PackedFloat32Array()
var _read := 0
var _q := 0.0
var _prev_f := 0.0
var _mouth := 0.0 # Pa, the radiated pressure after the outlet's own low-pass
var _pressure_flow_ready := false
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


# One exhaust sample per audio sample: the pressure the outlet flow radiates.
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
	return pressure


static func alpha(cutoff: float) -> float:
	var rc := 1.0 / (TAU * cutoff)
	var dt := 1.0 / RATE
	return dt / (rc + dt)

