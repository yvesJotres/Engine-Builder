extends SceneTree

# Air that comes in while the exhaust valve is still open is air, not leftover exhaust gas. On both solver paths:
#  - a scavenging pressure across the overlap leaves air in the cylinder at exhaust closing, and it is not booked as residual;
#  - without overlap everything left at exhaust closing is residual, however much air the last cycle took in.
# Run: godot --headless --path . -s res://tests/unit/engine/overlap_air_test.gd
var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL " + msg)


# The residual's share of the gas in the cylinder at exhaust closing, after two motored cycles at 6,000 rpm.
func _residual_share(overlap: float, pm: float, p_ex: float) -> float:
	var spec := EngineSpec.new()
	spec.intake_duration_deg = 240.0
	spec.exhaust_duration_deg = 240.0
	spec.intake_centre_deg = 360.0 - overlap * 0.5 + 120.0
	spec.exhaust_centre_deg = 360.0 + overlap * 0.5 - 120.0
	var c := Cylinder.new()
	c.setup(67.0, 42.5, 13.1)
	c.set_cams(spec)
	c.start_at(600.0)
	var tank := FuelTank.new()
	var share := 1.0
	while c.phi < 720.0 * 2.0 + 500.0:
		var closes := Cylinder._crossed(c.phi, c.phi + 1.0, c.exhaust_close)
		var before := c.mass
		c.advance(1.0, 1.0 / 36000.0, pm, Cylinder.T0, 700.0, false, tank, 1.0, false, false, p_ex, Cylinder.T0)
		if closes:
			share = c._residual_kg / before
	return share


func _init() -> void:
	await process_frame
	var shares := []
	for native in ([false, true] if Cylinder.native_available else [false]):
		Cylinder.use_native = native
		var blown := _residual_share(60.0, 1.2 * Cylinder.P0, 0.8 * Cylinder.P0)
		var pushed := _residual_share(60.0, 0.6 * Cylinder.P0, 1.2 * Cylinder.P0)
		var none := _residual_share(-10.0, 1.2 * Cylinder.P0, 0.8 * Cylinder.P0)
		print("residual share at exhaust closing: blown through %.3f, pushed back %.3f, no overlap %.3f (native %s)" % [blown, pushed, none, native])
		check(blown < 0.7, "air drawn in during overlap is not residual (%.3f, native %s)" % [blown, native])
		check(pushed > 0.95, "exhaust pushed back leaves no air (%.3f, native %s)" % [pushed, native])
		check(none > 0.99, "without overlap all of it is residual (%.3f, native %s)" % [none, native])
		shares.append([blown, pushed, none])
	if shares.size() == 2:
		for i in 3:
			check(absf(shares[0][i] - shares[1][i]) < 1.0e-6, "both paths agree on case %d (%.8f vs %.8f)" % [i, shares[0][i], shares[1][i]])
	print("overlap_air_test: ", "PASS" if fails == 0 else "FAIL")
	quit(0 if fails == 0 else 1)
