extends SceneTree

# Placement editor evidence shots (t_3342ec92): the same bike, automatic layout vs a placed collector and
# muffler, framed identically so the two differ only by the placement. The placements are SEEDED FROM THE
# REAL SCENE'S AUTOMATIC POINTS (the same seed the editor uses for a first keypress) and nudged a few
# centimetres — the physics sweep's dyno-frame anchors are not portable to a banked V4's real ports, so an
# honest custom placement is "the auto point plus a handful of keystrokes". Consumes only the physics API:
# ExhaustLayout.build + Exhaust.build + anchor_report — exactly what F7 editing drives live.
# Run windowed (headless has no framebuffer):
#   godot --path . -s res://tools/diagnostics/capture_placement.gd

const OUT_DIR := "res://tools/diagnostics/out"
# metres from the automatic point, per part and per bike: a visibly custom but gentle route. The twin's
# primaries are short, so pushing its collector FORWARD bends them tighter than the automatic design and the
# gate (correctly) refuses it — the twin is nudged rearward instead. Both bikes' shots verdict-report themselves
# below, so what is on screen is what the physics said.
const NUDGE := {
	"ducati_panigale_v4": {"collector": Vector3(-0.03, -0.03, 0.05), "muffler": Vector3(-0.05, 0.02, -0.07)},
	"honda_cbr250rr_2020": {"collector": Vector3(-0.03, 0.0, -0.06), "muffler": Vector3(-0.04, 0.02, -0.06)},
}
const IDS := ["ducati_panigale_v4", "honda_cbr250rr_2020"]
static var DEFAULT_AXIS := {"collector": Vector3(0.0, 0.0, -1.0), "muffler": Vector3(0.0, 0.14, -1.0).normalized()}


func _init() -> void:
	for id in IDS:
		await _pair(id)
	print("capture_placement: done")
	quit(0)


func _pair(id: String) -> void:
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[id].keys():
		spec.set(key, Presets.PRESETS[id][key])
	var model := EngineModel.new()
	model.name = "Engine"
	root.add_child(model)
	await model.build(spec)
	var exhaust := Exhaust.new()
	exhaust.name = "Exhaust"
	root.add_child(exhaust)

	var axle := Vector3(0.0, 3.0, -5.95)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.1, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.75, 0.82)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var world := WorldEnvironment.new()
	world.environment = env
	root.add_child(world)
	var cam := Camera3D.new()
	cam.fov = 34.0
	root.add_child(cam)
	cam.current = true
	for item in [[Vector3(-32, 42, 0), 1.9], [Vector3(24, -135, 10), 0.8], [Vector3(70, 8, -20), 0.5]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = item[0]
		lamp.light_energy = item[1]
		root.add_child(lamp)

	var crank := model.crank_position()
	var auto_layout := _build(spec, model, crank, axle)
	exhaust.build(auto_layout, null)
	await process_frame

	# frame from the auto layout so both shots share the camera
	var lo := crank
	var hi := crank
	for pipe in auto_layout.pipes:
		for p in pipe.pts:
			lo = lo.min(p)
			hi = hi.max(p)
	var mid := (lo + hi) * 0.5
	var span: float = lo.distance_to(hi)
	var eye := mid + Vector3(-span * 0.85, span * 0.45, span * 0.7)
	await _shoot(cam, eye, mid, "%s/placement_%s_auto.png" % [OUT_DIR, id])

	# the editor's own seed + nudge -> anchors (this is what a handful of keypresses produces)
	var anchors := {}
	for part in ["collector", "muffler"]:
		var pos: Vector3 = ExhaustPlacement.auto_position_m(auto_layout, part, crank) + NUDGE[id][part]
		ExhaustPlacement.set_anchor(anchors, part, pos, DEFAULT_AXIS[part])
	spec.exhaust_anchors = anchors
	var placed_layout := _build(spec, model, crank, axle)
	exhaust.build(placed_layout, null)
	await process_frame
	await _shoot(cam, eye, mid, "%s/placement_%s_placed.png" % [OUT_DIR, id])
	print("%s: anchors %s" % [id, JSON.stringify(anchors)])
	print("%s: verdict: %s" % [id, ExhaustPlacement.verdict_text(placed_layout.anchor_report)])

	for c in root.get_children():
		c.free() # next preset starts from a clean tree


func _build(spec: EngineSpec, model: EngineModel, crank: Vector3, axle: Vector3) -> ExhaustLayout:
	return ExhaustLayout.build(spec, model.exhaust_ports(), crank, Ground.Y, axle,
		model.exhaust_port_directions())


func _shoot(cam: Camera3D, eye: Vector3, target: Vector3, path: String) -> void:
	cam.global_position = eye
	cam.look_at(target, Vector3.UP)
	for i in 3:
		await process_frame
	var image := root.get_texture().get_image()
	var err := image.save_png(ProjectSettings.globalize_path(path))
	print("%s: %s" % [path, "saved" if err == OK else str(err)])
