extends SceneTree

# The 1D intake runner in the live cylinder: the script and native paths agree, it conserves the manifold's mass through an individual
# throttle's own volume, and an older library keeps the lumped model.
# Run: godot --headless --path . -s tests/unit/engine/intake_runner_native_test.gd

const Cylinder := preload("res://scripts/engine/cylinder.gd")
const PA := 101325.0

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


# Runs one cylinder at a held speed and returns [work J, kg drawn, kg through the throttle, J of the node's air change].
func run(spec, native: bool, rpm: float, plate: float = 1.0e-3, bypass: float = 0.0) -> Array:
	Cylinder.use_native = native
	var c := Cylinder.new()
	c.setup(spec.bore_mm, spec.stroke_mm, spec.compression_ratio, spec.reciprocating_kg(), spec.rod_over_crank_radius())
	c.set_cams(spec)
	c.start_at(0.0)
	var tank := FuelTank.new()
	tank.mass_kg = 5.0
	var dt := 1.0 / 6000.0
	var dphi := rpm * 6.0 * dt
	var work := 0.0
	var drawn := 0.0
	var through := 0.0
	var lowest := PA
	for i in int(720.0 * 8.0 / dphi):
		c.node_supply = PA
		c.node_plate_area = plate
		c.node_bypass_area = bypass
		var r: Vector2 = c.advance(dphi, dt, PA, 300.0, 700.0, true, tank, 0.9, true, false, PA, 900.0)
		work += r.x * deg_to_rad(dphi)
		drawn += r.y
		through += c.node_plate_mass + c.node_bypass_mass
		lowest = minf(lowest, c.node_p) if c.node_volume > 0.0 else lowest
	return [work, drawn, through, c.node_p, c.node_volume, lowest]


func _init() -> void:
	Cylinder.use_runner_1d = true
	var spec = DynoRunner.spec_for("kawasaki_h2r")
	for itb in [false, true]:
		spec.individual_throttles = itb
		var a := run(spec, false, 12000.0)
		var label := "individual throttles" if itb else "shared manifold"
		check(a[1] > 0.0 and a[0] > 0.0, "%s: the cylinder draws air and does work, %s" % [label, a])
		if itb:
			var stored: float = (a[3] - PA) * a[4] / (287.0 * 300.0)
			check(absf(a[2] - a[1] - stored) < 0.01 * a[1], "%s: throttle flow %.6f = runner draw %.6f + node change %.6f" % [label, a[2], a[1], stored])
		if Cylinder.native_available:
			var b := run(spec, true, 12000.0)
			check(absf(a[1] - b[1]) < 1e-6 * absf(a[1]) and absf(a[0] - b[0]) < 1e-5 * absf(a[0]),
				"%s: native and script agree, work %.6f/%.6f drawn %.9f/%.9f" % [label, a[0], b[0], a[1], b[1]])
		print("%s: work %.1f J, drawn %.4f g" % [label, a[0], a[1] * 1000.0])
	# cranking on a shut throttle: the 79 cm3 throttle volume is smaller than the runner it feeds and must not be drained below vacuum
	spec.individual_throttles = true
	for native in ([false, true] if Cylinder.native_available else [false]):
		var k := run(spec, native, 450.0, 0.0, 1.0e-5)
		check(is_finite(k[0]) and is_finite(k[1]) and k[5] > 0.0, "cranking (native %s): the throttle volume stays above zero, lowest %.0f Pa, work %s" % [native, k[5], k[0]])
	Cylinder.use_native = true
	Cylinder.use_runner_1d = false
	check(Cylinder.runner_cells_of(0.2) == 0, "switched off, the runner is lumped")
	Cylinder.use_runner_1d = true
	check(Cylinder.runner_cells_of(0.2) == 10, "20 mm cells")
	# a preset without a measured runner bore keeps the lumped runner: the 29 mm placeholder would choke a big cylinder in a 1D pipe
	for case in [["honda_cbr150r", false], ["harley_sportster_883", true], ["kawasaki_h2r", true]]:
		var s = DynoRunner.spec_for(case[0])
		var c := Cylinder.new()
		c.setup(s.bore_mm, s.stroke_mm, s.compression_ratio, s.reciprocating_kg(), s.rod_over_crank_radius())
		c.set_cams(s)
		check((c.runner_cells > 0) == (case[1] and Cylinder.native_available), "%s: %d runner cells" % [case[0], c.runner_cells])

	print("PASS intake_runner_native_test" if _fails == 0 else "FAIL intake_runner_native_test %d" % _fails)
	quit(1 if _fails > 0 else 0)
