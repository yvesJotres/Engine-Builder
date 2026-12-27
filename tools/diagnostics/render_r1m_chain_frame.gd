extends SceneTree

# Renders the R1M's frame together with its drivetrain and chain, engine hidden, close on the chain run.
# Run windowed:
#   godot --path . -s res://tools/diagnostics/render_r1m_chain_frame.gd -- <out_dir>


func _init() -> void:
	await process_frame
	var out_dir := str(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else "tools/diagnostics/out/r1m_chain_frame"
	var preset_id := "yamaha_yzf_r1m"
	var spec := EngineSpec.new()
	var preset: Dictionary = Presets.PRESETS[preset_id]
	for key in preset.keys():
		spec.set(key, preset[key])
	var model := EngineModel.new()
	get_root().add_child(model)
	model.build(spec, preset_id)
	var bounds: AABB = model.chassis_envelope()
	var half_width := maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25)
	var dt := Drivetrain.new()
	get_root().add_child(dt)
	dt.airbox = model.intake_envelope()
	dt.engine_boxes = BikeChassis.Frames.engine_boxes(model)
	# the tank's outlet as tests/unit/drivetrain/frame_types_test.gd places it
	dt.build(Ground.Y, GearboxModel.countershaft_position(model.crank_position(), spec),
		Vector3(0, model.highest_y() + 0.33, (model.crank_position().z + model.throttle_position().z) * 0.5 - 0.35),
		half_width, spec.abs_hardware(), bounds, spec, preset_id)
	model.visible = false
	await process_frame
	await process_frame

	var chain := dt.find_child("*hain*", true, false) as Node3D
	var centre := Vector3(0.0, 0.5, -4.0)
	if chain != null:
		centre = chain.global_position
	print("CHAIN_NODE %s at %s" % [str(chain.name) if chain != null else "none", str(centre)])
	for node in dt.find_children("*", "MeshInstance3D", true, false):
		var n := node as MeshInstance3D
		if n.global_position.distance_to(centre) < 2.5 and n.mesh != null:
			print("NEAR %s d=%.2f pos=%s size=%s" % [n.name, n.global_position.distance_to(centre), str(n.global_position), str(n.mesh.get_aabb().size)])

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.1, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.64, 0.68, 0.76)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var world := WorldEnvironment.new()
	world.environment = env
	get_root().add_child(world)
	var cam := Camera3D.new()
	cam.fov = 38.0
	get_root().add_child(cam)
	cam.current = true
	for item in [[Vector3(-35.0, 40.0, 0.0), 1.8], [Vector3(20.0, -140.0, 0.0), 0.8], [Vector3(60.0, 5.0, 0.0), 0.5]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = item[0]
		lamp.light_energy = item[1]
		get_root().add_child(lamp)

	DirAccess.make_dir_recursive_absolute(out_dir)
	# the chain is on the rider's left, world +X; the first shots were taken from -X, the disc side
	for name in ["SwingarmBrace", "ChainSlider"]:
		var part := dt.find_child(name, true, false) as MeshInstance3D
		if part != null:
			print("PART %s world_box=%s" % [name, str(part.global_transform * part.mesh.get_aabb())])
	print("CHAIN_X %s" % str(dt._chain_x))
	# does the chain's centreline pass through any solid part, and what covers it seen from the left?
	var pts: PackedVector3Array = dt._link_points
	print("LINKS %d dt=%s" % [pts.size(), str(dt.global_transform.origin)])
	for node in dt.find_children("*", "MeshInstance3D", true, false):
		var n := node as MeshInstance3D
		if n.mesh == null or not n.is_visible_in_tree():
			continue
		var tris := n.mesh.generate_triangle_mesh()
		if tris == null:
			continue
		var inv := n.global_transform.affine_inverse()
		var hits: Array[String] = []
		var cover: Array[float] = []
		for i in pts.size():
			var a: Vector3 = dt.global_transform * pts[i]
			var b: Vector3 = dt.global_transform * pts[(i + 1) % pts.size()]
			if a.distance_to(b) < 0.5 and not tris.intersect_segment(inv * a, inv * b).is_empty():
				hits.append("(y%.2f z%.2f)" % [a.y, a.z])
			if not tris.intersect_segment(inv * (a + Vector3(6.0, 0, 0)), inv * (a + Vector3(0.12, 0, 0))).is_empty():
				cover.append(a.z)
		if not hits.is_empty():
			print("THROUGH %s at %s" % [n.name, ", ".join(hits)])
		if not cover.is_empty():
			print("COVERS %s links=%d z=%.2f..%.2f" % [n.name, cover.size(), cover.min(), cover.max()])
	get_root().size = Vector2i(3840, 2160)
	var mid := Vector3(0.0, 1.8, -5.2)
	await _shoot(cam, mid + Vector3(13.0, 0.0, 0.0), mid, out_dir + "/r1m_chain_left_side.png")
	await _shoot(cam, mid + Vector3(8.0, 4.0, 6.0), mid, out_dir + "/r1m_chain_left_three_quarter.png")
	await _shoot(cam, mid + Vector3(0.0, 12.0, 0.01), mid, out_dir + "/r1m_chain_top.png")
	quit(0)


func _shoot(cam: Camera3D, eye: Vector3, target: Vector3, path: String) -> void:
	cam.global_position = eye
	cam.look_at(target, Vector3.UP)
	for i in 3:
		await process_frame
	var err := get_root().get_texture().get_image().save_png(path)
	print("%s: %s" % [path, "saved" if err == OK else str(err)])
