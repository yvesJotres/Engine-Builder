extends SceneTree

# A charge diluted by burnt gas burns slower (SAE 780232 scaling of the laminar flame speed), on both solver paths, and
# burnt gas that overlap pushed into the port and that came back before the exhaust valve shut is counted once.
# Run: godot --headless --path . -s res://tests/unit/engine/slow_burn_test.gd
var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL " + msg)


# One closed cycle at 1,500 rpm from just before intake closing, with this share of the trapped gas already burnt.
func _cycle(residual: float, pa: float) -> Cylinder:
	var c := Cylinder.new()
	c.setup(62.0, 41.3, 11.5)
	c.ccv_gain = 0.0
	c.start_at(Cylinder.INTAKE_CLOSE - 1.0)
	c.pressure = pa
	c.mass *= pa / Cylinder.P0
	c._u *= pa / Cylinder.P0
	c._residual_kg = residual * c.mass
	var tank := FuelTank.new()
	for i in 720:
		c.advance(1.0, 1.0 / 9000.0, pa, Cylinder.T0, 700.0, true, tank, 1.0)
	return c


# The burnt share the engine books when 1 mg left through the intake in overlap and `out` mg of it is still in the port at exhaust closing.
func _booked(out: float) -> float:
	var c := Cylinder.new()
	c.setup(62.0, 41.3, 11.5)
	c.start_at(c.exhaust_close - 0.5)
	c._overlap_out = 1.0e-6
	c._back_kg = out * 1.0e-6
	c.advance(1.0, 1.0 / 9000.0, c.pressure, c.temp, 700.0, false, FuelTank.new(), 1.0)
	return c._overlap_out * 1.0e6


func _init() -> void:
	await process_frame
	var wot := Cylinder.burn_scale(Cylinder.BURN_REF_T, Cylinder.BURN_REF_P, 1.0, Cylinder.BURN_REF_RESIDUAL)
	check(absf(wot - 1.0) < 1.0e-9, "a wide-open charge keeps the wide-open burn (%.6f)" % wot)
	# by hand: (0.916 / 0.37)^(2/3) for the dilution alone
	var diluted := Cylinder.burn_scale(Cylinder.BURN_REF_T, Cylinder.BURN_REF_P, 1.0, 0.3)
	check(absf(diluted - pow(0.916 / 0.37, 2.0 / 3.0)) < 1.0e-6, "30 %% burnt gas stretches the burn %.3f times" % diluted)
	for native in ([false, true] if Cylinder.native_available else [false]):
		Cylinder.use_native = native
		var clean := _cycle(0.04, 40000.0)
		var dirty := _cycle(0.33, 40000.0)
		check(clean._burn_scale > 1.0 and dirty._burn_scale > 1.5 * clean._burn_scale, "more burnt gas, longer burn (%.2f vs %.2f, native %s)" % [dirty._burn_scale, clean._burn_scale, native])
		check(dirty.last_burn_10_90 > 1.4 * clean.last_burn_10_90, "and the cylinder really burns longer, 10 to 90 %% (%.1f vs %.1f deg, native %s)" % [dirty.last_burn_10_90, clean.last_burn_10_90, native])
		check(absf(_booked(0.25) - 0.25) < 0.05, "gas back before exhaust closing is not booked again (%.3f mg, native %s)" % [_booked(0.25), native])
	print("slow_burn_test: ", "PASS" if fails == 0 else "FAIL")
	quit(0 if fails == 0 else 1)
