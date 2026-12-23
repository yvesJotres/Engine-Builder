extends SceneTree

# BoostHardware parts: sizes follow the numbers given (the catalogue part's published wheel diameters), the part counts are right, the
# volute's cross-section area grows linearly with angle (what an A/R is), and spin moves only the rotating parts.
# Run: godot --headless --path . -s res://tests/unit/model/boost_hardware_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _count(node: Node, prefix: String) -> int:
	var n := 0
	for c in node.get_children():
		if str(c.name).begins_with(prefix):
			n += 1
	return n


func _init() -> void:
	await process_frame
	var part := BoostHardware.load_part()
	check(not part.is_empty() and part["compressor_exducer_mm"] == 76.0 and part["compressor_inducer_mm"] == 58.0, "the catalogue part must load with its published 58 / 76 mm compressor")
	# null (unpublished) fields stay null: nothing may have invented them
	for k in ["compressor_exit_blade_height_mm", "compressor_backsweep_deg", "compressor_slip_factor", "compressor_efficiency", "compressor_inducer_area_mm2", "shaft_inertia_kgm2"]:
		check(part.has(k) and part[k] == null, "unpublished field %s must stay null" % k)

	var turbo := BoostHardware.make_turbo(part)
	var cw := turbo.get_node("compressor_wheel") as Node3D
	var hub := cw.get_node("hub") as MeshInstance3D
	check(absf(hub.mesh.get_aabb().size.y - 0.76) < 0.01, "compressor wheel diameter %.3f units, expected 0.76 (76 mm)" % hub.mesh.get_aabb().size.y)
	check(_count(cw, "blade_") == BoostHardware.COMPRESSOR_BLADES, "compressor blade count")
	var tw := turbo.get_node("turbine_wheel") as Node3D
	check(absf((tw.get_node("hub") as MeshInstance3D).mesh.get_aabb().size.y - 0.60) < 0.01, "turbine wheel diameter, expected 0.60 (60 mm)")
	check(_count(tw, "blade_") == BoostHardware.TURBINE_BLADES, "turbine blade count")
	# each scroll is carried by the centre housing: the back plate starts inside it and ends at the scroll's inner edge
	var core := (turbo.get_node("centre_housing") as MeshInstance3D).mesh as CylinderMesh
	for side in [["compressor", 0.76], ["turbine", 0.60]]:
		var plate := turbo.get_node_or_null(side[0] + "_backplate") as MeshInstance3D
		check(plate != null and turbo.get_node_or_null(side[0] + "_shroud/shroud") != null, "%s back plate and blade wall" % side[0])
		if plate != null:
			var box := plate.mesh.get_aabb()
			check(box.size.y * 0.5 >= side[1] * 0.53 - 0.001 and box.position.x < core.height * 0.5 and box.end.x > -core.height * 0.5, "%s back plate joins the centre housing to the scroll" % side[0])

	# volute: the tube radius at angle phi is rho_max sqrt(phi / 2 pi), so the area is linear in phi
	var vol := BoostHardware.make_volute(0.4, 0.2, 0.0, StandardMaterial3D.new())
	var scroll := (vol.get_node("scroll") as MeshInstance3D).mesh.get_aabb()
	check(absf(scroll.size.x - 0.4) < 0.02, "volute tube is 2 rho_max = 0.4 wide at its exit, got %.3f" % scroll.size.x)

	var blower := BoostHardware.make_centrifugal_blower(69.0)
	check(absf(((blower.get_node("impeller") as Node3D).get_node("hub") as MeshInstance3D).mesh.get_aabb().size.y - 0.69) < 0.01, "blower impeller is 69 mm")
	check(_count(blower.get_node("impeller"), "blade_") == BoostHardware.BLOWER_BLADES, "blower blade count")

	var bov := BoostHardware.make_blow_off_valve(50.0)
	for n in ["inlet", "chamber", "outlet", "piston", "spring", "cap", "vacuum_nipple"]:
		check(bov.get_node_or_null(n) != null, "blow-off valve part %s" % n)

	var roots := BoostHardware.make_roots_rotors(3, 150.0, 45.0, 60.0)
	check(roots.get_node_or_null("rotor_0") != null and roots.get_node_or_null("rotor_1") != null and roots.get_node_or_null("case") != null, "roots rotors and case")

	# spin: the wheels turn, the housing does not
	var before := cw.rotation
	var housing_before := (turbo.get_node("compressor_housing") as Node3D).rotation
	BoostHardware.spin(turbo, 10000.0, 0.01)
	check(cw.rotation != before, "the compressor wheel must turn")
	check((turbo.get_node("compressor_housing") as Node3D).rotation == housing_before, "the housing must not turn")
	for n in [turbo, vol, blower, bov, roots]:
		n.free()
	print("boost_hardware_test: %s" % ("PASSED" if _fails == 0 else "FAILED"))
	quit(1 if _fails > 0 else 0)
