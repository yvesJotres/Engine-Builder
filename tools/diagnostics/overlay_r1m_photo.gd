extends SceneTree

# Lays the R1M's frame, swingarm and chain over a side photo at the photo's own resolution: "left" is the 2015 R1M, "bare"
# the right side of a 2015 R1 without its fairing, which shows the whole main spar.
# The scale and the tilt come from one published length, the 1405 mm wheelbase, between the two axle centres.
# The two are lined up at the swingarm pivot. The photos are not in the repository (docs/frame_references.md has the links).
# Run windowed:
#   godot --path . -s res://tools/diagnostics/overlay_r1m_photo.gd -- <out_dir> [tag] [left|bare|engine|wheels|front|rear|disc]

const PHOTOS := { # pixels, read off each photo: the near ends of the axles and of the pivot
	"left": {"file": "res://tmp/r1m_refs/left_side/r1m_2015_left_2015x1343.jpg", "side": 1,
		"front": Vector2(328, 948), "rear": Vector2(1648, 926), "pivot": Vector2(1110, 831)},
	"bare": {"file": "res://tmp/r1m_refs/cycleworld/cycleworld_2015-yzf-r1_gallery-08_side_bare-frame_swingarm_1600x1067.jpg", "side": -1,
		"front": Vector2(1341, 741), "rear": Vector2(263, 676), "pivot": Vector2(703, 613)},
	# the same photo with only the engine's castings over it
	"engine": {"file": "res://tmp/r1m_refs/cycleworld/cycleworld_2015-yzf-r1_gallery-08_side_bare-frame_swingarm_1600x1067.jpg", "side": -1,
		"front": Vector2(1341, 741), "rear": Vector2(263, 676), "pivot": Vector2(703, 613)},
	# circles fitted to the tyres' outer edges, so the scale is the wheels' own plane; lined up at the rear wheel's centre
	"wheels": {"file": "res://tmp/r1m_refs/left_side/r1m_2015_left_2015x1343.jpg", "side": 1,
		"front": Vector2(338.8, 938.8), "rear": Vector2(1631.7, 916.4), "pivot": Vector2(1631.7, 916.4)},
	# the same scale, lined up at the front wheel's centre and seen from the photo's own distance: `eye` is the point the
	# camera looks at squarely, `away` how far off it stands, both from how much nearer parts are drawn bigger
	"front": {"file": "res://tmp/r1m_refs/left_side/r1m_2015_left_2015x1343.jpg", "side": 1,
		"front": Vector2(338.8, 938.8), "rear": Vector2(1631.7, 916.4), "pivot": Vector2(338.8, 938.8), "eye": Vector2(1113, 181), "away": 107.0},
	# the bare R1 again, with the rear brake's parts on it
	"rear": {"file": "res://tmp/r1m_refs/cycleworld/cycleworld_2015-yzf-r1_gallery-08_side_bare-frame_swingarm_1600x1067.jpg", "side": -1,
		"front": Vector2(1341, 741), "rear": Vector2(263, 676), "pivot": Vector2(703, 613)},
	# a close-up of the same bike, scaled by its 220 mm disc and lined up at the disc's centre; `front` is only the direction
	"disc": {"file": "res://tmp/r1m_refs/cycleworld/cycleworld_2015-yzf-r1_gallery-20_rear-wheel-swingarm-chain_1600x1067.jpg", "side": -1,
		"front": Vector2(3292.2, 296.4), "rear": Vector2(772.27, 518.62), "pivot": Vector2(772.27, 518.62)},
}
const SHOWN := ["Swingarm", "PivotPlate", "PivotNut", "PivotBoss", "FrameSpar", "FrameArm", "FrameMount", "FrameFront", "FrameUpper", "FrameLower", "Seat0", "Seat1", "Tank", "Axle", "ChainSlider", "HeadTube", "Chain", "Teeth", "Rearset", "HeelGuard"]
const DISC_STOPPED := -20.9 # where the close-up's wheel stopped
const ENGINE := {"BlockEnd": Color(0.1, 0.9, 0.2, 0.4), "BlockRib": Color(1, 0, 1, 0.5), "LowerCrankcase": Color(0, 0.9, 0.9, 0.3), "OilPan": Color(1, 0.5, 0, 0.4), "SumpBowl": Color(1, 1, 0, 0.35), "WaterPumpHousing": Color(1, 0, 1, 0.4), "WaterPumpPipe": Color(0.1, 0.4, 1, 0.45), "WaterPumpHose": Color(1, 0.1, 0.1, 0.45), "OilFillerCap": Color(1, 1, 0, 0.45), "ClutchReleaseHousing": Color(0.1, 1, 0.1, 0.5), "ClutchCover": Color(1, 0.1, 0.1, 0.4), "CrankEndCover": Color(0.1, 0.4, 1, 0.45), "InlineCylinderCasting": Color(0.1, 0.9, 0.2, 0.4), "InlineCylinderHead": Color(1, 0.8, 0, 0.35), "CrankcaseCover": Color(0.8, 0.2, 1, 0.25)}
const WHEELS := ["Tyre", "Rim"]
const REAR := ["RearCaliper", "BrakeRotor", "RearReservoir", "RearMaster", "RearBrakeHose", "RearFeed", "RearHose", "ABSModule", "HeelGuard-1", "RearsetHanger-1", "Footpeg-1", "RearBrakePedal"]
const FRONT := ["Fork", "FrontCaliperLeft", "RotorLeft", "Yoke", "ClipOn", "Grip"]


