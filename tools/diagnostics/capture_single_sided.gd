extends SceneTree

# The single-sided handedness record: the same bike shot from the rider's LEFT (the arm side: one casting, chain, sprocket,
# rear disc and caliper behind the arm) and from the rider's RIGHT (the open side: clean wheel face and the hub nut only),
# whole bike and rear-wheel close, plus a composite of each render against a reference photo.
# The bike faces +Z, so world +X is the rider's left and -X the rider's right.
# Run windowed, one process per preset. Trailing key=value args override EngineSpec fields after the preset is
# applied (t_44a38d68: `chain_side=right` renders the mirrored layout without editing the preset file):
#   godot --path . -s res://tools/diagnostics/capture_single_sided.gd -- <preset_id> <out_dir> [reference.jpg] [key=value ...]
# Or compose one side-by-side from renders already on disk, without re-shooting anything:
#   godot --headless --path . -s res://tools/diagnostics/capture_single_sided.gd -- compose <render.png> <photo> <out.png>

func _init() -> void:
	var args := OS.get_cmdline_user_args()

	# compose-only: the renders are the record, the composite is packaging. Each side gets its own reference
	# photo (the arm side a track shot, the open side a studio shot), so the paths are passed in, not derived.
	if args.size() > 0 and str(args[0]) == "compose":
		if args.size() < 4:
			print("usage: capture_single_sided.gd -- compose <render.png> <photo> <out.png>")
			quit(1)
			return
		var composed_one := await _compose(str(args[1]), str(args[2]), str(args[3]))
		quit(0 if composed_one else 1)
		return

	var preset_id := str(args[0])
	var out_dir := str(args[1])
	# args[2] is the reference photo when it is a path; any arg containing "=" is a spec override instead
	var reference := ""
	var overrides := {}
	for i in range(2, args.size()):
		var a := str(args[i])
		if a.contains("="):
			overrides[a.get_slice("=", 0)] = a.get_slice("=", 1)
		elif reference.is_empty():
			reference = a

	# built the way main.gd _rebuild_scene builds it, so the render is the game's model, not a toy
	var spec := EngineSpec.new()
	var preset: Dictionary = Presets.PRESETS[preset_id]
	for key in preset.keys():
		spec.set(key, preset[key])
	for key in overrides:
		spec.set(key, overrides[key])
		print("spec override: %s = %s" % [key, overrides[key]])
	var model := EngineModel.new()
	get_root().add_child(model)
	model.build(spec, preset_id)
	get_root().add_child(Ground.new())
	var tank := FuelTankModel.new()
	get_root().add_child(tank)
	var tank_scene: PackedScene = null
	var tank_asset := "res://assets/models/%s/tank.glb" % preset_id
	if ResourceLoader.exists(tank_asset, "PackedScene"):
		tank_scene = load(tank_asset) as PackedScene
	tank.set_shell_scene(tank_scene)
	tank.set_capacity(spec.fuel_capacity_l)
	tank.place(model.highest_y() + 0.4, (model.crank_position().z + model.throttle_position().z) * 0.5, spec.tank_back_mm)
	var bounds: AABB = model.chassis_envelope()
	var half_width := maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25)
	var dt := Drivetrain.new()
	get_root().add_child(dt)
	dt.build(Ground.Y, GearboxModel.countershaft_position(model.crank_position(), spec), tank.outlet_position(),
		half_width, spec.abs_hardware(), bounds, spec, preset_id)
	var primary_x: float = -model.primary_gear_x() if dt._chain_x < 0.0 else model.primary_gear_x()
	var clutch := Clutch.new()
	get_root().add_child(clutch)
	clutch.build(model.crank_position(), spec, primary_x)
	var gearbox := GearboxModel.new()
	get_root().add_child(gearbox)
	gearbox.build(model.crank_position(), spec, primary_x, dt._chain_x, not GearboxModel.CASE_CONFLICTS.has(preset_id))
	gearbox.synchronize_primary(0.0, spec.primary_ratio, model._rotation_direction)
	var fuel_line := FuelLine.new()
	get_root().add_child(fuel_line)
	fuel_line.build(tank.outlet_position(), model.fuel_feed_positions(), spec.induction)
	var layout := ExhaustLayout.build(spec, model.exhaust_ports(), model.crank_position(), Ground.Y, dt.rear_axle)
	var exhaust := Exhaust.new()
	get_root().add_child(exhaust)
	exhaust.build(layout, null)
	await process_frame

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
	cam.fov = 35.0
	get_root().add_child(cam)
	cam.current = true
	for item in [[Vector3(-35.0, 40.0, 0.0), 1.8], [Vector3(20.0, -140.0, 0.0), 0.8], [Vector3(60.0, 5.0, 0.0), 0.5]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = item[0]
		lamp.light_energy = item[1]
		get_root().add_child(lamp)
	DirAccess.make_dir_recursive_absolute(out_dir)

	var rear: Vector3 = dt.rear_axle
	var mid := Vector3(0.0, rear.y + 0.6, rear.z + 1.2)
	# world +X is the rider's left: that is where the arm, the chain and the single-sided rear brake live
	var paths := {
		"arm_side": Vector3(6.5, rear.y + 0.9, rear.z - 1.6),
		"open_side": Vector3(-6.5, rear.y + 0.9, rear.z - 1.6),
	}
	var left_shot := "%s/%s_rider_left_rear.png" % [out_dir, preset_id]
	var right_shot := "%s/%s_rider_right_rear.png" % [out_dir, preset_id]
	await _shoot(cam, paths["arm_side"], rear, left_shot)
	await _shoot(cam, paths["open_side"], rear, right_shot)
	await _shoot(cam, Vector3(9.0, 2.6, rear.z + 4.5), mid, "%s/%s_rider_left_whole.png" % [out_dir, preset_id])
	await _shoot(cam, Vector3(-9.0, 2.6, rear.z + 4.5), mid, "%s/%s_rider_right_whole.png" % [out_dir, preset_id])
	# the two sides are not the same view: a pixel-mean difference proves the render is handed, not duplicated
	var im_l := Image.load_from_file(left_shot)
	var im_r := Image.load_from_file(right_shot)
	if im_l != null and im_r != null and im_l.get_size() == im_r.get_size():
		im_l.convert(Image.FORMAT_RGBA8)
		im_r.convert(Image.FORMAT_RGBA8)
		var acc := 0.0
		var n := 0
		for y in range(0, im_l.get_height(), 4):
			for x in range(0, im_l.get_width(), 4):
				var pl: Color = im_l.get_pixel(x, y)
				var pr: Color = im_r.get_pixel(x, y)
				acc += (absf(pl.r - pr.r) + absf(pl.g - pr.g) + absf(pl.b - pr.b)) / 3.0
				n += 1
		print("side difference, mean per sampled pixel: %.4f (0.0000 would mean both sides render the same)" % (acc / maxf(1.0, float(n))))
	var composed := true
	if not reference.is_empty():
		composed = await _compose(left_shot, reference, "%s/%s_vs_photo_arm_side.png" % [out_dir, preset_id])
		composed = await _compose(right_shot, reference, "%s/%s_vs_photo_open_side.png" % [out_dir, preset_id]) and composed
	quit(0 if composed else 1)


func _shoot(cam: Camera3D, eye: Vector3, target: Vector3, path: String) -> void:
	cam.global_position = eye
	cam.look_at(target, Vector3.UP)
	for i in 4:
		await process_frame
	var err := get_root().get_texture().get_image().save_png(path)
	print("%s: %s" % [path, "saved" if err == OK else str(err)])


# model render on the left, reference photo on the right, both at the same height: the card's side-by-side
# Returns false when the photo panel did not land: a half-empty composite is not a deliverable, so it is not written.
func _compose(render: String, photo: String, out_path: String) -> bool:
	var a := Image.load_from_file(render)
	var b := Image.load_from_file(photo)
	if a == null or b == null:
		print("compose skipped: %s or %s did not load" % [render, photo])
		return false
	var h := 720
	print("compose inputs: %s %dx%d fmt=%d | %s %dx%d fmt=%d" % [
		render, a.get_width(), a.get_height(), a.get_format(), photo, b.get_width(), b.get_height(), b.get_format()])
	a.resize(int(a.get_width() * (float(h) / a.get_height())), h, Image.INTERPOLATE_LANCZOS)
	b.resize(int(b.get_width() * (float(h) / b.get_height())), h, Image.INTERPOLATE_LANCZOS)
	var gap := 16
	# blit_rect/blend_rect require identical formats and the loaders disagree: JPEG and an RGB PNG come back
	# FORMAT_RGB8, a PNG with an alpha channel comes back FORMAT_RGBA8. An RGBA reference blitted into an RGB8
	# canvas blitted as NOTHING and the half-empty composite was written silently, so both panels are put in
	# RGBA8 first. The reference is then BLENDED, not blitted: a press cutout such as side_view.png is ~54%
	# fully transparent with junk RGB under it, so dropping the alpha gives a washed-out grey void and
	# blit_rect gives a hard edge; blend_rect over the fill is what any viewer would show for that PNG.
	var fill := Color(0.06, 0.07, 0.08)
	if a.get_format() != Image.FORMAT_RGBA8:
		a.convert(Image.FORMAT_RGBA8)
	if b.get_format() != Image.FORMAT_RGBA8:
		b.convert(Image.FORMAT_RGBA8)
	var canvas := Image.create(a.get_width() + b.get_width() + gap, h, false, Image.FORMAT_RGBA8)
	canvas.fill(fill)
	canvas.blit_rect(a, Rect2i(0, 0, a.get_width(), h), Vector2i(0, 0))
	canvas.blend_rect(b, Rect2i(0, 0, b.get_width(), h), Vector2i(a.get_width() + gap, 0))
	# guard: a reference panel that is one flat color is a broken deliverable, not a render worth shipping
	var uniq := {}
	var flat := 0
	var samples := 0
	for y in range(0, h, 4):
		for x in range(a.get_width() + gap, canvas.get_width(), 4):
			var c := canvas.get_pixel(x, y)
			uniq[c.to_abgr32()] = true
			if absf(c.r - fill.r) < 0.004 and absf(c.g - fill.g) < 0.004 and absf(c.b - fill.b) < 0.004:
				flat += 1
			samples += 1
	print("  reference panel: %d distinct colors in %d samples, %.1f%% of them bare canvas fill" % [
		uniq.size(), samples, 100.0 * flat / maxf(1.0, float(samples))])
	if uniq.size() < 2:
		push_error("compose: the reference panel in %s is a single flat color, the photo never landed" % out_path)
		return false
	var err := canvas.save_png(out_path)
	print("%s: %s (model left, reference right)" % [out_path, "saved" if err == OK else str(err)])
	return err == OK
