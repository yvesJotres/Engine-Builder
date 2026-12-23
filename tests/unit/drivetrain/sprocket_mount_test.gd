extends SceneTree

# Nothing floats and nothing spins on its own: both sprockets are fastened, and they turn with the rear wheel's speed.
# Run: godot --headless --path . -s tests/unit/drivetrain/sprocket_mount_test.gd

var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	for id: String in ["honda_cbr1000rrr_sp", "honda_cbr150r", "kawasaki_zx25r", "ducati_panigale_v4"]:
		var spec := DynoRunner.spec_for(id)
		var dt := Drivetrain.new()
		root.add_child(dt)
		dt.build(Ground.Y, Vector3(0, 0, 0), Vector3.INF, 0.85, false, AABB(), spec, id)
		var dims := Drivetrain.chain_dims(spec.final_drive_chain_size)
		var front := dt._front_pivot
		check(front.get_node_or_null("SprocketNut") != null and front.get_node_or_null("LockWasher") != null, "%s: front sprocket is nutted on" % id)
		var nuts := dt._rear_sprocket.find_children("SprocketNut*", "MeshInstance3D", true, false)
		check(nuts.size() == Sprocket.BOLTS, "%s: %d rear nuts" % [id, nuts.size()])
		for nut: MeshInstance3D in nuts:
			var outer: float = Vector2(nut.position.y, nut.position.z).length() + (nut.mesh as CylinderMesh).top_radius
			check(outer < Drivetrain.sprocket_radius(dt._rear_teeth, dims.pitch) - dims.end_r, "%s: rear nut clear of the chain" % id)
		# rear wheel spinning on a stationary road: the chain side moves, the front wheel does not
		var before := [dt._wheel_pivot.rotation.x, front.rotation.x, dt._front_wheel.rotation.x, dt._chain_offset]
		dt.update(0.0, 0.0, 0.01, 0.0, 0.0, 0.0, 120.0)
		check(dt._wheel_pivot.rotation.x != before[0] and front.rotation.x != before[1] and dt._chain_offset != before[3], "%s: chain drive follows the rear wheel" % id)
		check(is_equal_approx(dt._front_wheel.rotation.x, before[2]), "%s: front wheel follows the road" % id)
		dt.queue_free()
		await process_frame
	print("RESULT: " + ("PASS" if _fails == 0 else "FAIL"))
	quit(0 if _fails == 0 else 1)
