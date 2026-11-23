extends SceneTree

# t_510fb80a look-gate rig: does the throttle RIB actually move on screen? The rider's RIGHT bar end (world -X, where
# the throttle sits since cbaac7d) is shot twice per preset - throttle at rest, then throttle all the way - once from
# the bar-end camera the A1 look gate used and once from a macro camera 220 mm off the grip. The rib's own pixels are
# measured in both frames, so "the twist reads as nothing" is either true or it is not.
# Built the way scripts/app/main.gd builds it, so the render is the game's model, not a toy.
# Run windowed (headless has no framebuffer to read the image back):
#   "D:\Program Files (x86)\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" --path "D:/Projects/Engine Builder" -s res://tools/diagnostics/capture_grip_rib_t_510fb80a.gd -- <out_dir>

const OUT_DEFAULT := "res://tools/diagnostics/out/t_510fb80a"
const PRESETS := ["honda_cbr1000rrr_sp", "kawasaki_zx25r", "ducati_panigale_v4"]
const THRESH := 0.06 # luma change that counts as a moved pixel
const CROP := 200 # px, the window the rib is measured in, and the size of the control window under it
const FOV := 42.0
const MM_PER_UNIT := 100.0

var _cam: Camera3D


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := str(args[0]) if args.size() > 0 else OUT_DEFAULT
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	for preset_id in PRESETS:
		await _run(preset_id, out_dir)
		for child in get_root().get_children():
			child.free()
	quit(0)


