extends SceneTree

func _init() -> void:
	for cylinders in [1, 2, 4]:
		for header in ["stock", "4-1", "4-2-1"]:
			var spec := EngineSpec.new()
			spec.cylinders = cylinders
			spec.header = header
			var gas := ExhaustGas.new()
			gas.build(ExhaustLayout.build(spec))
			gas.record_audio = false
			for i in 100:
				gas.advance(0.001)
			for i in ExhaustLayout.build(spec).pipes.size():
				if absf(gas.station_pressure(i) - ExhaustGas.P0) > 10.0 or absf(gas.tail_volume_flow()) > 2.5e-5:
					push_error("collector rest drift: %d cylinders %s pipe %d pressure %.1f outflow %s" % [cylinders, header, i, gas.station_pressure(i), gas.tail_volume_flow()])
					quit(1)
					return
	print("collector_rest_test: PASS")
	quit(0)
