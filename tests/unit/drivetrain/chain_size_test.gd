extends SceneTree

# Each preset's chain size and tooth counts reach the model: the drawn loop is links x pitch and uses the real teeth.
# Run: godot --headless --path . -s tests/unit/drivetrain/chain_size_test.gd

var _fails := 0
var _checks := 0


func check(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	check(is_equal_approx(Drivetrain.chain_dims(520).roller_r, Drivetrain.ROLLER_RADIUS)
		and is_equal_approx(Drivetrain.chain_dims(520).end_r, Drivetrain.PLATE_END_RADIUS),
		"the constants are the 520 row")
	for id: String in Presets.PRESETS:
		var data: Dictionary = Presets.PRESETS[id]
		if not data.has("front_sprocket_teeth"):
			continue
		var spec := EngineSpec.new()
		for key in data:
			spec.set(key, data[key])
		var dt := Drivetrain.new()
		root.add_child(dt)
		dt.build(Ground.Y, Vector3(0, 2, 0), Vector3(0, 4, 0), 1.0, false, AABB(), spec, id)
		var dims := Drivetrain.chain_dims(spec.final_drive_chain_size)
		check(dt._front_teeth == spec.front_sprocket_teeth and dt._rear_teeth == spec.rear_sprocket_teeth,
			"%s uses its %d/%d teeth" % [id, spec.front_sprocket_teeth, spec.rear_sprocket_teeth])
		check(absf(dt._path_total - dt._chain_links * dims.pitch) < 0.005,
			"%s loop is %d links of %d chain (%.4f)" % [id, dt._chain_links, spec.final_drive_chain_size, dt._path_total])
		dt.free()
	var custom := EngineSpec.new()
	custom.front_sprocket_teeth = 14
	custom.rear_sprocket_teeth = 48
	custom.final_drive = 2.5
	var teeth := Drivetrain.drive_teeth(custom)
	check(is_equal_approx(float(teeth.y) / teeth.x, 2.5), "a changed final drive wins over stale tooth counts")
	print("chain sizes: %d checks, %d fails" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)
