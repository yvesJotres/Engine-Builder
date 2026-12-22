extends RefCounted

# Two 64-sample windows of lookahead. Apply one smooth gain curve to a
# pressure pulse instead of bending each sample toward a ceiling.
const WINDOW := 64
const DELAY := WINDOW * 2
const RELEASE := 1.0 - exp(-float(WINDOW) / (44100.0 * 0.020))

var _buffer := PackedFloat32Array()
var _cursor := 0
var _window_peak := 0.0
var _previous_safe_gain := 1.0
var _start_gain := 1.0
var _end_gain := 1.0


func _init() -> void:
	_buffer.resize(DELAY)


func reset() -> void:
	_buffer.fill(0.0)
	_cursor = 0
	_window_peak = 0.0
	_previous_safe_gain = 1.0
	_start_gain = 1.0
	_end_gain = 1.0


func process(sample: float, ceiling: float) -> float:
	var position := _cursor % WINDOW
	var gain := lerpf(_start_gain, _end_gain, float(position) / WINDOW)
	var output := _buffer[_cursor] * gain
	_buffer[_cursor] = sample
	_window_peak = maxf(_window_peak, absf(sample))
	_cursor = (_cursor + 1) % DELAY
	if position == WINDOW - 1:
		var safe_gain := ceiling / maxf(_window_peak, ceiling)
		# Both ends of the ramp must be safe for the window being played.
		_start_gain = _end_gain
		_end_gain = minf(_previous_safe_gain, minf(safe_gain, lerpf(_start_gain, 1.0, RELEASE)))
		_previous_safe_gain = safe_gain
		_window_peak = 0.0
	return output
