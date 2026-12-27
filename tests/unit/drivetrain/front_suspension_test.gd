extends SceneTree

# The front fork on every motorcycle preset: raked at the bike's angle, giving the bike's trail, long enough for its travel,
# with the axle clamped in both legs and nothing on the leg touching the disc.
# Run: godot --headless --path . -s tests/unit/drivetrain/front_suspension_test.gd

var _fails := 0
var _checks := 0


func check(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	var bikes := 0
	for id: String in Presets.PRESETS:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		if spec.vehicle_type == "car":
			continue
		bikes += 1
		var bike := Drivetrain.new()
		root.add_child(bike)
		bike.build(Ground.Y, Vector3.ZERO, Vector3(0.0, 4.0, 0.0), 1.5, spec.abs_hardware(), AABB(), spec, id)
		_check_bike(id, spec, bike)
		bike.free()
	check(bikes >= 20, "only %d motorcycles were tested" % bikes)
	# the figures reach the game through the control panel, not only when a test copies the preset
	var library = EngineLibrary.get_instance()
	library._library = Presets.PRESETS
	library._ready = true
	var panel := ControlPanel.new()
	root.add_child(panel)
	await process_frame
	panel._on_preset_selected(panel._preset_ids.find("harley_sportster_883"))
	var harley := EngineSpec.new()
	panel.apply_to(harley)
	check(harley.fork_tube_mm == 39.0 and harley.rake_deg == 30.0 and harley.trail_mm == 117.0, "the panel passes the Sportster's fork on")
	panel._on_preset_selected(panel._preset_ids.find("ducati_panigale_v4"))
	panel.apply_to(harley)
	check(harley.fork_model == "inverted_fork" and harley.rake_deg == 24.5, "the next preset replaces it")
	print("RESULT: " + ("PASS (%d checks, %d bikes)" % [_checks, bikes] if _fails == 0 else "%d of %d failed" % [_fails, _checks]))
	quit(0 if _fails == 0 else 1)


func _check_bike(id: String, spec: EngineSpec, bike: Drivetrain) -> void:
	var parts: BikeRunningGear = bike._running_gear
	var inverted := parts.fork == BikeRunningGear.Fork.INVERTED
	check(inverted == (spec.fork_model.begins_with("inverted") or spec.fork_model == "ohlins_43"), "%s: fork layout" % id)
	var radius: float = bike._front_tire_radius
	var axle: Vector3 = bike.front_axle
	for side: int in [-1, 1]:
		var upper := bike.get_node("Chassis/ForkUpper%d" % side) as MeshInstance3D
		var lower := bike.get_node("Chassis/ForkLower%d" % side) as MeshInstance3D
		check(absf(rad_to_deg(upper.basis.y.angle_to(Vector3.UP)) - parts.rake_deg) < 0.05, "%s: rake" % id)
		var stanchion := (lower if inverted else upper).mesh as CylinderMesh
		if spec.fork_tube_mm > 0.0:
			check(is_equal_approx(stanchion.top_radius * 200.0, spec.fork_tube_mm), "%s: %.0f mm stanchion" % [id, spec.fork_tube_mm])
		var slider := (upper if inverted else lower).mesh as CylinderMesh
		check(slider.top_radius > stanchion.top_radius + 0.02, "%s: the slider goes round the stanchion" % id)
		var boss := bike.get_node("Chassis/ForkAxleBoss%d" % side) as Node3D
		check(boss.position.is_equal_approx(Vector3(boss.position.x, axle.y, axle.z)), "%s: the axle runs through the clamp" % id)
		# everything at the foot of the leg stays outboard of the disc and its tone ring
		var inner_face := absf(boss.position.x) - maxf(BikeForks.BOSS_HALF, parts.fork_foot_radius())
		for part in bike.get_node("FrontWheel").find_children("*Rotor*", "MeshInstance3D", true, false):
			var box: AABB = _box(part, bike.get_node("FrontWheel") as Node3D)
			var reach := box.end.x if side > 0 else -box.position.x
			check(reach < inner_face, "%s: %s reaches %.3f, the leg starts at %.3f" % [id, part.name, reach, inner_face])
	# trail: where the steering axis meets the ground, ahead of the tyre's contact point
	var stem := bike.get_node("Chassis/SteeringStem") as Node3D
	var down := stem.basis.y
	var ground := stem.position + down * ((axle.y - radius - stem.position.y) / down.y)
	if spec.trail_mm > 0.0:
		check(absf((ground.z - axle.z) * 100.0 - spec.trail_mm) < 0.5, "%s: trail %.1f mm, published %.1f" % [id, (ground.z - axle.z) * 100.0, spec.trail_mm])
	check((ground.z - axle.z) * 100.0 > 60.0, "%s: positive trail" % id)
	# travel: the wheel can rise by all of it before the tyre meets the lower yoke, and the bare stanchion is as long
	var yoke := bike.get_node("Cockpit/BottomYoke") as MeshInstance3D
	var half := yoke.mesh.get_aabb().size.y * 0.5
	var from_axle := yoke.basis.y.dot(yoke.position - axle)
	check(from_axle - half - radius >= parts.fork_travel, "%s: the tyre meets the yoke after %.0f mm" % [id, (from_axle - half - radius) * 100.0])
	var seal := BikeForks.seal_height(parts, radius)
	var bare := seal - BikeForks.FOOT_TOP if inverted else from_axle - half - seal
	check(bare + parts.fork_sag >= parts.fork_travel - 0.001, "%s: %.0f mm of bare stanchion for %.0f mm of travel" % [id, bare * 100.0, parts.fork_travel * 100.0])
	print("%-22s %-12s tube %.0f  rake %.1f  trail %.0f  offset %.0f  travel %.0f  axle to top %.0f mm" % [id, "inverted" if inverted else "conventional",
		parts.fork_stanchion_radius * 200.0, parts.rake_deg, (ground.z - axle.z) * 100.0, BikeForks.steer_offset(parts, radius) * 100.0,
		parts.fork_travel * 100.0, BikeForks.leg(bike, 0.0)[0].distance_to(BikeForks.leg(bike, 0.0)[1]) * 100.0])


func _box(node: Node, top: Node3D) -> AABB:
	var mesh := node as MeshInstance3D
	var to_wheel := Transform3D.IDENTITY
	var at: Node = mesh
	while at != top:
		to_wheel = (at as Node3D).transform * to_wheel
		at = at.get_parent()
	return to_wheel * mesh.get_aabb()
