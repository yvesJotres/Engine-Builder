extends SceneTree

# Ring-down of one straight exhaust pipe (valve end closed, tail open) in the GDScript ExhaustGas, loss 0: a short blowdown pulse, then the
# pressure at the valve end is followed. Prints the ring frequency, the quarter-wave a/(4L) it should have, and the cycles for the amplitude to fall to 1/e.
# The cell size is ExhaustGas.CELL_M; change it and run again to see the resolution dependence.
# Run: godot --headless --path . -s tools/diagnostics/exhaust_ringdown.gd -- 1.3


func _init() -> void:
	var length := float(OS.get_cmdline_user_args()[0])
	var layout := ExhaustLayout.new()
	var pipe := ExhaustLayout.Pipe.new()
	var radius := 0.016 * ExhaustLayout.M
	pipe.pts = PackedVector3Array([Vector3.ZERO, Vector3(length * ExhaustLayout.M, 0.0, 0.0)])
	pipe.radii = PackedFloat32Array([radius, radius])
	pipe.cyl = 0
	pipe.loss = 0.0
	layout.pipes.append(pipe)
	var gas := ExhaustGas.new()
	gas.build(layout)
	gas.record_audio = false
	var step := 2.0e-5
	var cp_t := 1.3 * 287.0 / 0.3 * 600.0 # enthalpy per kg of gas at 600 K
	var series: Array[float] = []
	var t := 0.0
	while t < 0.12:
		if t < 3.0e-4:
			gas.apply_valve(0, 0.03, 0.03 * cp_t)
		else:
			gas.apply_valve(0, 0.0, 0.0)
		gas.advance(step)
		series.append(gas.port_pressure(0) - 101325.0)
		t += step
	# the pulse ends at 0.3 ms: follow the ring after 2 ms
	var start := int(0.002 / step)
	var ups: Array[float] = []
	var prev := series[start]
	for i in range(start + 1, series.size()):
		if prev < 0.0 and series[i] >= 0.0:
			ups.append(float(i) * step)
		prev = series[i]
	var a := sqrt(1.3 * 287.0 * 300.0)
	var expect := a / (4.0 * length)
	var f := 0.0
	if ups.size() >= 3:
		f = float(ups.size() - 1) / (ups[ups.size() - 1] - ups[0])
	# amplitude per cycle: the largest excursion in each period
	var amps: Array[float] = []
	if f > 0.0:
		var per := int(1.0 / f / step)
		var i := start
		while i + per < series.size():
			var m := 0.0
			for j in range(i, i + per):
				m = maxf(m, absf(series[j]))
			amps.append(m)
			i += per
	var cycles_e := -1.0
	if amps.size() > 1:
		for k in amps.size():
			if amps[k] < amps[0] / exp(1.0):
				cycles_e = float(k)
				break
	print("cells %.2f m (%d per pipe)  ring %.1f Hz  quarter-wave %.1f Hz  cycles to 1/e %s  amps %s" % [ExhaustGas.CELL_M, maxi(1, roundi(length / ExhaustGas.CELL_M)), f, expect, str(cycles_e), str(amps.slice(0, 6))])
	quit(0)
