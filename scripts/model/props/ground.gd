class_name Ground
extends MeshInstance3D

const Y := -2.0
const FLOOR_LAYER := 1 << 18
const Wear := preload("res://scripts/model/wear.gd")
const Cell := preload("res://scripts/model/props/dyno_cell.gd")
const GarageRoom := preload("res://scripts/model/props/garage_room.gd")

var surface := ShaderMaterial.new()
var reflection: SubViewport
var eye: Camera3D
var source: Camera3D
var atmosphere: ColorRect
var dust: GPUParticles3D
var environment: Environment
var high := false
var mirror_on := false
var axles := Vector2.ZERO
var on_drum := false
var last_refresh := 0
var beam: SpotLight3D
var grit: MultiMeshInstance3D
var dyno_light: SpotLight3D
var dust_motion: ParticleProcessMaterial
var dyno_light_level := 0.0
var room: Node3D

func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(100, 100)
	mesh = plane
	layers = FLOOR_LAYER
	position = Vector3(0, Y, 0)
	surface.shader = preload("res://scripts/model/props/concrete.gdshader")
	material_override = surface
	if DisplayServer.get_name() != "headless":
		surface.set_shader_parameter("aggregate", Wear.texture("floor"))
		surface.set_shader_parameter("relief", Wear.texture("floor_normal"))
	set_process(false)

func setup(env: Environment, camera: Camera3D) -> void:
	if DisplayServer.get_name() == "headless":
		return
	source = camera
	environment = env
	var panorama := ShaderMaterial.new()
	panorama.shader = preload("res://scripts/model/props/workshop.gdshader")
	var hdr := load("res://assets/workshop_2k.hdr")
	panorama.set_shader_parameter("workshop", hdr)
	panorama.set_shader_parameter("srgb_output", RenderingServer.get_current_rendering_method() == "gl_compatibility")
	env.sky = Sky.new()
	env.sky.sky_material = panorama
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("161a1b")
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bfc5c9")
	env.ambient_light_energy = 0.26
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.15
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.04
	env.glow_intensity = 0.28
	env.glow_bloom = 0.03
	env.ssao_radius = 0.65
	env.ssr_max_steps = 32
	env.volumetric_fog_density = 0.0007
	env.volumetric_fog_length = 36.0
	env.volumetric_fog_ambient_inject = 0.0
	process_priority = 10 # after the orbit camera
	room = GarageRoom.new()
	add_child(room)
	room.build(Wear.texture("floor"))
	(mesh as PlaneMesh).size = Vector2.ONE * GarageRoom.SPAN
	dyno_light = SpotLight3D.new()
	dyno_light.position = Vector3(-3.6, 12.0, 2.0)
	dyno_light.rotation_degrees = Vector3(-70.0, -45.0, 0.0)
	dyno_light.light_color = Color(0.70, 0.84, 1.0)
	dyno_light.light_energy = 0.0
	dyno_light.light_volumetric_fog_energy = 2.0
	dyno_light.spot_range = 18.0
	dyno_light.spot_angle = 30.0
	dyno_light.visible = false
	add_child(dyno_light)
	set_process(visible)

func _build_effects() -> void:
	reflection = SubViewport.new()
	reflection.render_target_update_mode = SubViewport.UPDATE_DISABLED
	reflection.disable_3d = false
	add_child(reflection)
	eye = Camera3D.new()
	eye.cull_mask = source.cull_mask & ~FLOOR_LAYER
	eye.environment = environment.duplicate()
	eye.environment.ssao_enabled = false
	eye.environment.ssr_enabled = false
	eye.environment.glow_enabled = false
	eye.environment.volumetric_fog_enabled = false
	reflection.add_child(eye)
	surface.set_shader_parameter("mirror", reflection.get_texture())
	var layer := CanvasLayer.new()
	layer.layer = -1
	add_child(layer)
	atmosphere = ColorRect.new()
	atmosphere.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atmosphere.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var post := ShaderMaterial.new()
	post.shader = preload("res://scripts/model/props/air.gdshader")
	atmosphere.material = post
	layer.add_child(atmosphere)
	beam = SpotLight3D.new()
	beam.position = Vector3(4,14,-5)
	beam.rotation_degrees = Vector3(-65,145,0)
	beam.light_color = Color(1.0,0.91,0.75)
	beam.light_energy = 3.0
	beam.light_volumetric_fog_energy = 8.0
	beam.spot_range = 19.0
	beam.spot_angle = 23.0
	add_child(beam)
	dust = GPUParticles3D.new()
	dust.layers = FLOOR_LAYER
	dust.amount = 2304
	dust.lifetime = 18.0
	dust.preprocess = 2.0
	dust.randomness = 0.8
	dust.position.y = 6.0
	dust.visibility_aabb = AABB(Vector3(-18,-10,-18),Vector3(36,20,36))
	var drift := ParticleProcessMaterial.new()
	dust_motion = drift
	drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drift.emission_box_extents = Vector3(15,5,15)
	drift.gravity = Vector3(0.014,-0.025,0.006)
	drift.scale_min = 0.25
	drift.scale_max = 1.0
	var opacity := Gradient.new()
	opacity.offsets = PackedFloat32Array([0.0, 0.12, 0.78, 1.0])
	opacity.colors = PackedColorArray([Color(1,1,1,0), Color.WHITE, Color.WHITE, Color(1,1,1,0)])
	var lifetime_fade := GradientTexture1D.new()
	lifetime_fade.gradient = opacity
	drift.color_ramp = lifetime_fade
	dust.process_material = drift
	var mote := QuadMesh.new()
	mote.size = Vector2.ONE * 0.027
	var film := StandardMaterial3D.new()
	film.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	film.vertex_color_use_as_albedo = true
	film.albedo_color = Color(1,0.92,0.73,0.28)
	var falloff := Gradient.new()
	falloff.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0)])
	var flake := GradientTexture2D.new()
	flake.gradient = falloff
	flake.width = 16
	flake.height = 16
	flake.fill = GradientTexture2D.FILL_RADIAL
	flake.fill_from = Vector2(0.5,0.5)
	flake.fill_to = Vector2(1.0,0.5)
	film.albedo_texture = flake
	mote.material = film
	dust.draw_pass_1 = mote
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)
	_scatter_grit()

