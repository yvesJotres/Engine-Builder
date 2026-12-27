extends SceneTree

# Regression: a button-only pad trigger (GameSir G8+ in Hair Trigger mode) used to be ramped AFTER the return spring,
# so the spring cancelled the ramp every frame and the throttle stuck at the first frame's value (~3 %).
const MainScript := preload("res://scripts/app/main.gd")

var _fails := 0


func _init() -> void:
	await process_frame
	var dt := 1.0 / 60.0

	# 30 frames = 0.5 s, well past the 0.3 s full-travel time.
	var v := 0.0
	for i in 30:
		v = MainScript.throttle_next(v, dt, false, false, 1.0, true, 0.0)
	check(v > 0.9, "a held digital pad trigger ramps to nearly full (%.2f)" % v)

	for i in 30:
		v = MainScript.throttle_next(v, dt, false, false, 0.0, false, 0.0)
	check(v == 0.0, "a released digital pad trigger springs back shut (%.2f)" % v)

	v = MainScript.throttle_next(0.0, dt, false, false, 0.5, false, 0.0)
	check(absf(v - 0.5) < 0.001, "an analog pad trigger writes its position directly (%.2f)" % v)

	v = 0.0
	for i in 30:
		v = MainScript.throttle_next(v, dt, true, false, 0.0, false, 0.0)
	check(v > 0.9, "the W key still ramps to nearly full (%.2f)" % v)

	v = MainScript.throttle_next(0.0, dt, false, false, 0.0, false, 0.4)
	check(absf(v - 0.4) < 0.001, "the touch lever still sets the opening directly (%.2f)" % v)

	# A held digital trigger and W together ramp once, not twice, and never overshoot.
	v = 0.0
	for i in 30:
		v = MainScript.throttle_next(v, dt, true, false, 1.0, true, 0.0)
	check(v <= 1.0 and v > 0.9, "digital pad + W together stay within 0..1 (%.2f)" % v)

	# A button-only clutch moves through its travel instead of snapping from 0 to 1.
	var clutch := 0.0
	for i in 12:
		clutch = MainScript.pad_clutch_next(clutch, dt, true)
	check(clutch > 0.2 and clutch < 0.8, "holding a digital clutch ramps through the travel (%.2f after 0.2 s)" % clutch)
	for i in 30:
		clutch = MainScript.pad_clutch_next(clutch, dt, true)
	check(clutch == 1.0, "the held digital clutch reaches fully pulled (%.2f)" % clutch)
	for i in 30:
		clutch = MainScript.pad_clutch_next(clutch, dt, false)
	check(clutch == 0.0, "releasing it eases the clutch back to engaged (%.2f)" % clutch)

	print("RESULT: " + ("PASS" if _fails == 0 else "FAIL (%d)" % _fails))
	quit(1 if _fails > 0 else 0)


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		_fails += 1
