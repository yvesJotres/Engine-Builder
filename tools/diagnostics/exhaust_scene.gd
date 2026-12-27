extends RefCounted

# Builds one vehicle's engine, running gear and exhaust the way main.gd does, for exhaust_audit.gd and the exhaust flow test.

const ExhaustMounts := preload("res://scripts/model/pipe/exhaust_mounts.gd")
const OUT := "res://tools/diagnostics/out/exhaust"


static func all_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in Presets.PRESETS:
		ids.append(str(id))
	ids.append_array(["i6_bike", "i6_car"])
	return ids


static func spec_for(id: String) -> EngineSpec:
	var spec := EngineSpec.new()
	var base := id
	if id == "i6_bike":
		base = "honda_cbr1000rrr_sp"
	elif id == "i6_car":
		base = "amg_m276_v6"
	for key in Presets.PRESETS[base].keys():
		spec.set(key, Presets.PRESETS[base][key])
	if id.begins_with("i6_"):
		spec.cylinders = 6
		spec.layout = "inline"
		spec.header = "stock"
	return spec


static func build(tree: SceneTree, id: String) -> Dictionary:
	var spec := spec_for(id)
	var preset_id := "" if id.begins_with("i6_") else id
	var world := Node3D.new()
	tree.root.add_child(world)
	var engine := EngineModel.new()
	world.add_child(engine)
	engine.build(spec, preset_id)
	var out := {"world": world, "spec": spec, "engine": engine, "car": null, "drivetrain": null, "tank": null}
	if spec.vehicle_type == "car":
		var car := CarModel.new()
		world.add_child(car)
		car.build(spec, Ground.Y, engine)
		out.car = car
		out.layout = ExhaustLayout.build(spec, engine.exhaust_ports(), engine.crank_position(), Ground.Y, car.rear_axle,
			engine.exhaust_port_directions(), 0.0, car)
	else:
		var tank := FuelTankModel.new()
		world.add_child(tank)
		tank.place(engine.highest_y() + 0.4, (engine.crank_position().z + engine.throttle_position().z) * 0.5, spec.tank_back_mm)
		var bounds: AABB = engine.chassis_envelope()
		var half_width := maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25)
		var dt := Drivetrain.new()
		world.add_child(dt)
		dt.build(Ground.Y, GearboxModel.countershaft_position(engine.crank_position(), spec), tank.outlet_position(),
			half_width, spec.abs_hardware(), bounds, spec, preset_id)
		out.drivetrain = dt
		out.tank = tank
		out.layout = ExhaustLayout.build(spec, engine.exhaust_ports(), engine.crank_position(), Ground.Y, dt.rear_axle,
			engine.exhaust_port_directions(), dt._rear_axle_span)
	engine.place_boost_on_exhaust(out.layout)
	var exhaust := Exhaust.new()
	world.add_child(exhaust)
	exhaust.build(out.layout)
	if out.drivetrain != null:
		ExhaustMounts.attach(exhaust, out.layout, out.drivetrain, preset_id)
	out.exhaust = exhaust
	await tree.process_frame
	await tree.process_frame
	return out


static func clips(built: Dictionary) -> Dictionary:
	if built.drivetrain == null:
		return {}
	var tank_bounds := AABB()
	var tank_node := built.drivetrain.get_node_or_null("Chassis/Tank") as Node3D
	if tank_node != null:
		var first := true
		for mi in tank_node.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh != null:
				var box: AABB = mi.global_transform * mi.mesh.get_aabb()
				tank_bounds = box if first else tank_bounds.merge(box)
				first = false
	return ExhaustClearance.check(built.drivetrain, built.engine, tank_bounds, built.layout)["worst"]


# Side, top, rear quarter with the bike solid; the same three with everything but the exhaust left out.
static func shoot(tree: SceneTree, built: Dictionary, name: String) -> void:
	var world: Node3D = built.world
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.1, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.78, 0.85)
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-40.0, 50.0, 0.0)
	world.add_child(lamp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	world.add_child(cam)
	cam.current = true
	if built.car != null:
		built.car.set_shell_visible(false)
	var bounds := AABB()
	var first := true
	for pipe in built.layout.pipes:
		for p in pipe.pts:
			bounds = AABB(p, Vector3.ZERO) if first else bounds.expand(p)
			first = false
	var centre := bounds.get_center()
	var size := maxf(bounds.size.length() * 0.85, 8.0)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for solo in [false, true]:
		for child in world.get_children():
			if child is Node3D and child != built.exhaust and child != cam and not child is Light3D:
				child.visible = not solo
		for view in [["side", Vector3(-60, 0, 0), Vector3.UP], ["top", Vector3(0, 60, 0), Vector3.BACK],
				["rear", Vector3(-35, 25, -45), Vector3.UP]]:
			cam.size = size
			cam.look_at_from_position(centre + view[1], centre, view[2])
			for i in 3:
				await tree.process_frame
			tree.root.get_texture().get_image().save_png(ProjectSettings.globalize_path(
				"%s/%s_%s%s.png" % [OUT, name, view[0], "_solo" if solo else ""]))
