extends SceneTree

# Orthographic side render of only the R6 exhaust, with the rear and front axle pixel anchors for the photo overlay.
# Run: godot --path . -s tools/diagnostics/overlay_r6_exhaust.gd

const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")
const OUT := "res://tools/diagnostics/out/r6_exhaust_solo_side.png"


func _init() -> void:
	await process_frame
	var built: Dictionary = await Scene.build(self, "yamaha_yzf_r6")
	var world: Node3D = built.world
	for child in world.get_children():
		if child is Node3D and child != built.exhaust:
			child.visible = false
	root.size = Vector2i(1600, 900)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 18.0
	world.add_child(cam)
	var dt: Drivetrain = built.drivetrain
	var mid := (dt.rear_axle + dt.front_axle) * 0.5 + Vector3(0.6, 0.55, 0.0)
	cam.look_at_from_position(mid + Vector3(-60.0, 0.0, 0.0), mid, Vector3.UP)
	cam.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 60, 0)
	world.add_child(light)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(1, 1, 1)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.8)
	world.add_child(env)
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png(OUT)
	for pair in [["rear", dt.rear_axle], ["front", dt.front_axle]]:
		var px := cam.unproject_position(pair[1])
		print("ANCHOR %s %.1f %.1f" % [pair[0], px.x, px.y])
	print("Screenshot %s" % OUT)
	quit()
