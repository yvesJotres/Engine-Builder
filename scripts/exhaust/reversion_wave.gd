extends RefCounted

# The first rarefaction from a reversing valve. In one-way mode a valve
# draws gas back from a port at P0,T0. The native gas grid carries the
# bulk flow and reflections but spreads a short suction pulse over many
# cells. Restore only the difference between the arriving pulse and its
# estimated grid spread. No DC flow, extra combustion or pressure feedback.
const SPECIFIC_VOLUME := ExhaustGas.R * ExhaustGas.T0 / ExhaustGas.P0
const SAMPLE_S := 1.0 / ExhaustGas.AUDIO_RATE
var _gain := 0.0
var _travel := 0.0
var _variance := 0.0
var _history := PackedFloat32Array()
var _kernel := PackedFloat32Array()
var _head := 0
var _last := 0.0
var _left := 0.0
var _dt := 0.0
var _stride := 1
var _step := 0
var _sum := 0.0
var _next := 0.0
var _samples := PackedFloat32Array()


# Plane wave in a tree of ducts. Y = A/(rho*c) = A*c/(gamma*p).
# At a junction the transmitted volume wave is 2 Y_out / sum(Y).
# Use the mean transit and transmission of the branches for the summed
# valve sink. End reflections and repeated transits stay on the gas grid.
func configure(layout: ExhaustLayout, count: int, dt: float) -> bool:
	if layout == null or layout.pipes.is_empty() or count < 1 or dt <= 0.0:
		return false
	var admittance := PackedFloat64Array()
	var paths: Array[Vector4] = [] # transmission, transit, time variance, ports
	for pipe in layout.pipes:
		var length := pipe.length_m()
		# Reversing one-way flow uses the cool reservoir seen at the
		# valve, rather than the loaded, forward-flow EGT estimate.
		var speed := ExhaustGas.ambient_sound_speed()
		var y := pipe.area_m2() * speed
		if length <= 0.0 or y <= 0.0:
			return false
		var path := Vector4.ZERO
		var total := y
		if pipe.kind == "primary":
			path = Vector4(1.0, 0.0, 0.0, 1.0)
		else:
			for feeder in pipe.feeders:
				if feeder < 0 or feeder >= paths.size():
					return false
				path += paths[feeder]
				total += admittance[feeder]
			path.x *= 2.0 * y / total
		path.x *= exp(-length * maxf(pipe.loss, 0.0))
		# Keep the correction in phase with the numerical path. The
		# grid allocates at least one cell even to a short fitting.
		var grid := maxf(length, 0.001)
		path.y += path.w * grid / speed
		# The gas solver injects at the first cell and reads the last
		# cell's average instead of the face velocity. Each uniform
		# aperture dx/c has variance (dx/c)^2/12. Only undo these two
		# projections. Retain all damping in the intervening ducts.
		if pipe.kind == "primary" or pipe.kind == "tail":
			var cells := ExhaustGas.cell_count(grid)
			var transit := grid / (cells * speed)
			path.y -= path.w * transit * 0.5 # cell centre at each end
			path.z += path.w * transit * transit / 12.0
		paths.append(path)
		admittance.append(y)
	var tail := paths[-1]
	if layout.pipes[-1].kind != "tail" or tail.w != count or tail.y > count * 0.1:
		return false
	_gain = tail.x / count
	_travel = tail.y / count
	_variance = tail.z / count
	_setup(dt)
	return true


func _setup(gas_dt: float) -> void:
	_dt = gas_dt
	# Bound convolution work above the 7200 Hz physics setting. A step
	# average preserves the gas volume and the 44.1 kHz clock stays live.
	_stride = maxi(1, ceili(1.0 / (7200.0 * gas_dt)))
	_step = 0
	_sum = 0.0
	_next = 0.0
	var dt := gas_dt * _stride
	# Keep the period-two valve solver chatter out of the arriving wave.
	# The same sample aperture on both paths gives zero steady correction.
	var aperture := 0.5 * maxf(dt, 1.0 / 4800.0) ** 2
	var spread := aperture + _variance
	var delay := _travel / dt
	var radius := mini(floori(delay), ceili(3.0 * sqrt(spread) / dt))
	_kernel.resize(2 * radius + 1)
	_history.resize(roundi(delay) + radius + 1)
	_history.fill(0.0)
	_head = 0
	_last = 0.0
	_kernel.fill(0.0)
	for variance: float in [aperture, spread]:
		var sum := 0.0
		for i in _kernel.size():
			var t := (i - radius) * dt
			sum += exp(-0.5 * t * t / variance)
		var scale := _gain / sum if variance == aperture else -_gain / sum
		for i in _kernel.size():
			var t := (i - radius) * dt
			_kernel[i] += scale * exp(-0.5 * t * t / variance)


func _filter(flow: float) -> float:
	_history[_head] = flow
	_head = (_head + 1) % _history.size()
	var read := _head
	var wave := 0.0
	for i in _kernel.size():
		wave += _history[read] * _kernel[i]
		read += 1
		if read == _history.size():
			read = 0
	return wave


func advance(reverse_kg_s: float, dt: float) -> void:
	if _dt != dt:
		_setup(dt)
	_sum += minf(0.0, reverse_kg_s)
	_step += 1
	if _step == _stride:
		_last = _next
		_next = _filter(_sum * SPECIFIC_VOLUME / _stride)
		_sum = 0.0
		_step = 0
	while _left < dt:
		_samples.append(lerpf(_last, _next, (_step + _left / dt) / _stride))
		_left += SAMPLE_S
	_left -= dt


func add_to(tail: PackedFloat32Array) -> void:
	for i in mini(tail.size(), _samples.size()):
		tail[i] += _samples[i]
	_samples = PackedFloat32Array()