func _init() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var out_dir := str(args[0]) if args.size() > 0 else "tools/diagnostics/out/r1m_overlay"
	var tag := str(args[1]) if args.size() > 1 else "now"
	var view := str(args[2]) if args.size() > 2 else "left"
	var shown: Dictionary = PHOTOS[view]
	var side: int = shown.side
	var front_px: Vector2 = shown.front
	var rear_px: Vector2 = shown.rear
	var pivot_px: Vector2 = shown.pivot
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
	model.visible = view == "engine"
	var clutch := Clutch.new()
	if view == "engine":
		get_root().add_child(clutch)
		clutch.build(model.crank_position(), spec, model.primary_gear_x())
	await process_frame
	await process_frame
	var chassis := dt.get_node("Chassis")
	var pivot: Vector3 = (chassis.get_node("SwingarmPivot") as Node3D).position
	if view == "wheels":
		pivot = dt.rear_axle
		# where the photo's wheels happen to have stopped
		dt._wheel_pivot.rotation.x = deg_to_rad(-0.4)
		dt._front_wheel.rotation.x = deg_to_rad(-0.6)
	elif view == "disc":
		pivot = dt.rear_axle
		dt._wheel_pivot.rotation.x = deg_to_rad(DISC_STOPPED)
	elif view == "front":
		pivot = dt.front_axle
		dt._front_wheel.rotation.x = deg_to_rad(-0.6)
	var mm := func(v: Vector3) -> String: return "%.0f mm behind, %.0f mm above the pivot" % [(pivot.z - v.z) * 100.0, (v.y - pivot.y) * 100.0]
	print("NUM pivot=%s counter=%s rear=%s front=%s chain_x=%.3f outer=%.3f rear_half=%.3f tyre_r=%.3f half_width=%.3f susp=%s" % [pivot, dt._front_pivot.position,
		dt.rear_axle, dt.front_axle, dt._chain_x, dt._dims.outer_face, dt._rear_half, dt._rear_tire_radius, half_width, dt._running_gear.rear_suspension])
	print("NUM rear axle %s, countershaft %s" % [mm.call(dt.rear_axle), mm.call(dt._front_pivot.position)])
	var px_mm := 1405.0 / front_px.distance_to(rear_px)
	print("NUM photo: %.4f mm per px, rear axle %.0f mm behind, %.0f mm above the pivot" % [px_mm, absf(rear_px.x - pivot_px.x) * px_mm, (pivot_px.y - rear_px.y) * px_mm])
	print("NUM head=%s front mount bolt=%s" % [BikeForks.steer_point(dt, -0.24), (chassis.get_node("FrameMountBolt1") as Node3D).position])
	for p in dt._link_points:
		if p.z > dt.rear_axle.z + 1.5 and p.z < pivot.z + 1.0:
			print("LINK u=%.0f y=%.0f" % [(pivot.z - p.z) * 100.0, (p.y - pivot.y) * 100.0])
	for node in chassis.find_children("*", "MeshInstance3D", true, false) + dt.find_children("Rearset*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.name.begins_with("Shock") or part.name.begins_with("Link") or part.name.begins_with("Rocker") or part.name.begins_with("Swingarm") or part.name.begins_with("PivotPlate") or part.name.begins_with("Frame") or part.name.begins_with("Rearset"):
			var box: AABB = part.global_transform * part.get_aabb()
			print("BOX %s x %.2f..%.2f u %.0f..%.0f y %.0f..%.0f" % [part.name, box.position.x, box.end.x, (pivot.z - box.end.z) * 100.0, (pivot.z - box.position.z) * 100.0,
				(box.position.y - pivot.y) * 100.0, (box.end.y - pivot.y) * 100.0])

	var photo := Image.load_from_file(ProjectSettings.globalize_path(shown.file))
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
	# flat, see-through colours, so the photo reads through the model
	for node in dt.find_children("*", "GeometryInstance3D", true, false):
		var part := node as GeometryInstance3D
		var path := str(dt.get_path_to(part))
		part.visible = {"wheels": WHEELS, "front": FRONT, "rear": REAR, "disc": REAR + ["Swingarm-1"]}.get(view, SHOWN).any(func(word: String) -> bool: return path.contains(word)) and (view in ["wheels", "rear", "disc"] or path.contains("-1") == (side < 0))
		var tint := StandardMaterial3D.new()
		tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tint.cull_mode = BaseMaterial3D.CULL_BACK
		tint.albedo_color = Color(1, 0.1, 0.1, 0.4) if path.contains("Swingarm") or path.contains("Rim") or path.contains("Caliper") else (Color(0.1, 0.9, 0.2, 0.4) if path.contains("Frame") or path.contains("Pivot") or path.contains("Rotor") else Color(1, 0.8, 0, 0.45))
		part.material_override = tint
	for node in model.find_children("*", "GeometryInstance3D", true, false) + clutch.find_children("*", "GeometryInstance3D", true, false):
		var part := node as GeometryInstance3D
		if not ENGINE.has(str(part.name)):
			part.transparency = 1.0 # hiding it would hide the castings under it
			continue
		var tint := StandardMaterial3D.new()
		tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tint.albedo_color = ENGINE[str(part.name)]
		part.material_override = tint
	if view == "engine":
		for node in dt.find_children("*", "GeometryInstance3D", true, false):
			(node as GeometryInstance3D).visible = false
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	get_root().add_child(cam)
	cam.current = true
	cam.size = size.y * px_mm / 100.0
	# from the rider's left the bike's front is on the picture's left: the picture's right is world -Z
	var along := Vector2(dt.front_axle.z - dt.rear_axle.z, dt.front_axle.y - dt.rear_axle.y)
	var drawn := front_px - rear_px
	var tilt := Vector2(drawn.x, -drawn.y).angle_to(Vector2(along.x * -side, along.y))
	cam.basis = Basis(Vector3(0, 0, -side), Vector3.UP, Vector3(side, 0, 0)) * Basis(Vector3.BACK, tilt)
	var off := (Vector2(size) * 0.5 - pivot_px) * px_mm / 100.0
	cam.position = pivot + cam.basis.x * off.x - cam.basis.y * off.y + Vector3(side * 20.0, 0, 0)
	if shown.has("eye"):
		var near := 1.0
		var scale := px_mm / 100.0 * near / float(shown.away)
		var eye_off: Vector2 = (shown.eye - pivot_px) * px_mm / 100.0
		cam.projection = Camera3D.PROJECTION_FRUSTUM
		cam.near = near
		cam.size = size.y * scale
		cam.frustum_offset = Vector2(size.x * 0.5 - shown.eye.x, shown.eye.y - size.y * 0.5) * scale
		cam.position = pivot + cam.basis.x * eye_off.x - cam.basis.y * eye_off.y + Vector3(side * float(shown.away), 0, 0)
	for i in 4:
		await process_frame
	DirAccess.make_dir_recursive_absolute(out_dir)
	var shot := get_root().get_texture().get_image()
	shot.save_png("%s/r1m_overlay_%s%s.png" % [out_dir, tag, "" if view == "left" else "_" + view])
	print("NUM saved %s" % str(shot.get_size()))
	quit(0)
