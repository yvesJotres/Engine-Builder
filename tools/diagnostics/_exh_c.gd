extends SceneTree
const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")
func _init() -> void:
	await process_frame
	var first := true
	for id in ["kawasaki_h2r", "yamaha_mt07", "i6_bike", "honda_v3r900"]:
		var built: Dictionary = await Scene.build(self, id)
		var world: Node3D = built.world
		var we := WorldEnvironment.new()
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.09, 0.1, 0.12)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.6, 0.63, 0.7)
		we.environment = env
		world.add_child(we)
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = Vector3(-50, 35, 0)
		world.add_child(lamp)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		world.add_child(cam)
		cam.current = true
		for child in world.get_children():
			if child is Node3D and child != built.exhaust and child != cam and not child is Light3D:
				child.visible = false
		var at := Vector3.ZERO
		for p in built.layout.pipes:
			if p.kind == "collector":
				at = p.pts[0]
		var views := [["top", Vector3(0, 30, 0), Vector3.BACK], ["side", Vector3(-30, 0, 0), Vector3.UP], ["quarter", Vector3(-18, 16, 14), Vector3.UP]]
		for v in views:
			cam.size = 6.0
			cam.look_at_from_position(at + v[1], at, v[2])
			for i in 3:
				await process_frame
			root.get_texture().get_image().save_png("res://tmp/exh_refs/c_%s_%s.png" % [id, v[0]])
		world.free()
	quit()
