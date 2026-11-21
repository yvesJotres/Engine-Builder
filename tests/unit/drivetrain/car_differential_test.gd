extends SceneTree

# CarDifferential: straight-bevel pairs whose pitch-cone half angles add up to 90 degrees, the ring ratio following the final drive, and
# open-differential kinematics (carrier = mean of the wheels, spider = half the difference times the side/spider tooth ratio).
# Run: godot --headless --path . -s res://tests/unit/drivetrain/car_differential_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	var d := CarDifferential.new()
	root.add_child(d)
	d.build(3.9)
	# ring teeth = round(11 x 3.9) = 43; hand angles: ring atan(43/11) = 75.65 deg, pinion 14.35 deg, sum 90
	check(d.ring_teeth == 43, "ring teeth %d, expected 43 for a 3.9 final drive" % d.ring_teeth)
	var ring := CarDifferential.pitch_half_angle(43, 11)
	var pin := CarDifferential.pitch_half_angle(11, 43)
	check(absf(rad_to_deg(ring) - 75.651) < 0.005, "ring half angle %.3f deg, value 75.651 (atan 43/11, checked with an independent calculation)" % rad_to_deg(ring))
	check(absf(ring + pin - PI * 0.5) < 1e-9, "a bevel pair's half angles must add up to 90 degrees")
	var side := CarDifferential.pitch_half_angle(CarDifferential.SIDE_TEETH, CarDifferential.SPIDER_TEETH)
	var spider := CarDifferential.pitch_half_angle(CarDifferential.SPIDER_TEETH, CarDifferential.SIDE_TEETH)
	check(absf(side + spider - PI * 0.5) < 1e-9, "side gear and spider half angles must add up to 90 degrees")
	for n in ["Housing", "RingGear", "Pinion", "SideGear0", "SideGear1"]:
		check(d.get_node_or_null(n) != null, "part %s" % n)
	check(d.get_node("RingGear/Carrier/Spider0") != null and d.get_node("RingGear/Carrier/Spider1") != null and d.get_node("RingGear/Carrier/cross_pin") != null, "carrier with cross pin and two spider gears")

	# both wheels turn alike: the carrier follows them, the spiders do not spin on the pin, the pinion turns ring/pinion times as fast
	d.advance(0.5, 0.5)
	check(absf(d.carrier_angle() - 0.5) < 1e-9, "carrier turns with the wheels: %.4f" % d.carrier_angle())
	check(absf(d.spider_spin()) < 1e-9, "spiders must not spin when both wheels turn alike")
	check(absf(d.pinion_angle() - fposmod(0.5 * 43.0 / 11.0, TAU)) < 1e-9, "pinion turns at the ring ratio")
	# one wheel held, the other turned by 1.0: the carrier turns half as far, the spiders spin by 0.5 x 14/10
	var e := CarDifferential.new()
	root.add_child(e)
	e.build(3.9)
	e.advance(1.0, 0.0)
	check(absf(e.carrier_angle() - 0.5) < 1e-9, "one wheel held: the carrier turns the mean, 0.5, got %.4f" % e.carrier_angle())
	check(absf(e.spider_spin() - 0.5 * 14.0 / 10.0) < 1e-9, "spider spin %.4f, hand value 0.7" % e.spider_spin())
	# the mesh really has teeth: the ring's tip radius exceeds its root radius
	var aabb := (d.get_node("RingGear/teeth") as MeshInstance3D).mesh.get_aabb()
	check(aabb.size.y > 2.0 * 0.8 * sin(ring) and aabb.size.y < 2.0 * 1.15 * sin(ring) * (1.0 + CarDifferential.TOOTH), "ring gear size %.3f is inside its pitch cone range" % aabb.size.y)
	d.free()
	e.free()
	print("car_differential_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(1 if _fails > 0 else 0)
