extends RefCounted

# Small-signal airbox acoustics. The drawn cavity stores compressible air,
# and the snorkel is an inertive open duct. It is driven by the air actually
# drawn through the throttle and idle bypass. This is a one-way audio model.
# Dimensions follow the generic four-cylinder drawing and remain estimates.
const HEIGHT_M := 0.080
const DEPTH_M := 0.090
const SIDE_CLEARANCE_M := 0.090
const SNORKEL_RUN_M := 0.030
const SNORKEL_RADIUS_M := 0.012

var _pressure := 0.0 # gauge Pa
var _flow := 0.0 # volume flow into the box, m³/s
var _bulk_per_volume: float
var _mobility: float
var _exit_loss: float


func configure(spec: EngineSpec) -> void:
	var width := SIDE_CLEARANCE_M + (spec.cylinders - 1) * spec.bore_mm * 0.001 * EngineSpec.CYLINDER_PITCH_FACTOR
	var area := PI * SNORKEL_RADIUS_M * SNORKEL_RADIUS_M
	var length := sqrt(2.0) * SNORKEL_RUN_M + (0.61 + 0.85) * SNORKEL_RADIUS_M
	var density := Cylinder.P0 / (Cylinder.R * Cylinder.T0)
	_bulk_per_volume = EngineAir.GAMMA * Cylinder.P0 / (width * HEIGHT_M * DEPTH_M)
	_mobility = area / (density * length)
	_exit_loss = 1.0 / (2.0 * area * length)


func advance(demand: float, dt: float) -> float:
	_pressure += dt * _bulk_per_volume * (_flow - demand)
	var predicted := _flow - dt * _mobility * _pressure
	# Solve the signed quadratic velocity-head loss implicitly so that it
	# always dissipates energy, including when the snorkel flow reverses.
	_flow = 2.0 * predicted / (1.0 + sqrt(1.0 + 4.0 * dt * _exit_loss * absf(predicted)))
	return _flow
