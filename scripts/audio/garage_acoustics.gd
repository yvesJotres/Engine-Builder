extends RefCounted

# First-order specular paths from each source to one stationary microphone.
# Dimensions and positions are in metres. Subtract the same travel time
# from both sources so their direct arrivals keep their phase difference.
const RATE := 44100.0
const SPEED_M_S := 343.0
const REFLECTION := 0.90 # assumed hard surfaces, pressure coefficient

var _history := PackedFloat32Array()
var _delays := PackedInt32Array()
var _gains := PackedFloat32Array()
var _head := 0
var _direct_delay := 0


func configure(size: Vector3, source: Vector3, mic: Vector3, exponent: float, nearest_m: float) -> void:
	_delays.clear()
	_gains.clear()
	var direct := source.distance_to(mic)
	_direct_delay = maxi(0, roundi((direct - nearest_m) * RATE / SPEED_M_S))
	var longest := _direct_delay
	for axis in 3:
		for wall in [0.0, size[axis]]:
			var image := source
			image[axis] = 2.0 * wall - source[axis]
			var path := image.distance_to(mic)
			var delay := maxi(0, roundi((path - nearest_m) * RATE / SPEED_M_S))
			_delays.append(delay)
			_gains.append(REFLECTION * pow(direct / path, exponent))
			longest = maxi(longest, delay)
	_history.resize(longest + 1)
	reset()


func reset() -> void:
	_history.fill(0.0)
	_head = 0


func propagate(pressure: float) -> float:
	_history[_head] = pressure
	var heard := _history[_head - _direct_delay]
	for i in _delays.size():
		# Packed array negative indices wrap once from the end.
		heard += _history[_head - _delays[i]] * _gains[i]
	_head = (_head + 1) % _history.size()
	return heard
