extends SceneTree

# The Aalampour flat-plane V8 preset: its published geometry reaches the spec, and its firing angles are one 90-degree
# step apart with each shared-pin pair 90 degrees apart, so FiringOrders.for_spec leaves them as written.
# Run: godot --headless -s tests/unit/engine/flatplane_v8_preset_test.gd (exit code 1 on failure)

const ID := "aalampour_flatplane_v8"

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	var spec := DynoRunner.spec_for(ID)
	check(spec != null, "preset %s did not load" % ID)
	if spec != null:
		check(spec.cylinders == 8, "cylinders")
		check(absf(spec.bore_mm - 96.0) < 0.001 and absf(spec.stroke_mm - 86.0) < 0.001, "bore x stroke 96 x 86")
		check(absf(spec.rod_ratio - 1.651) < 0.001, "rod_ratio is rod/stroke 1.651")
		check(spec.layout == "V" and absf(spec.bank_angle - 90.0) < 0.001, "90 degree V")
		check(spec.shared_v_crankpins, "flat-plane crank shares pins across banks")
		check(absf(spec.compression_ratio - 12.5) < 0.001, "compression target 12.5")
		check(spec.intake_valve_mm == 36.0 and spec.exhaust_valve_mm == 30.0, "valve sizes 36/30")
		check(spec.valves_per_cylinder == 4, "4 valves per cylinder")

		var fire: Array[float] = FiringOrders.for_spec(spec)
		check(fire.size() == 8, "eight firing angles")
		var slots := {}
		for a in fire:
			slots[int(roundf(a))] = true
		var expected := [0, 90, 180, 270, 360, 450, 540, 630]
		for s in expected:
			check(slots.has(s), "firing slot %d used" % s)
		for i in range(0, 8, 2):
			var gap := fposmod(fire[i + 1] - (fire[i] - 90.0), 360.0)
			check(gap < 0.001 or gap > 359.999, "shared pair %d/%d is 90 degrees apart" % [i, i + 1])

	print("flatplane_v8 preset test: %s" % ("PASS" if _fails == 0 else "%d FAIL" % _fails))
	quit(1 if _fails > 0 else 0)
