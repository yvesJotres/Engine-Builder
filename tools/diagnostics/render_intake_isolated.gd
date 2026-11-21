extends SceneTree

# Isolated intake capture: the head, the head's intake port, the runner and bend joints, throttle bodies, injector, stack and
# valves of one preset, everything else hidden, so a floating, clipped or mismatched part shows. Also prints the numbers
# the picture should agree with: port radius against the physics runner area, and each joint's end against the next part.
# Needs a window (not --headless). Run: godot --path . -s res://tools/diagnostics/render_intake_isolated.gd -- <preset>...
const KEEP_PREFIX := ["HeadCover", "IntakePortJoint", "IntakeBendJoint", "ThrottleBody", "InlineCylinderHead", "Valve"]


func _keep(node: Node) -> bool:
	if node.has_meta("intake"):
		return true
	for p in KEEP_PREFIX:
		if String(node.name).begins_with(p):
			return true
	return false


func _init() -> void:
	var world := Node3D.new()
	root.add_child.call_deferred(world)
	await process_frame
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.08, 0.09, 0.11)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.75, 0.78, 0.82)
	environment.environment.ambient_light_energy = 0.8
	world.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, -35, 0)
	light.light_energy = 1.4
	world.add_child(light)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	world.add_child(camera)
	var ids: Array = Array(OS.get_cmdline_user_args())
	if ids.is_empty():
		ids = ["honda_cbr1000rrr_sp"]
	for id in ids:
		var spec := EngineSpec.new()
		for key in Presets.PRESETS[id]:
			spec.set(key, Presets.PRESETS[id][key])
		var model := EngineModel.new()
		world.add_child(model)
		model.build(spec, id)
		model.set_assembled_view(false)
		model.update_crank(60.0)
		var hidden := 0
		for bank in model._banks:
			for child in bank.get_children():
				if child is Node3D and not _keep(child):
					child.visible = false
					hidden += 1
		for child in model.get_children():
			if child is Node3D and not child.name.begins_with("Bank") and not _keep(child):
				child.visible = false
				hidden += 1
		var port_r := sqrt(Cylinder.runner_area_of(spec) / PI) * Units.M_TO_SCENE
		print("%s: runner bore %.1f mm (physics area %.2f cm2), drawn port radius %.3f scene units, %d other parts hidden" % [
			id, spec.runner_bore_mm, Cylinder.runner_area_of(spec) * 1.0e4, port_r, hidden])
		for i in spec.cylinders:
			var bank: Node3D = model._banks[i]
			if not bank.has_node("IntakePortJoint%d" % i):
				continue
			var joint: Node3D = bank.get_node("IntakePortJoint%d" % i)
			var body: Node3D = bank.get_node("ThrottleBody%d" % i)
			var gap: float = (joint.get_meta("end") as Vector3).distance_to(body.position)
			print("  cylinder %d: stub end to throttle body centre %.3f scene units (body length %.3f)" % [i, gap, body.get_meta("length")])
		# stack mouths against each other: they must not overlap, or the drawn intakes clip through one another
		var mouth_r: float = spec.throttle_bore_mm * 0.5 * Units.MM_TO_SCENE * IntakeModel.STACK_FLARE
		var tightest := 1.0e9
		for i in model._intake_mouths.size() - 1:
			tightest = minf(tightest, (model._intake_mouths[i] as Vector3).distance_to(model._intake_mouths[i + 1]) - 2.0 * mouth_r)
		if model._intake_mouths.size() > 1:
			print("  tightest clearance between neighbouring stack mouths: %.3f scene units (negative = overlap)" % tightest)
		var centre := Vector3.ZERO
		for body in model._throttle_bodies:
			centre += (body as Node3D).global_position
		centre /= maxf(float(model._throttle_bodies.size()), 1.0)
		camera.size = 4.5 + 0.6 * float(model._throttle_bodies.size())
		for view in [["side", Vector3(9, 3, 0.5)], ["three_quarter", Vector3(5, 4, 7)]]:
			camera.look_at_from_position(centre + view[1], centre)
			for i in 10:
				await process_frame
			var path := ProjectSettings.globalize_path("res://tools/diagnostics/out/intake_%s_%s.png" % [id, view[0]])
			print("CAPTURE %s status=%d" % [path, root.get_texture().get_image().save_png(path)])
		model.queue_free()
		await process_frame
	quit()
