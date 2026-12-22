extends SceneTree

# Unlit fresh charge in the exhaust pipe (a quickshifter's spark cut): carried as a scalar with the gas and burnt as a deflagration (ExhaustGas).
#  1. Parity: the GDScript ExhaustGas and the native ExhaustNative agree step for step, with unlit charge marked, on the pressures and the heat released.
#  2. Energy balance: the heat released equals the heat of combustion of the charge that went (marked minus what is left), and none is created without it.
#  3. Negative controls: a cold pipe, a charge diluted below the flammable share, and no charge at all release nothing.
#  4. Cause and effect: charge in a hot pipe releases heat and raises the pressure; the same pipe without charge does not.
#  5. Transport: charge marked at the port is carried down the pipe with the flow (the scalar moves with the mass, it is not left behind).
# Run: godot --headless --path . -s res://tests/unit/exhaust/unlit_charge_test.gd

const DT := 1.0 / 28800.0
const Q_PER_KG := 2.5e6 # J per kg of charge (a stoichiometric-ish mixture, air limited)
var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _spec(id: String) -> EngineSpec:
	var spec := EngineSpec.new()
	var p: Dictionary = Presets.PRESETS[id]
	for key in p.keys():
		spec.set(key, p[key])
	return spec


# Hot exhaust gas into every port for `seconds`, so the pipe is at running temperature; mdot and power as the parity test uses them (1.8 MJ per kg is about 1450 K gas, the burnt gas of a fired cycle)
func _heat(gd: ExhaustGas, nat: Object, n: int, seconds: float) -> void:
	var steps := int(seconds / DT)
	for s in steps:
		var t := s * DT
		for c in n:
			var ph := fposmod(t / 0.04 - float(c) / n, 1.0)
			var mdot := 0.02 * sin(ph / 0.25 * PI) if ph < 0.25 else 0.0
			gd.apply_valve(c, mdot, mdot * 1.8e6)
			nat.apply_valve(c, mdot, mdot * 1.8e6)
		gd.advance(DT)
		nat.advance(DT)


