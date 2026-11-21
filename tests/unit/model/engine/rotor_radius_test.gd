extends SceneTree

# The drawn rotor and the inertia disc are separate: flywheel_draw_diameter_mm sets what is drawn, flywheel_radius_mm and flywheel_kg set the inertia.
#  1. With no drawn diameter, the rotor is drawn at the inertia radius, as before.
#  2. With one, the drawn radius is half of it and the rotating inertia does not move.
#  3. The CBR250RR presets carry a drawn diameter under the 206 mm inertia disc, with their inertia unchanged.
# Run: godot --headless --path . -s res://tests/unit/model/engine/rotor_radius_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	var spec := EngineSpec.new()
	spec.flywheel_radius_mm = 103.2
	spec.flywheel_kg = 3.6
	check(is_equal_approx(spec.rotor_radius_m(), 0.1032), "no drawn diameter: the rotor is the inertia disc")
	var inertia := spec.rotating_inertia()
	spec.flywheel_draw_diameter_mm = 125.0
	check(is_equal_approx(spec.rotor_radius_m(), 0.0625), "a drawn diameter of 125 mm gives a 62.5 mm radius")
	check(is_equal_approx(spec.flywheel_radius_m(), 0.1032), "the inertia radius is untouched")
	check(is_equal_approx(spec.rotating_inertia(), inertia), "rotating inertia does not read the drawn diameter")
	for id in ["honda_cbr250rr", "honda_cbr250rr_2020", "honda_cbr250rr_sp_qs"]:
		var s := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			s.set(key, Presets.PRESETS[id][key])
		check(s.flywheel_draw_diameter_mm > 0.0 and s.flywheel_draw_diameter_mm < 2.0 * s.flywheel_radius_mm, "%s draws a rotor smaller than its inertia disc" % id)
		check(is_equal_approx(s.flywheel_radius_mm, 103.2) and is_equal_approx(s.flywheel_kg, 3.6), "%s keeps its inertia figures" % id)
	print("PASS rotor_radius_test" if _fails == 0 else "FAIL rotor_radius_test %d" % _fails)
	quit(1 if _fails > 0 else 0)
