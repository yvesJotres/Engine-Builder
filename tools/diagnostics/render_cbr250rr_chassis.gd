extends SceneTree

# Bare CBR250RR chassis from the right/front three-quarter, for the press-kit frame/swingarm CG comparison.
# Run: godot --path . -s tools/diagnostics/render_cbr250rr_chassis.gd

const Seat := preload("res://scripts/model/bike/seat.gd")
const Frames := preload("res://scripts/model/bike/frames.gd")
const OUT := "res://tools/diagnostics/out/cbr250rr_chassis_34_right.png"


func _init() -> void:
	await process_frame
	var spec := EngineSpec.new()
	for key in Presets.PRESETS["honda_cbr250rr"]:
		spec.set(key, Presets.PRESETS["honda_cbr250rr"][key])
	var engine := EngineModel.new()
	root.add_child(engine)
	engine.build(spec, "honda_cbr250rr")
	var tank := FuelTankModel.new()
	root.add_child(tank)
	tank.set_capacity(spec.fuel_capacity_l)
	tank.place(engine.highest_y() + 0.4, (engine.crank_position().z + engine.throttle_position().z) * 0.5, spec.tank_back_mm)
	var bounds: AABB = engine.chassis_envelope()
	var dt := Drivetrain.new()
	root.add_child(dt)
	dt.airbox = engine.intake_envelope()
	dt.tank_box = Seat.tank_box(tank)
	dt.tank_paint = Seat.tank_paint(tank)
	dt.engine_boxes = Frames.engine_boxes(engine)
	tank.fit_zx25r(engine.intake_envelope())
	dt.build(Ground.Y, GearboxModel.countershaft_position(engine.crank_position(), spec), tank.outlet_position(),
		maxf(0.85, maxf(absf(bounds.position.x), absf(bounds.end.x)) + 0.25), spec.abs_hardware(), bounds, spec, "honda_cbr250rr")
	engine.visible = false
	tank.visible = false
	for node in dt.get_children():
		if node is Node3D and node.name != "Chassis":
			node.visible = false
	var chassis := dt.get_node("Chassis")
	var shown := ["Frame", "HeadTube", "SeatRail", "Subframe", "Swingarm", "ChainSlider", "AxleHousing", "AxlePlate",
		"AxleAdjuster", "PivotNut", "PivotCollar"]
	for node in chassis.get_children():
		node.visible = shown.any(func(prefix: String) -> bool: return str(node.name).begins_with(prefix))
	var pivot := (chassis.get_node("SwingarmPivot") as Node3D).global_position
	var target := pivot + Vector3(0.0, 0.75, 0.15)
	root.size = Vector2i(1600, 900)
	var cam := Camera3D.new()
	cam.fov = 32.0
	root.add_child(cam)
	cam.look_at_from_position(target + Vector3(-15.5, 7.0, 11.5), target)
	cam.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, 35, 0)
	root.add_child(light)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-25, -60, 0)
	key.light_energy = 0.35
	root.add_child(key)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(1, 1, 1)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.76, 0.78)
	env.environment.ambient_light_energy = 1.0
	root.add_child(env)
	for i in 8:
		await process_frame
	root.get_texture().get_image().save_png(OUT)
	print("Screenshot %s" % OUT)
	quit()
