extends RefCounted

# Two-band tone control for the final mix: a low shelf (below LOW_HZ) and a high shelf (above HIGH_HZ), each +/- some dB.
# Each shelf is the signal plus a scaled one-pole split of it: a gentle 6 dB per octave slope, so the gain is 1 well below (low shelf) or above (high shelf)
# its corner and approaches the set value at the far end (about 1 dB short of a 6 dB setting an octave and a half past the corner). With both at 0 dB the filter is skipped.

const LOW_HZ := 200.0
const HIGH_HZ := 2000.0

var _low_a := 0.0
var _high_a := 0.0
var _low_g := 0.0 # linear gain minus one
var _high_g := 0.0
var _low_state := 0.0
var _high_state := 0.0


func set_gains(low_db: float, high_db: float, rate: float) -> void:
	_low_g = db_to_linear(low_db) - 1.0
	_high_g = db_to_linear(high_db) - 1.0
	_low_a = 1.0 - exp(-TAU * LOW_HZ / rate)
	_high_a = 1.0 - exp(-TAU * HIGH_HZ / rate)


func active() -> bool:
	return absf(_low_g) > 1.0e-6 or absf(_high_g) > 1.0e-6


func reset() -> void:
	_low_state = 0.0
	_high_state = 0.0


func process(x: float) -> float:
	_low_state += _low_a * (x - _low_state)
	_high_state += _high_a * (x - _high_state)
	return x + _low_g * _low_state + _high_g * (x - _high_state)
