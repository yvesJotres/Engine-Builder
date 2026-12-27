extends SceneTree

# Orthographic side render of the R6 exhaust with each functional group in a flat colour, for the coloured
# photo overlay. Run: godot --path . -s tools/diagnostics/overlay_r6_colored.gd

const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")
const OUT := "res://tools/diagnostics/out/r6_exhaust_colored_side.png"

# The overlay reads like Claude's coloured part overlays: one colour per functional group.
const COLORS := {
	"header": Color(0.84, 0.18, 0.16),
	"secondary": Color(1.0, 0.52, 0.12),
	"catalyst": Color(0.15, 0.48, 0.88),
	"exup": Color(0.55, 0.28, 0.78),
	"silencer": Color(0.18, 0.68, 0.32),
	"mount": Color(0.94, 0.78, 0.10),
	"sensor": Color(0.90, 0.35, 0.70),
	"clamp": Color(0.55, 0.55, 0.58),
}


func _init() -> void:
	await process_frame
	var built: Dictionary = await Scene.build(self, "yamaha_yzf_r6")
	var world: Node3D = built.world
	var exhaust: Node3D = built.exhaust
	for child in world.get_children():
		if child is Node3D and child != exhaust:
			child.visible = false
	_paint(exhaust, "header")
	root.size = Vector2i(1600, 900)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 18.0
	world.add_child(cam)
	var dt: Drivetrain = built.drivetrain
	var mid := (dt.rear_axle + dt.front_axle) * 0.5 + Vector3(0.6, 0.55, 0.0)
	cam.look_at_from_position(mid + Vector3(-60.0, 0.0, 0.0), mid, Vector3.UP)
	cam.current = true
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


func _paint(node: Node3D, inherited: String) -> void:
	var group := _group(node.name, inherited)
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = _material(group)
	for child in node.get_children():
		if child is Node3D:
			_paint(child, group)


func _group(name: String, inherited: String) -> String:
	if name.begins_with("Pipe_primary") or name.begins_with("HeaderBalancePipe") or name.begins_with("Flange_") \
			or name.begins_with("R6HeaderFlange"):
		return "header"
	if name.begins_with("Pipe_secondary") or name.begins_with("Joint_"):
		return "secondary"
	if name.begins_with("Pipe_catalyst") or name.begins_with("R6Catalyst"):
		return "catalyst"
	if name.begins_with("Pipe_collector") or name.begins_with("R6Valve") or name.begins_with("R6Exup"):
		return "exup"
	if name.begins_with("R6SilencerHanger") or name.begins_with("R6BoxMount") or name.begins_with("MufflerHanger"):
		return "mount"
	if name.begins_with("Pipe_muffler") or name.begins_with("Pipe_tailpipe") or name.begins_with("R6Silencer") \
			or name.begins_with("R6Shield") or name.begins_with("Muffler"):
		return "silencer"
	if name.begins_with("LambdaBoss") or name.begins_with("Sensor"):
		return "sensor"
	if name.begins_with("R6BoxRubber"):
		return "clamp"
	return inherited


func _material(group: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COLORS.get(group, COLORS["clamp"])
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat
