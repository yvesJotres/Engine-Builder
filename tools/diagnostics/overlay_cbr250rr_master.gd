extends SceneTree

# Perspective-style overlay of the CBR250RR master on the OEM part photo. The two M4 cap-screw heads are circles on the
# cap plane: their centres set the alignment and their major axis (8 mm head, JIS B 1111) sets the scale. The ratio of
# the two screw-head ellipses' axes sets the camera's tilt about the bar. This is an orthographic view at that tilt; the
# OEM photo still has perspective, so the two screw heads cannot both match at once.
# Run windowed: godot --path . -s res://tools/diagnostics/overlay_cbr250rr_master.gd

const PHOTO := "res://docs/reference_images/brakes/honda_cbr250rr/mc51_front_master_ebay.jpg"
const OUT := "res://tools/diagnostics/out/cbr250rr_master_overlay.png"
const PRESET := "honda_cbr250rr"
# Ellipse fits to the two M4 screw heads (OpenCV, full-resolution photo): centre, major and minor diameter in pixels.
const SCREW_L := Vector2(641.1, 302.5)
const SCREW_R := Vector2(983.5, 544.2)
const SCREW_L_AXES := Vector2(81.55, 54.02) # major, minor
const SCREW_R_AXES := Vector2(76.79, 37.14)
const HEAD_MM := 8.0
const SHOWN := ["FrontMaster", "FrontReservoir", "FrontBrakeHoseBanjoA"]


func _init() -> void:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[PRESET]:
		spec.set(key, Presets.PRESETS[PRESET][key])
	var bike := Drivetrain.new()
	get_root().add_child(bike)
	bike.build(Ground.Y, Vector3.ZERO, Vector3(0.0, 4.0, 0.0), 1.5, spec.abs_hardware(), AABB(), spec, PRESET)
	await process_frame
	bike.update(0.0, 60.0, 1.0 / 60.0, 1.0, 1.0, 0.0)

	var photo := Image.load_from_file(ProjectSettings.globalize_path(PHOTO))
	var size := photo.get_size()
	get_root().size = size
	var layer := CanvasLayer.new()
	layer.layer = -10
	var back := TextureRect.new()
	back.texture = ImageTexture.create_from_image(photo)
	layer.add_child(back)
	get_root().add_child(layer)
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = -10
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	var world := WorldEnvironment.new()
	world.environment = env
	get_root().add_child(world)

	var tint := StandardMaterial3D.new()
	tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.albedo_color = Color(1.0, 0.15, 0.15, 0.45)
	tint.cull_mode = BaseMaterial3D.CULL_DISABLED
	for node in bike.find_children("*", "GeometryInstance3D", true, false):
		var part := node as GeometryInstance3D
		var path := str(bike.get_path_to(part))
		part.visible = SHOWN.any(func(word: String) -> bool: return path.contains(word))
		if part.visible:
			part.material_override = tint

	var left := bike.get_node("BrakeHardware/FrontReservoirScrew0") as Node3D
	var right := bike.get_node("BrakeHardware/FrontReservoirScrew1") as Node3D
	var mid: Vector3 = (left.global_position + right.global_position) * 0.5
	var inboard := (right.global_position - left.global_position).slide(Vector3.UP).normalized()
	var angle := (SCREW_R - SCREW_L).angle()
	var major_px := (SCREW_L_AXES.x + SCREW_R_AXES.x) * 0.5
	var minor_px := (SCREW_L_AXES.y + SCREW_R_AXES.y) * 0.5
	# The right (inboard) screw's major axis is within 3 degrees of the bar; the left fit is biased by the cap edge, so
	# its ellipse ratio (the local foreshortening) is the better estimate of the camera tilt.
	var tilt := acos(clampf(SCREW_R_AXES.y / SCREW_R_AXES.x, 0.0, 1.0))
	var mm_per_px := HEAD_MM / major_px
	var unit_per_px := mm_per_px * 0.01
	# The camera is above and on the forward/outboard side of the swept right bar: width direction w, tilt about the bar.
	var w := Vector3.UP.cross(inboard)
	var x0 := inboard
	var y0 := Vector3.UP * sin(tilt) - w * cos(tilt)
	var z0 := Vector3.UP * cos(tilt) + w * sin(tilt)
	var x := x0 * cos(angle) + y0 * sin(angle)
	var y := -x0 * sin(angle) + y0 * cos(angle)
	var photo_mid := (SCREW_L + SCREW_R) * 0.5
	var centre := Vector2(size) * 0.5
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size.y * unit_per_px
	cam.basis = Basis(x, y, z0)
	cam.position = mid - x * ((photo_mid.x - centre.x) * unit_per_px) - y * ((centre.y - photo_mid.y) * unit_per_px)
	cam.position += z0 * 2.0
	get_root().add_child(cam)
	cam.current = true
	for i in 4:
		await process_frame
	for path in ["BrakeHardware/BrakeHardware", "BrakeHardware/FrontMasterCylinder/Body", "BrakeHardware/FrontReservoir",
			"BrakeHardware/FrontMasterClamp", "BrakeHardware/FrontMasterPivot", "BrakeHardware/FrontMasterBanjo",
			"BrakeHardware/FrontBrakeHoseBanjoA", "BrakeHardware/FrontReservoirScrew0", "BrakeHardware/FrontReservoirScrew1"]:
		var node := bike.get_node_or_null(path) as Node3D
		if node != null:
			print("PX %-48s %s" % [path, cam.unproject_position(node.global_position)])
	var image := get_root().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/diagnostics/out"))
	var err := image.save_png(ProjectSettings.globalize_path(OUT))
	print("%s: %s" % [OUT, "saved" if err == OK else str(err)])
	print("screw separation %.1f px, model %.1f mm, photo at %.3f mm/px = %.1f mm" % [SCREW_L.distance_to(SCREW_R),
		left.global_position.distance_to(right.global_position) * 100.0, mm_per_px, SCREW_L.distance_to(SCREW_R) * mm_per_px])
	print("head major %.2f px, %.3f mm/px; ellipse ratios L %.3f R %.3f, tilt %.1f deg; bar angle %.1f deg" % [major_px, mm_per_px,
		SCREW_L_AXES.y / SCREW_L_AXES.x, SCREW_R_AXES.y / SCREW_R_AXES.x, rad_to_deg(tilt), rad_to_deg(angle)])
	quit(0)
