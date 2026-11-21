extends SceneTree

# The drive: a toothed sprocket on the countershaft, a toothed ring bolted to a carrier on the rear wheel, and a chain of
# alternating inner and outer plates with a roller and a pin at every joint. This checks the parts exist, that the tooth
# counts and pitch radii follow the roller-chain geometry, and that the chain is built at the right scale for them.
# Run: godot --headless --path . -s tests/unit/drivetrain/drive_test.gd

var _fails := 0
var _checks := 0


func check(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["honda_cbr1000rrr_sp"].keys():
		spec.set(key, Presets.PRESETS["honda_cbr1000rrr_sp"][key])
	var dt := Drivetrain.new()
	root.add_child(dt)
	dt.build(Ground.Y, Vector3(0.0, 0.9, -0.5), Vector3(0.0, 4.0, -1.0), 1.1, true, AABB(), spec, "honda_cbr1000rrr_sp")
	await process_frame

	# ---- geometry of the teeth ----
	var front_r := Sprocket.pitch_radius(dt._front_teeth)
	var rear_r := Sprocket.pitch_radius(dt._rear_teeth)
	check(absf(front_r - Drivetrain.sprocket_radius(dt._front_teeth)) < 1e-6, "front pitch radius follows P / 2 sin(pi/N)")
	check(rear_r > front_r * 2.5, "the rear sprocket is much larger than the front (%.2f vs %.2f)" % [rear_r, front_r])
	check(Sprocket.tip_radius(dt._rear_teeth) > rear_r, "the teeth reach past the pitch circle")
	check(Sprocket.ring_inner_radius(dt._rear_teeth) < rear_r * 0.8, "the ring's inner edge sits inside the teeth")
	check(Sprocket.ring_inner_radius(dt._rear_teeth) > Sprocket.hub_radius(dt._rear_teeth),
		"the ring's inner edge is outside the hub")

	# ---- the front sprocket is plain, the rear one is a carrier ----
	var front := dt.get_node_or_null("FrontSprocketPivot/Sprocket") as Node3D
	check(front != null, "a sprocket is on the countershaft")
	if front != null:
		check(front.get_node_or_null("Teeth") != null, "the front sprocket has teeth")
		check(front.get_node_or_null("Hub") == null, "the front sprocket has no carrier: 15 teeth leave no room for one")

	var rear := dt.get_node_or_null("RearWheel/Sprocket") as Node3D
	check(rear != null, "a sprocket is on the rear wheel")
	if rear != null:
		check(rear.get_node_or_null("Teeth") != null, "the rear sprocket has teeth")
		var plate := rear.get_node_or_null("PerforatedPlate") as CSGCombiner3D
		check(plate != null, "the rear sprocket has a perforated plate")
		if plate != null:
			check(plate.has_node("CentreBore"), "the rear sprocket has a centre opening")
			check(plate.find_children("LighteningHole*", "CSGCylinder3D", false, false).size() == 6, "the rear sprocket has six lightening holes")

	# ---- the chain ----
	var inner := dt.get_node_or_null("ChainInnerPlates") as MultiMeshInstance3D
	var outer := dt.get_node_or_null("ChainOuterPlates") as MultiMeshInstance3D
	var rollers := dt.get_node_or_null("ChainRollers") as MultiMeshInstance3D
	var pins := dt.get_node_or_null("ChainPins") as MultiMeshInstance3D
	for item in [["inner plates", inner], ["outer plates", outer], ["rollers", rollers], ["pins", pins]]:
		check(item[1] != null, "the chain has %s" % item[0])
	if inner != null and outer != null and rollers != null and pins != null:
		check(inner.multimesh.instance_count == Drivetrain.CHAIN_LINKS * 2, "two inner plate instances per link pair")
		check(outer.multimesh.instance_count == Drivetrain.CHAIN_LINKS * 2, "two outer plate instances per link pair")
		check(rollers.multimesh.instance_count == Drivetrain.CHAIN_LINKS, "one roller per link")
		check(pins.multimesh.instance_count == Drivetrain.CHAIN_LINKS, "one pin per link")
		# the plates straddle the rollers: one inboard, one outboard of the chain plane
		check(Drivetrain.PLATE_OFFSET > 0.0, "the plates are offset to either side of the rollers")

		# the chain is data before it is instances: Multimesh storage lives in the renderer, so headless the transforms come
		# back zeroed. _link_points is what _place_links() actually computed.
		var points: Array = dt._link_points
		check(points.size() == Drivetrain.CHAIN_LINKS, "one joint per link (%d)" % points.size())
		if points.size() == Drivetrain.CHAIN_LINKS:
			var spacing := Drivetrain.CHAIN_PITCH
			var worst_gap := 0.0
			var worst_lap := 0.0
			for i in points.size():
				var a: Vector3 = points[i]
				var b: Vector3 = points[(i + 1) % points.size()]
				var gap: float = Vector2(a.y - b.y, a.z - b.z).length()
				worst_gap = maxf(worst_gap, absf(gap - spacing))
			check(worst_gap < spacing * 0.05, "links are spaced by the chain pitch (worst error %.1f mm)" % [worst_gap * 100.0])
			# the loop closes: the last link is one pitch from the first
			var first: Vector3 = points[0]
			var last: Vector3 = points[points.size() - 1]
			worst_lap = Vector2(first.y - last.y, first.z - last.z).length()
			check(absf(worst_lap - spacing) < spacing * 0.05, "the chain closes on itself (%.1f mm)" % [worst_lap * 100.0])

			# where the chain wraps the rear sprocket, the links sit on its pitch circle
			var on_pitch := 0
			var sampled := 0
			for point in points:
				var d: float = Vector2(point.y - dt.rear_axle.y, point.z - dt.rear_axle.z).length()
				# only links that are genuinely on the wrap: a link leaving the wrap sits on the tangent line, which is
				# further out than the pitch circle and is not a failure
				if d < rear_r * 1.06:
					sampled += 1
					if absf(d - rear_r) < Sprocket.ROLLER_RADIUS * 1.6:
						on_pitch += 1
			check(sampled > 10, "some links are on the rear sprocket (%d)" % sampled)
			check(on_pitch >= sampled - 2, "%d of %d links on the rear sprocket sit on the pitch circle" % [on_pitch, sampled])

	print("drive: %dT front (r %.2f), %dT rear (r %.2f), %d links" % [dt._front_teeth, front_r,
		dt._rear_teeth, rear_r, Drivetrain.CHAIN_LINKS])
	print("RESULT: " + ("PASS" if _fails == 0 else "%d of %d failed" % [_fails, _checks]))
	quit(0 if _fails == 0 else 1)
