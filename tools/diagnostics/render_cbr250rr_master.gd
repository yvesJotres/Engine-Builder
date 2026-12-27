extends SceneTree

# Renders the CBR250RR (MC51) front master from fixed angles for the look gate.
# The reference photo and the derived dimensions are in docs/brake_references.md.
# Run windowed: godot --path . -s res://tools/diagnostics/render_cbr250rr_master.gd

const OUT_DIR := "res://tools/diagnostics/out"
const PRESET := "honda_cbr250rr"


func _init() -> void:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[PRESET]:
		spec.set(key, Presets.PRESETS[PRESET][key])
	var bike := Drivetrain.new()
	get_root().add_child(bike)
	bike.build(Ground.Y, Vector3.ZERO, Vector3(0.0, 4.0, 0.0), 1.5, spec.abs_hardware(), AABB(), spec, PRESET)
	await process_frame
	bike.update(0.0, 60.0, 1.0 / 60.0, 1.0, 1.0, 0.0)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.1, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.74)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var world := WorldEnvironment.new()
	world.environment = env
	get_root().add_child(world)
	var cam := Camera3D.new()
	cam.fov = 30.0
	get_root().add_child(cam)
	cam.current = true
	for item in [[Vector3(-35.0, 35.0, 0.0), 2.2], [Vector3(25.0, -130.0, 0.0), 0.9], [Vector3(70.0, 15.0, 0.0), 0.5]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = item[0]
		lamp.light_energy = item[1]
		get_root().add_child(lamp)

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var body := bike.get_node("BrakeHardware/FrontMasterCylinder/Body") as Node3D
	var centre := body.global_position
	await _shoot(cam, centre + Vector3(0.0, 2.2, 0.02), centre, Vector3(0, 0, 1), "%s/cbr250rr_master_top.png" % OUT_DIR)
	await _shoot(cam, centre + Vector3(-1.8, 0.7, 0.6), centre, Vector3.UP, "%s/cbr250rr_master_outboard.png" % OUT_DIR)
	await _shoot(cam, centre + Vector3(1.8, 0.7, -0.4), centre, Vector3.UP, "%s/cbr250rr_master_inboard.png" % OUT_DIR)
	await _shoot(cam, centre + Vector3(0.0, 0.45, 2.0), centre, Vector3.UP, "%s/cbr250rr_master_front.png" % OUT_DIR)
	await _shoot(cam, centre + Vector3(-1.2, 1.2, 1.4), centre, Vector3.UP, "%s/cbr250rr_master_above.png" % OUT_DIR)
	# the bare part, as the reference photo shows it: no lever, grip or bar through the clamp
	for path in ["Cockpit/FrontBrakeLever", "Cockpit/ThrottleGrip", "Cockpit/ClipOnRight"]:
		var part := bike.get_node_or_null(path) as Node3D
		if part != null:
			part.visible = false
	await _shoot(cam, centre + Vector3(0.0, 2.2, 0.02), centre, Vector3(0, 0, 1), "%s/cbr250rr_master_bare_top.png" % OUT_DIR)
	await _shoot(cam, centre + Vector3(-1.2, 1.2, 1.4), centre, Vector3.UP, "%s/cbr250rr_master_bare_above.png" % OUT_DIR)
	quit(0)


func _shoot(cam: Camera3D, eye: Vector3, target: Vector3, up: Vector3, path: String) -> void:
	cam.global_position = eye
	cam.look_at(target, up)
	for i in 3:
		await process_frame
	var image := get_root().get_texture().get_image()
	var err := image.save_png(ProjectSettings.globalize_path(path))
	print("%s: %s" % [path, "saved" if err == OK else str(err)])
