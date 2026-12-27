extends RefCounted

# Airbox and ram air duct acoustics. The box stores compressible air; the duct to the nose carries waves both ways, so it has
# its own resonances. It is driven by the air actually drawn through the throttles and idle bypass. One way: the engine does not feel it.
# ESTIMATES, trial sizes accepted by the owner on 2026-12-24: no source gives this bike's box or duct. They set the rpm and strength of the intake howl.
const HEIGHT_M := 0.080
const DEPTH_M := 0.090
const SIDE_CLEARANCE_M := 0.090
const DUCT_LENGTH_M := 0.55
const DUCT_RADIUS_M := 0.025
# End corrections of an open pipe, in radii: 0.61 at the unflanged mouth (Levine and Schwinger, Phys. Rev. 73, 383, 1948), 0.85 at the box wall.
const END_CORRECTION := 0.61 + 0.85
const WALL_LOSS := 1.2e-5 # wave decay per metre = this * sqrt(Hz) / radius, smooth wall in room air
const WALL_LOSS_HZ := 300.0 # taken at one frequency, near the duct's main resonance
const CELLS := 32 # wave travel time through the duct, in internal steps: about 18 kHz

var _step := 0.0 # s
var _impedance := 0.0 # duct, Pa per m3/s
var _box_gain := 0.0
var _exit_loss := 0.0
var _mouth_k := 0.0
var _wall := 1.0
var _to_mouth := PackedFloat64Array() # pressure waves in the duct
var _to_box := PackedFloat64Array()
var _at := 0
var _pressure := 0.0 # box, gauge Pa
var _reflected := 0.0
var _flow := 0.0 # volume flow into the mouth, m3/s
var _last_flow := 0.0
var _demand := 0.0
var _ahead := 0.0 # s, how far the duct has been solved past the engine


func configure(spec: EngineSpec) -> void:
	var width := SIDE_CLEARANCE_M + (spec.cylinders - 1) * spec.bore_mm * 0.001 * EngineSpec.CYLINDER_PITCH_FACTOR
	var area := PI * DUCT_RADIUS_M * DUCT_RADIUS_M
	var density := Cylinder.P0 / (Cylinder.R * Cylinder.T0)
	var sound := sqrt(EngineAir.GAMMA * Cylinder.R * Cylinder.T0)
	var travel := (DUCT_LENGTH_M + END_CORRECTION * DUCT_RADIUS_M) / sound
	# The mouth reflects 1 - (ka)^2 / 2 of a wave (Levine and Schwinger), which is a one-pole low-pass at sound / radius. The filter
	# also delays the wave, so that delay comes off the duct's.
	_step = travel / CELLS
	for i in 8:
		_mouth_k = 1.0 - exp(-_step * sound / DUCT_RADIUS_M)
		_step = travel / (CELLS + 0.5 * (1.0 - _mouth_k) / _mouth_k)
	_impedance = density * sound / area
	_box_gain = _step * EngineAir.GAMMA * Cylinder.P0 / (width * HEIGHT_M * DEPTH_M)
	_exit_loss = 0.5 * density / (area * area) # one velocity head at the mouth
	_wall = exp(-WALL_LOSS * sqrt(WALL_LOSS_HZ) / DUCT_RADIUS_M * DUCT_LENGTH_M)
	_to_mouth.resize(CELLS)
	_to_mouth.fill(0.0)
	_to_box.resize(CELLS)
	_to_box.fill(0.0)


# demand: volume flow through the throttles over the last dt. Returns the volume flow into the duct's mouth.
func advance(demand: float, dt: float) -> float:
	var slope := (demand - _demand) / dt
	_ahead -= dt
	while _ahead < 0.0:
		_ahead += _step
		_solve(demand + slope * (_ahead - _step)) # one step late, so it is never a guess at the draw to come
	_demand = demand
	# the engine's time falls between the last two solved steps
	return lerpf(_flow, _last_flow, _ahead / _step)


func _solve(demand: float) -> void:
	var at_mouth := _to_mouth[_at] * _wall
	var at_box := _to_box[_at] * _wall
	_pressure = (_pressure + _box_gain * (2.0 * at_box / _impedance - demand)) / (1.0 + _box_gain / _impedance)
	_to_mouth[_at] = _pressure - at_box
	# At the mouth the pressure is what the entering or leaving air loses: 2 at_mouth + Z Q + loss Q |Q| = 0
	var into := -4.0 * at_mouth / (_impedance + sqrt(_impedance * _impedance + 8.0 * _exit_loss * absf(at_mouth)))
	_reflected += _mouth_k * (at_mouth + _impedance * into - _reflected)
	_to_box[_at] = _reflected
	_at = (_at + 1) % CELLS
	_last_flow = _flow
	_flow = (_reflected - at_mouth) / _impedance