func _run(preset_id: String, out_dir: String) -> void:
	var spec := EngineSpec.new()
	var preset: Dictionary = Presets.PRESETS[preset_id]
	for key in preset.keys():
		spec.set(key, preset[key])

	var dt := Drivetrain.new()
	get_root().add_child(dt)
	dt.build(Ground.Y, Vector3.ZERO, Vector3(0.0, 4.0, 0.0), 1.5, spec.abs_hardware(), AABB(), spec, preset_id)
	await process_frame # the nodes are only in the tree, and the camera only usable, from the next frame on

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

	_cam = Camera3D.new()
	_cam.fov = FOV
	get_root().add_child(_cam)
	_cam.current = true
	for item in [[Vector3(-35.0, 35.0, 0.0), 1.8], [Vector3(20.0, -140.0, 0.0), 0.8], [Vector3(60.0, 10.0, 0.0), 0.5]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = item[0]
		lamp.light_energy = item[1]
		get_root().add_child(lamp)

	var tube := dt.get_node("Cockpit/ThrottleGrip/ThrottleTube") as Node3D
	var rib := tube.get_node("GripRib") as MeshInstance3D
	var rib_size := (rib.mesh as BoxMesh).size
	var rib_radius := Vector2(rib.position.x, rib.position.z).length() # how far the band's own radius sits off the axis
	var rib_face := rib_radius + rib_size.x * 0.5
	var rib_back := rib_radius - rib_size.x * 0.5
	var grip_centre: Vector3 = tube.global_position + tube.global_transform.basis.y * Drivetrain.GRIP_LENGTH * 0.5
	# the band's own radial: the direction its face points at rest, so the macro camera looks straight down it
	var axis_at_rib: Vector3 = tube.to_global(Vector3(0.0, rib.position.y, 0.0))
	var facing: Vector3 = (rib.global_position - axis_at_rib).normalized()
	var aim: Vector3 = rib.global_position
	var yoke: Vector3 = (dt.get_node("Cockpit/TopYoke") as Node3D).global_position
	var centre := (yoke + grip_centre) * 0.5

	print("\n%s  (1 unit = %.0f mm; world -X = the rider's RIGHT)" % [preset_id, MM_PER_UNIT])
	print("  grip radius %.1f mm   rib radius %.1f mm   face %.1f mm   back %.1f mm  ->  %.2f mm proud, %.2f mm sunk into the grip, %.2f mm clear of the steel tube" % [
		Drivetrain.GRIP_RADIUS * 100.0, rib_radius * 100.0, rib_face * 100.0, rib_back * 100.0,
		(rib_face - Drivetrain.GRIP_RADIUS) * 100.0, (Drivetrain.GRIP_RADIUS - rib_back) * 100.0,
		(rib_back - Drivetrain.BAR_RADIUS) * 100.0])
	print("  band %.0f mm along the grip x %.0f mm long x %.0f mm across, azimuth %.0f deg off the tube's local X" % [
		rib.position.y * MM_PER_UNIT, rib_size.y * MM_PER_UNIT, rib_size.z * MM_PER_UNIT,
		rad_to_deg(atan2(rib.position.z, rib.position.x))])

	# rest, then the same frame with the rib hidden (what the rib is worth on its own), then everything in
	var rest := await _shoot_both(dt, centre, aim, facing, out_dir, preset_id, "rest", 0.0, true, false)
	var rib_rest: Vector3 = rib.global_position
	var bare := await _shoot_both(dt, centre, aim, facing, out_dir, preset_id, "hidden", 0.0, false, true)

	dt.update(0.0, 0.0, 1.0 / 60.0, 0.0, 1.0, 0.0) # throttle all the way, nothing else: 0 rpm keeps wheel and chain still
	for i in 4:
		await process_frame
	var full := await _shoot_both(dt, centre, aim, facing, out_dir, preset_id, "full", 1.0, true, false)
	var rib_full: Vector3 = rib.global_position

	print("  twist %.0f deg: the rib travels %.2f mm through the air (arc at its own radius %.2f mm), %.0f mm of grip left outboard of it" % [
		rad_to_deg(Drivetrain.THROTTLE_TWIST), rib_full.distance_to(rib_rest) * MM_PER_UNIT,
		rib_radius * Drivetrain.THROTTLE_TWIST * MM_PER_UNIT,
		(Drivetrain.GRIP_LENGTH - (absf(rib.position.y) + rib_size.y * 0.5)) * MM_PER_UNIT])
	print("  rib global rest (%.3f, %.3f, %.3f)  full (%.3f, %.3f, %.3f)" % [
		rib_rest.x, rib_rest.y, rib_rest.z, rib_full.x, rib_full.y, rib_full.z])
	for key in ["bar", "macro"]:
		print("  %s  rib on screen %.0f,%.0f -> %.0f,%.0f  (%.1f px apart)" % [key,
			rest["screens"][key].x, rest["screens"][key].y, full["screens"][key].x, full["screens"][key].y,
			(rest["screens"][key] as Vector2).distance_to(full["screens"][key])])
		_measure(key + " rest vs rib hidden", rest["images"][key], bare["images"][key], rest["screens"][key],
			rest["screens"][key], rest["dists"][key])
		_measure(key + " rest vs full throttle  ", rest["images"][key], full["images"][key], rest["screens"][key],
			full["screens"][key], rest["dists"][key])


# centre: the bar-end midpoint the A1 camera looked at, aim: the band's own rest point, facing: its radial at rest
func _shoot_both(dt: Node3D, centre: Vector3, aim: Vector3, facing: Vector3, out_dir: String, preset_id: String,
		tag: String, throttle: float, save: bool, hide_rib: bool) -> Dictionary:
	var rib_node := dt.get_node("Cockpit/ThrottleGrip/ThrottleTube/GripRib") as MeshInstance3D
	rib_node.visible = not hide_rib
	var shots := [
		["bar", centre + Vector3(-6.5, 1.4, 7.5), centre],
		["macro", aim + facing * 2.2, aim]]
	var images := {}
	var screens := {}
	var dists := {}
	for shot in shots:
		_cam.global_position = shot[1]
		_cam.look_at(shot[2], Vector3.UP)
		for i in 4:
			await process_frame
		var image := get_root().get_texture().get_image()
		var path := "%s/%s_rib_%s_%s.png" % [out_dir, preset_id, shot[0], tag]
		if save:
			var err := image.save_png(ProjectSettings.globalize_path(path))
			print("  %s %s: %s" % [shot[0], tag, ProjectSettings.globalize_path(path) + ("  saved" if err == OK else "  " + str(err))])
		images[shot[0]] = image
		screens[shot[0]] = _cam.unproject_position(rib_node.global_position)
		dists[shot[0]] = (shot[1] as Vector3).distance_to(shot[2])
	rib_node.visible = true
	return {"images": images, "screens": screens, "dists": dists}


# what changed between the two frames: the rib's own window, an equal window below it as the control, and the whole
# frame, so a lighting drift or the lever swinging cannot be mistaken for the rib
func _measure(label: String, a: Image, b: Image, at: Vector2, at_full: Vector2, dist: float) -> void:
	var size := Vector2(a.get_width(), a.get_height())
	var mm_per_px := dist * MM_PER_UNIT * 2.0 * tan(deg_to_rad(FOV * 0.5)) / size.y
	var rib_moved := _window(a, b, at)
	var control_moved := _window(a, b, at + Vector2(0.0, CROP + 40.0))
	var here := _patch(a, at) # the 60 px box the band sits in at rest
	var gone := _patch(b, at) # the same box at full twist, with the band gone from it
	var there := _patch(b, at_full) # and the box the band has moved into
	var came_from := _patch(a, at_full) # that box at rest, before the band arrived
	var whole := 0
	var samples := 0
	var y := 0
	while y < int(size.y):
		var x := 0
		while x < int(size.x):
			samples += 1
			if absf(_luma(a, x, y) - _luma(b, x, y)) > THRESH:
				whole += 1
			x += 3
		y += 3
	print("    %s camera %.2f mm/px: rib window %d of %d px moved (mean luma delta %.04f), the equal window under it %d (%.04f), whole frame %d of %d" % [
		label, mm_per_px, int(rib_moved.x), CROP * CROP, rib_moved.y, int(control_moved.x), control_moved.y,
		whole, samples])
	print("      the 40 px box the band sits in: mean luma %.3f at rest, %.3f at full (it has left it); the box it moves into: %.3f at rest, %.3f at full" % [
		here, gone, came_from, there])


# the mean luma of the 40 px box around a point: small enough to sit inside the band, which is 6 mm across
func _patch(img: Image, at: Vector2) -> float:
	var half := 20
	var x0 := int(clampf(at.x - half, 0.0, float(img.get_width() - 1)))
	var x1 := int(clampf(at.x + half, 0.0, float(img.get_width() - 1)))
	var y0 := int(clampf(at.y - half, 0.0, float(img.get_height() - 1)))
	var y1 := int(clampf(at.y + half, 0.0, float(img.get_height() - 1)))
	var sum := 0.0
	var n := 0
	for y in range(y0, y1):
		for x in range(x0, x1):
			sum += _luma(img, x, y)
			n += 1
	return sum / float(maxi(n, 1))


func _window(a: Image, b: Image, centre: Vector2) -> Vector2:
	var half := CROP * 0.5
	var x0 := int(clampf(centre.x - half, 0.0, float(a.get_width() - 1)))
	var x1 := int(clampf(centre.x + half, 0.0, float(a.get_width() - 1)))
	var y0 := int(clampf(centre.y - half, 0.0, float(a.get_height() - 1)))
	var y1 := int(clampf(centre.y + half, 0.0, float(a.get_height() - 1)))
	var moved := 0
	var sum := 0.0
	var n := 0
	for y in range(y0, y1):
		for x in range(x0, x1):
			var d := absf(_luma(a, x, y) - _luma(b, x, y))
			sum += d
			n += 1
			if d > THRESH:
				moved += 1
	return Vector2(float(moved), sum / float(maxi(n, 1)))


func _luma(img: Image, x: int, y: int) -> float:
	var p := img.get_pixel(x, y)
	return 0.299 * p.r + 0.587 * p.g + 0.114 * p.b