# Flat flecks of grit, drawn as a single batch. Keep the roller slots clear.
func _scatter_grit() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 813
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.instance_count = 3200
	var sprite := PlaneMesh.new()
	sprite.size = Vector2.ONE
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.roughness = 0.85
	sprite.material = finish
	batch.mesh = sprite
	for i in batch.instance_count:
		var x := rng.randf_range(0.45, 14.0) * (-1 if i % 2 else 1)
		var point := Vector3(x, 0.003, rng.randf_range(-14, 14))
		var size := rng.randf_range(0.009, 0.045)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3(size, 1, size * rng.randf_range(0.24, 0.85)))
		batch.set_instance_transform(i, Transform3D(basis, point))
		batch.set_instance_color(i, Color("18191c").lerp(Color("96846c"), rng.randf()))
	grit = MultiMeshInstance3D.new()
	grit.layers = FLOOR_LAYER
	grit.multimesh = batch
	grit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grit)

func quality(enabled: bool, options: Dictionary = {}) -> void:
	if not environment:
		return
	var supported := RenderingServer.get_current_rendering_method() == "forward_plus" and visible
	var ao := int(options.get("ao", 2 if enabled else 0)) if supported else 0
	var ssr := int(options.get("ssr", 2 if enabled else 0)) if supported else 0
	environment.ssao_enabled = ao > 0
	environment.ssao_radius = 0.65
	environment.ssao_intensity = 1.1 if ao == 1 else 2.0
	environment.ssao_light_affect = 0.18 if ao == 1 else 0.32
	environment.ssr_enabled = ssr > 0
	environment.ssr_max_steps = 24 if ssr == 1 else 64
	environment.glow_enabled = supported and bool(options.get("bloom",enabled))
	environment.volumetric_fog_enabled = supported and bool(options.get("fog",enabled))
	high = enabled and supported
	mirror_on = supported and bool(options.get("mirror",enabled))
	if (high or mirror_on or environment.volumetric_fog_enabled) and not reflection:
		_build_effects()
	surface.set_shader_parameter("reflecting", mirror_on)
	set_process(visible)
	if reflection:
		atmosphere.visible = high
		beam.visible = environment.volumetric_fog_enabled
		grit.visible = high and not on_drum
		dust.emitting = high
		dust.visible = high
		if not mirror_on:
			reflection.render_target_update_mode = SubViewport.UPDATE_DISABLED

func set_dyno(active: bool, rear: float, front: float) -> void:
	axles = Vector2(rear, front)
	on_drum = active
	surface.set_shader_parameter("axles", axles)
	surface.set_shader_parameter("deck_half_size", Cell.deck_half_size(rear, front))
	surface.set_shader_parameter("dyno", active)
	if grit:
		grit.visible = high and not active

func heat(tip: Vector3, temperature: float, brake_heat: float) -> void:
	if not high:
		return
	var post := atmosphere.material as ShaderMaterial
	post.set_shader_parameter("exhaust", _plume(tip, smoothstep(100, 600, temperature)))
	var intensity := brake_heat if on_drum else 0.0
	post.set_shader_parameter("rear", _plume(Vector3(0,Y,axles.x), intensity))
	post.set_shader_parameter("front", _plume(Vector3(0,Y,axles.y), intensity))

func _plume(point: Vector3, strength: float) -> Vector4:
	if strength <= 0 or source.is_position_behind(point):
		return Vector4.ZERO
	var size := get_viewport().get_visible_rect().size
	var uv := source.unproject_position(point) / size
	return Vector4(uv.x,uv.y,clampf(1.0/source.global_position.distance_to(point),0.01,0.2),strength)

func _process(delta: float) -> void:
	var target := 1.0 if on_drum else 0.0
	dyno_light_level = move_toward(dyno_light_level, target, delta * 1.8)
	dyno_light.visible = dyno_light_level > 0.0
	dyno_light.light_energy = 1.35 * dyno_light_level
	if not high and not mirror_on:
		return
	# The cooling fan pushes the suspended dust from the front wheel toward the rear.
	dust_motion.gravity = Vector3(0.014, -0.025, lerpf(0.006, -0.10, dyno_light_level))
	if not mirror_on:
		return
	var now := Time.get_ticks_msec()
	var pose := source.global_transform
	pose.origin.y = 2.0 * Y - pose.origin.y
	pose.basis = Basis.FLIP_Y * pose.basis * Basis.FLIP_X
	if now - last_refresh < 50 and eye.global_transform.is_equal_approx(pose):
		return
	last_refresh = now
	var size := get_viewport().get_visible_rect().size
	reflection.size = Vector2i(size * minf(0.5, 640.0 / size.x))
	eye.global_transform = pose
	eye.fov = source.fov
	reflection.render_target_update_mode = SubViewport.UPDATE_ONCE
