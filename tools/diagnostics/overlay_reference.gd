extends SceneTree

# Orthographic side render of a preset, for overlay_reference.py. Prints where the anchor points land, in pixels.
#   godot --path . -s tools/diagnostics/overlay_reference.gd -- <preset> <out.png> <right|left|front|rear> <front|pivot|head> [swingarm] [top] [frame]

const SWINGARM_PARTS := ["Swingarm", "Axle", "ChainSlider"]
const FRAME_PARTS := ["Frame", "HeadTube", "PivotPlate", "SeatRail", "Subframe"]
const Seat := preload("res://scripts/model/bike/seat.gd")
const Frames := preload("res://scripts/model/bike/frames.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	await process_frame
	var spec := EngineSpec.new()
	for key in Presets.PRESETS[args[0]].keys():
		spec.set(key, Presets.PRESETS[args[0]][key])
	# built as the app does it: the frame's width and mounts come off the engine
	var m := EngineModel.new()
	root.add_child(m)
	m.build(spec, args[0])
	var tank := FuelTankModel.new()
	root.add_child(tank)
	tank.set_capacity(spec.fuel_capacity_l)
	tank.place(m.highest_y() + 0.4, (m.crank_position().z + m.throttle_position().z) * 0.5, spec.tank_back_mm)
	var b: AABB = m.chassis_envelope()
	var dt := Drivetrain.new()
	root.add_child(dt)
	dt.airbox = m.intake_envelope()
	dt.tank_box = Seat.tank_box(tank)
	dt.tank_paint = Seat.tank_paint(tank)
	dt.engine_boxes = Frames.engine_boxes(m)
	tank.fit_zx25r(m.intake_envelope())
	dt.build(Ground.Y, GearboxModel.countershaft_position(m.crank_position(), spec), tank.outlet_position(),
		maxf(0.85, maxf(absf(b.position.x), absf(b.end.x)) + 0.25), spec.abs_hardware(), b, spec, args[0])
	m.visible = false
	tank.visible = false
	var rear: Vector3 = dt.rear_axle
	var front: Vector3 = dt._front_wheel.global_position
	var pivot: Vector3 = (dt.get_node("Chassis/SwingarmPivot") as Node3D).global_position
	# the steering head, at the height the frame members end on it
	var head := BikeForks.steer_point(dt, -0.24)
	var near := rear
	var far := pivot if args[3] == "pivot" else front
	if args[3] == "head": # a bare frame: its two certain points
		near = pivot
		far = head
	var only_arm := args.has("swingarm")
	if only_arm:
		for node in dt.get_children():
			if node is Node3D and node.name != "Chassis":
				node.visible = false
		for node in dt.get_node("Chassis").get_children():
			node.visible = SWINGARM_PARTS.any(func(p): return str(node.name).begins_with(p))
	if args.has("frame"):
		for node in dt.get_children():
			if node is Node3D and node.name != "Chassis":
				node.visible = false
		for node in dt.get_node("Chassis").get_children():
			node.visible = FRAME_PARTS.any(func(p): return str(node.name).begins_with(p))

	root.size = Vector2i(1600, 900)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var mid := (near + far) * 0.5
	cam.size = near.distance_to(far) * {"front": 0.9 if args.has("frame") else 0.65, "pivot": 0.9, "head": 1.4}[args[3]]
	root.add_child(cam)
	var side := -1.0 if args[2] == "right" else 1.0 # seen from -X the front (+Z) is on the right
	if args.has("top"): # from above, front on the same side of the picture as in the side view
		cam.look_at_from_position(mid + Vector3(0.0, 40.0, 0.0), mid, Vector3(-side, 0.0, 0.0))
	elif args[2] == "front" or args[2] == "rear":
		cam.look_at_from_position(mid + Vector3(0.0, 0.0, 40.0 if args[2] == "front" else -40.0), mid)
	else:
		cam.look_at_from_position(mid + Vector3(side * 40.0, 0.0, 0.0), mid)
	cam.current = true
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.7, side * PI * 0.35, 0.0)
	root.add_child(light)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(1, 1, 1)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.5)
	root.add_child(env)
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png(args[1])
	var anchors := [["rear", rear], ["front", front], ["pivot", pivot], ["head", head]]
	for part in ["Chassis/AxleHousing1", "Chassis/AxleHousing-1"]: # the arm's own end, off the centreline
		if dt.has_node(part):
			anchors.append(["hub", (dt.get_node(part) as Node3D).global_position])
			break
	for pair in anchors:
		var px := cam.unproject_position(pair[1])
		print("ANCHOR %s %.1f %.1f" % [pair[0], px.x, px.y])
	quit()
