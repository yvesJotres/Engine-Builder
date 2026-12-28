extends SceneTree
# The gas flow follows valves_per_cylinder: one valve a side opens its own area, not a pair's, and four valves change nothing.
# Run: godot --headless --path . -s res://tests/unit/engine/valve_count_test.gd

var _fails := 0


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		_fails += 1


func _cylinder(spec: EngineSpec) -> Cylinder:
	var c := Cylinder.new()
	c.setup(spec.bore_mm, spec.stroke_mm, spec.compression_ratio, 0.4)
	c.set_cams(spec)
	return c


# Worst difference, mm2 per valve, between the area the cylinder opens and n real valves of the spec's size.
func _worst_mm2(spec: EngineSpec, intake: bool, n: int) -> float:
	var c := _cylinder(spec)
	var d := (spec.intake_valve_mm if intake else spec.exhaust_valve_mm) * 0.001
	var worst := 0.0
	for i in 1440:
		var phase := i * 0.5
		var real := n * minf(PI * d * Cylinder.valve_lift(spec, intake, phase), 0.25 * PI * d * d)
		worst = maxf(worst, absf((c._intake_area(phase) if intake else c.exhaust_valve_area(phase)) - real))
	return worst * 1e6 / n # the sampled lobe is within a few microns of lift


func _init() -> void:
	await process_frame
	var spec := DynoRunner.spec_for("harley_sportster_883")
	check(spec.valves_per_cylinder == 2 and spec.intake_valve_mm == 40.2 and spec.exhaust_valve_mm == 34.2, "the Sportster has one 40.2 and one 34.2 mm valve")
	for intake in [true, false]:
		check(_worst_mm2(spec, intake, 1) < 0.5, "one valve a side opens its own area (intake %s, worst %.3f mm2)" % [intake, _worst_mm2(spec, intake, 1)])
	var c := _cylinder(spec)
	check(is_equal_approx(c.intake_lift / c.intake_valve_d, spec.intake_lift_mm / spec.intake_valve_mm), "lift over diameter, which sets the flow coefficient, is the real valve's")
	spec.valves_per_cylinder = 5
	check(_worst_mm2(spec, true, 3) < 0.5 and _worst_mm2(spec, false, 2) < 0.5, "five valves flow as three intake and two exhaust")
	spec.valves_per_cylinder = 4
	c = _cylinder(spec)
	check(c.intake_lift == spec.intake_lift_mm * 0.001 and c.intake_valve_d == spec.intake_valve_mm * 0.001 and c._intake_profile == spec.intake_lobe_profile, "four valves leave the spec's values alone")

	# the game loads the bike through its panel, not straight from the file
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main._on_volume_changed(0.0)
	for id: String in ["harley_sportster_883", "yamaha_yzf_r1m"]:
		main._panel._on_preset_selected(main._panel._preset_ids.find(id))
		main._panel.apply_to(main.spec)
		var direct := DynoRunner.spec_for(id)
		check(main.spec.valves_per_cylinder == direct.valves_per_cylinder and is_equal_approx(main.spec.intake_valve_mm, direct.intake_valve_mm)
				and is_equal_approx(main.spec.exhaust_valve_mm, direct.exhaust_valve_mm), "%s reaches the game with %d valves, %.1f and %.1f mm" % [id, main.spec.valves_per_cylinder, main.spec.intake_valve_mm, main.spec.exhaust_valve_mm])
	print("RESULT %d failures" % _fails)
	quit(1 if _fails else 0)