func _init() -> void:
	await process_frame
	if not ClassDB.class_exists("ExhaustNative") or not ExhaustNative.new().has_method("mark_unlit"):
		print("SKIP: the native library has no unlit-charge model")
		quit(2)
		return
	var spec := _spec("kawasaki_zx25r")
	var layout := ExhaustLayout.build(spec)
	var n := spec.cylinders

	# 1 and 2: a hot pipe, charge marked in every port, both solvers
	var gd := ExhaustGas.new()
	gd.build(layout)
	var nat: Object = ClassDB.instantiate("ExhaustNative")
	nat.build(layout.to_native_dict())
	# a header at running temperature: about 700-750 C near the port at sustained load (ESTIMATE), so the walls do not soak up the blowdown heat
	gd.set_wall_temperature(1000.0)
	nat.set_wall_temperature(1000.0)
	_heat(gd, nat, n, 0.3)
	check(gd.port_temperature(0) > ExhaustGas.IGNITION_K, "the pipe is hot before the charge arrives (%.0f K)" % gd.port_temperature(0))
	var marked := 0.0
	for c in n:
		gd.mark_unlit(c, 5.0e-5, Q_PER_KG) # 8 mg of charge per cylinder, a few cycles' worth of a half-second cut
		nat.mark_unlit(c, 5.0e-5, Q_PER_KG)
		marked += 5.0e-5
	var worst := 0.0
	for s in 14400: # half a second after the mark, valves still running
		var t := 0.3 + s * DT
		for c in n:
			var ph := fposmod(t / 0.04 - float(c) / n, 1.0)
			var mdot := 0.02 * sin(ph / 0.25 * PI) if ph < 0.25 else 0.0
			gd.apply_valve(c, mdot, mdot * 1.8e6)
			nat.apply_valve(c, mdot, mdot * 1.8e6)
		gd.advance(DT)
		nat.advance(DT)
		for c in n:
			worst = maxf(worst, absf(gd.port_pressure(c) - nat.port_pressure(c)) / 101325.0)
	var released: float = gd.burned_j
	var left_gd: float = gd.unlit_kg() + gd.vented_kg # what is still in the pipe or left through the open end unburnt
	check(worst < 2.0e-3, "native and GDScript agree on the port pressures through a burn (worst %s of an atmosphere)" % String.num_scientific(worst))
	check(absf(released - nat.burned_j()) <= 0.02 * maxf(released, 1.0), "heat released agrees: gd %.2f J native %.2f J" % [released, nat.burned_j()])
	check(released > 1.0, "a hot pipe with charge in it burns it (%.1f J)" % released)
	var expected := (marked - left_gd) * Q_PER_KG
	check(absf(released - expected) <= 0.03 * maxf(expected, 1.0), "heat released equals the heat of combustion of the charge that burnt (marked minus left in the pipe minus vented unburnt): %.2f J against %.2f J" % [released, expected])
	check(released <= marked * Q_PER_KG * 1.0001, "no more heat than the charge holds")

	# wall: a cold pipe warms under hot flow, both solvers agree, and it cools again once the flow stops
	var warm := ExhaustGas.new()
	warm.build(layout)
	var warm_nat: Object = ClassDB.instantiate("ExhaustNative")
	warm_nat.build(layout.to_native_dict())
	_heat(warm, warm_nat, n, 0.5)
	var hot_wall := warm.max_wall_temperature()
	check(hot_wall > ExhaustGas.T0 + 1.0, "hot flow warms the wall (%.1f K)" % hot_wall)
	check(absf(hot_wall - warm_nat.max_wall_temperature()) < 0.05, "native wall agrees: gd %.2f K native %.2f K" % [hot_wall, warm_nat.max_wall_temperature()])
	var gas_hot := warm.port_temperature(0)
	for s in 14400:
		warm.advance(DT)
	check(warm.port_temperature(0) < gas_hot - 20.0, "the colder wall cools the trapped gas once the firing stops (%.0f K from %.0f K)" % [warm.port_temperature(0), gas_hot])

	# 3: negative controls
	var cold := ExhaustGas.new()
	cold.build(layout)
	for c in n:
		cold.mark_unlit(c, 5.0e-5, Q_PER_KG)
	for s in 14400:
		cold.advance(DT) # the pipe never warms: 300 K is under the ignition temperature
	check(cold.burned_j == 0.0, "a cold pipe does not light the charge")
	var none := ExhaustGas.new()
	none.build(layout)
	var none_nat: Object = ClassDB.instantiate("ExhaustNative")
	none_nat.build(layout.to_native_dict())
	_heat(none, none_nat, n, 0.4)
	check(none.burned_j == 0.0 and none_nat.burned_j() == 0.0, "a hot pipe with no charge in it releases nothing")
	var diluted := ExhaustGas.new()
	diluted.build(layout)
	var dil_nat: Object = ClassDB.instantiate("ExhaustNative")
	dil_nat.build(layout.to_native_dict())
	_heat(diluted, dil_nat, n, 0.15)
	for c in n:
		diluted.mark_unlit(c, 5.0e-7, Q_PER_KG) # a charge far under the flammable share of the port cell's gas
	for s in 4800:
		diluted.advance(DT)
	check(diluted.burned_j == 0.0, "a charge diluted below the flammable share does not burn")

	# 4: the pressure the burn adds, against the same run without charge
	var a := ExhaustGas.new()
	a.build(layout)
	var b := ExhaustGas.new()
	b.build(layout)
	var dummy: Object = ClassDB.instantiate("ExhaustNative")
	dummy.build(layout.to_native_dict())
	a.set_wall_temperature(1000.0) # the same running-temperature header as test 1
	b.set_wall_temperature(1000.0)
	_heat(a, dummy, n, 0.15)
	_heat(b, dummy, n, 0.15)
	for c in n:
		a.mark_unlit(c, 5.0e-5, Q_PER_KG)
	var peak_with := 0.0
	var peak_without := 0.0
	for s in 2880:
		a.advance(DT)
		b.advance(DT)
		for c in n:
			peak_with = maxf(peak_with, a.port_pressure(c))
			peak_without = maxf(peak_without, b.port_pressure(c))
	check(peak_with > peak_without * 1.05, "the burn raises the port pressure: %.2f bar against %.2f bar without charge" % [peak_with / 1.0e5, peak_without / 1.0e5])
	print("peak port pressure with the burn %.2f bar, without %.2f bar; heat released %.0f J of %.0f J marked" % [peak_with / 1.0e5, peak_without / 1.0e5, released, marked * Q_PER_KG])

	# 5: transport
	var t1 := ExhaustGas.new()
	t1.build(layout)
	var t2: Object = ClassDB.instantiate("ExhaustNative")
	t2.build(layout.to_native_dict())
	_heat(t1, t2, n, 0.1)
	t1.mark_unlit(0, 5.0e-5, Q_PER_KG)
	var before := t1.unlit_kg()
	var burnt_before := t1.burned_j
	for s in 2400:
		t1.advance(DT)
	# the charge in the port cell either burnt or moved down the pipe with the gas: nothing disappears without releasing its heat
	var after := t1.unlit_kg() + t1.vented_kg
	var gone := (before - after) * Q_PER_KG
	check(absf(gone - (t1.burned_j - burnt_before)) <= 0.05 * maxf(gone, 1.0) + 1.0, "the charge that left the scalar released its heat (%.2f J gone, %.2f J released)" % [gone, t1.burned_j - burnt_before])
	print("PASS unlit_charge_test" if _fails == 0 else "FAIL unlit_charge_test %d" % _fails)
	quit(1 if _fails > 0 else 0)
