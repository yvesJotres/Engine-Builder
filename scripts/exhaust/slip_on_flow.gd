extends RefCounted

# Low-frequency, one-way acoustic model for an inserted silencer.
# Two compressible gas volumes exchange volume flow through the link pipe
# and the outlet. State is gauge pressure (Pa) and flow (m^3/s).
# The header delay lines upstream already carry the individual valve pulses.
const DT := 1.0 / ExhaustGas.AUDIO_RATE
const BULK_MODULUS := ExhaustGas.GAMMA * ExhaustGas.P0

var _collector_pressure := 0.0
var _core_pressure := 0.0
var _link_flow := 0.0
var _outlet_flow := 0.0
var _collector_stiffness: float
var _core_stiffness: float
var _link_mobility: float
var _outlet_mobility: float
var _link_decay: float
var _outlet_decay: float
var _exit_loss: float


func configure(layout: ExhaustLayout) -> bool:
	var volume := 0.0
	var link: ExhaustLayout.Pipe
	var tail: ExhaustLayout.Pipe
	for pipe in layout.pipes:
		match pipe.kind:
			"collector":
				volume += pipe.length_m() * pipe.area_m2()
			"catalyst":
				# Estimate the gas void fraction of the honeycomb.
				volume += 0.8 * pipe.length_m() * pipe.area_m2()
			"mid":
				link = pipe
			"tail":
				tail = pipe
	if link == null or tail == null or layout.insert_area_m2 <= 0.0:
		return false
	var link_area := link.area_m2()
	var link_length := link.length_m()
	var area := layout.insert_area_m2
	# Split link storage between its ends. Approximate the perforated core
	# by the outlet tube upstream of its insert, excluding the packing.
	var half_link := 0.5 * link_area * link_length
	var collector_volume := volume + half_link
	var core_volume := layout.sleeve_m * tail.area_m2() + half_link
	var radius := sqrt(area / PI)
	# Include estimated end corrections inside the can and at the free outlet.
	var length := layout.insert_length_m + (0.85 + 0.61) * radius
	if minf(collector_volume, core_volume) < 1e-5 or minf(link_length, length) < 0.01:
		return false
	# Acoustic compliance V/(gamma P) and inertance rho L/A.
	# Use the existing estimated gas temperatures for the two sections.
	var link_c := ExhaustIr.sound_speed("mid")
	var exit_c := ExhaustIr.sound_speed("tail")
	_collector_stiffness = DT * BULK_MODULUS / collector_volume
	_core_stiffness = DT * BULK_MODULUS / core_volume
	_link_mobility = DT * link_area * link_c * link_c / (BULK_MODULUS * link_length)
	_outlet_mobility = DT * area * exit_c * exit_c / (BULK_MODULUS * length)
	_link_decay = 2.0 * DT * link_c * link.loss
	_outlet_decay = 2.0 * DT * exit_c * tail.loss
	_exit_loss = DT / (2.0 * length * area)
	# Bound dt^2 times the highest eigenvalue of the coupled oscillators.
	return _link_mobility * (_collector_stiffness + _core_stiffness) + _outlet_mobility * _core_stiffness < 4.0


func advance(inflow: float) -> float:
	# Stagger the volume and momentum updates. Evaluate passive losses
	# implicitly, including the outlet's dynamic head rho*v*abs(v)/2.
	_collector_pressure += _collector_stiffness * (inflow - _link_flow)
	_core_pressure += _core_stiffness * (_link_flow - _outlet_flow)
	_link_flow = (_link_flow + _link_mobility * (_collector_pressure - _core_pressure)) / (1.0 + _link_decay)
	_outlet_flow = (_outlet_flow + _outlet_mobility * _core_pressure) / (1.0 + _outlet_decay + _exit_loss * absf(_outlet_flow))
	return _outlet_flow
