extends SceneTree

# Renders a preset's bodywork in the real game scene from fixed angles, and prints the anchors the authored parts have to fit.
# Run windowed: godot --path . -s res://tools/diagnostics/capture_bodywork.gd -- yamaha_yzf_r1m [suffix] [--dump] [--close]

const OUT := "res://tools/diagnostics/out/"
# name: [direction from the bike to the camera, orthographic size in scene units, or 0 for perspective]
const SHOTS := {"left": [Vector3(1, 0, 0), 14.0], "right": [Vector3(-1, 0, 0), 14.0], "front": [Vector3(0, 0, 1), 13.0], "rear": [Vector3(0, 0, -1), 13.0],
	"top": [Vector3(0, 1, 0.0001), 14.0], "front34": [Vector3(0.75, 0.3, 1.0), 0.0], "rear34": [Vector3(-0.8, 0.4, -1.0), 0.0]}
# With --close, these instead: [direction, what the camera looks at (game coordinates relative to the front axle), distance]
const CLOSE := {"nose": [Vector3(0.45, 0.12, 1.0), Vector3(0, 4.8, 0.0), 14.0], "cowl": [Vector3(1.0, 0.1, 0.25), Vector3(1.5, 4.0, -2.2), 14.0],
	"tank": [Vector3(0.8, 0.75, 0.1), Vector3(0, 5.6, -5.6), 12.0], "tail": [Vector3(0.7, 0.35, -1.0), Vector3(0, 5.6, -13.0), 13.0]}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var id: String = args[0] if not args.is_empty() else "yamaha_yzf_r1m"
	var suffix: String = args[1] if args.size() > 1 and not args[1].begins_with("--") else ""
	RenderingServer.render_loop_enabled = false # nothing is drawn until the shots, which makes a software renderer several times faster
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child.call_deferred(main)
	await process_frame
	var index: int = main._panel._preset_ids.find(id)
	if index < 0:
		push_error("no preset " + id)
		quit(1)
		return
	main._panel._preset_button.select(index)
	main._panel._on_preset_selected(index)
	main.flush_rebuild()
	for i in 3:
		await process_frame
	var bike: Drivetrain = main._drivetrain
	if args.has("--dump"):
		_dump(main, bike)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	for layer in main.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	for item in main.find_children("*", "Control", true, false):
		if not item.get_parent() is Control:
			item.visible = false
	var rear: Vector3 = bike.rear_axle
	var front: Vector3 = bike.front_axle
	var target := bike.to_global(Vector3(0.0, rear.y + 2.6, (rear.z + front.z) * 0.5))
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	if args.has("--close"):
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = 32.0
		for shot: String in CLOSE:
			var at := bike.to_global(front + CLOSE[shot][1])
			camera.look_at_from_position(at + CLOSE[shot][0].normalized() * CLOSE[shot][2], at)
			await _shoot(id, suffix, shot)
		quit(0)
		return
	for shot: String in SHOTS:
		var dir: Vector3 = SHOTS[shot][0].normalized()
		var size: float = SHOTS[shot][1]
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL if size > 0.0 else Camera3D.PROJECTION_PERSPECTIVE
		if size > 0.0:
			camera.size = size
		else:
			camera.fov = 28.0
		var up := Vector3.UP if absf(dir.y) < 0.9 else Vector3(1, 0, 0)
		camera.look_at_from_position(target + dir * (34.0 if size == 0.0 else 30.0), target, up)
		await _shoot(id, suffix, shot)
	quit(0)


func _shoot(id: String, suffix: String, shot: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("%sbody_%s%s_%s.png" % [OUT, id, suffix, shot]))


func _dump(main: Node, bike: Drivetrain) -> void:
	print("rear axle %s r %.3f | front axle %s r %.3f half %.3f | head %s | ground %.3f" % [bike.rear_axle, bike._rear_tire_radius, bike.front_axle, bike._front_tire_radius, bike._front_half, bike._head, Ground.Y])
	print("outlet %s | tank box %s | airbox %s | seat y %.3f front %.3f tip %.3f" % [main._tank.outlet_position(), bike.tank_box, bike.airbox, bike.seat.y, bike.seat.front, bike.seat.tip])
	print("tank pos %s scale %s size %s" % [main._tank.position, main._tank.scale, main._tank.size])
	for root_node: Node3D in [main._model, bike, main._exhaust, main._tank, main._clutch, main._gearbox]:
		var boxes := {}
		for node in root_node.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi.mesh == null or not mi.is_visible_in_tree():
				continue
			var key := str(root_node.get_path_to(mi))
			boxes[key] = mi.global_transform * mi.get_aabb()
		for key: String in boxes:
			var b: AABB = boxes[key]
			if absf(b.position.x) > 0.6 or absf(b.end.x) > 0.6 or b.size.length() > 1.2:
				print("BOX %s/%s x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f" % [root_node.name, key, b.position.x, b.end.x, b.position.y, b.end.y, b.position.z, b.end.z])
