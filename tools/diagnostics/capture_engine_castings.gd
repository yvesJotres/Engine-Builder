extends SceneTree

# Renders the engine with its clutch and gearbox from fixed cameras, assembled and inspection view, so changes to the castings
# (crankcase, covers, sump, block, head) can be compared before and after from the same angles.
# Run windowed (headless has no framebuffer):
#   godot --path . -s res://tools/diagnostics/capture_engine_castings.gd -- honda_cbr250rr before
# Writes tools/diagnostics/out/castings/<preset>_<tag>_<view>_<assembled|inspection>.png.

const OUT_DIR := "res://tools/diagnostics/out/castings"
const VIEWS := [
	{"name": "clutch_side", "dir": Vector3(-1.0, 0.45, 0.8)},
	{"name": "alternator_side", "dir": Vector3(1.0, 0.45, 0.8)},
	{"name": "front", "dir": Vector3(0.0, 0.25, 1.0)},
	{"name": "underside", "dir": Vector3(-0.5, -1.0, 0.6)},
]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var preset: String = args[0] if args.size() > 0 else "honda_cbr250rr"
	var tag: String = args[1] if args.size() > 1 else "after"
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[preset].keys():
		spec.set(key, Presets.PRESETS[preset][key])
	var model := EngineModel.new()
	get_root().add_child(model)
	model.build(spec, preset)
	var clutch := Clutch.new()
	get_root().add_child(clutch)
	var gearbox := GearboxModel.new()
	get_root().add_child(gearbox)
	var primary_x := model.primary_gear_x()
	clutch.build(model.crank_position(), spec, primary_x)
	gearbox.build(model.crank_position(), spec, primary_x, NAN, true)
	await process_frame

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.08, 0.09, 0.11)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.7)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var world := WorldEnvironment.new()
	world.environment = env
	get_root().add_child(world)
	var cam := Camera3D.new()
	cam.fov = 40.0
	get_root().add_child(cam)
	cam.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40.0, 35.0, 0.0)
	light.light_energy = 1.4
	get_root().add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(20.0, -135.0, 0.0)
	fill.light_energy = 0.6
	get_root().add_child(fill)

	var box := _aabb(model)
	box = box.merge(_aabb(clutch)).merge(_aabb(gearbox))
	print("engine+clutch+gearbox bounds: ", box)
	var target := box.get_center()
	var radius := box.size.length() * 0.5
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	for assembled in [true, false]:
		model.set_assembled_view(assembled)
		gearbox.set_case_visible(assembled)
		clutch.set_cover_assembled(assembled)
		for view in VIEWS:
			var dir := (view["dir"] as Vector3).normalized()
			var dist := radius / tan(deg_to_rad(cam.fov * 0.5)) * 1.05
			cam.look_at_from_position(target + dir * dist, target, Vector3.UP if absf(dir.y) < 0.95 else Vector3.FORWARD)
			for i in 4:
				await process_frame
			var path := ProjectSettings.globalize_path("%s/%s_%s_%s_%s.png" % [OUT_DIR, preset, tag, view["name"], "assembled" if assembled else "inspection"])
			get_root().get_texture().get_image().save_png(path)
			print("saved ", path)
	quit(0)


func _aabb(node: Node) -> AABB:
	var box := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		var b := m.global_transform * m.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box
