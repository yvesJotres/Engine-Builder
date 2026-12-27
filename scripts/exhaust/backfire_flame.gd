class_name BackfireFlame
extends Node3D

# Only cylinder events supply energy. Length, colour and particle speeds are visual estimates.
const POP_SECONDS := 0.09
const REFERENCE_J := 300.0
const MIN_RADIUS := 0.05
const MAX_RADIUS := 0.22
const LIGHT_ENERGY := 4.0

var _mesh: MeshInstance3D
var _light: OmniLight3D
var _material: ShaderMaterial
var _mouth := 0.16
var _jet := 0.0 # scene units per second
var _travel := 0.0
var _rich := 0.0
var _left := 0.0
var _radius := MIN_RADIUS
var _share := 0.0
var _throttle := 0.0
var _speed := 0.0
var _temperature := 0.0
var _phase := 0.0
var _bursts: Array[GPUParticles3D] = []

func build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 781
	var lattice := PackedByteArray()
	lattice.resize(128 * 128)
	for i in lattice.size():
		lattice[i] = rng.randi() & 255
	var noise := Image.create_from_data(128, 128, false, Image.FORMAT_R8, lattice)
	_material = ShaderMaterial.new()
	_material.shader = preload("res://scripts/exhaust/backfire_volume.gdshader")
	_material.set_shader_parameter("turbulence", ImageTexture.create_from_image(noise))
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		_material.set_shader_parameter("samples", 12)
	var bounds := BoxMesh.new()
	bounds.size = Vector3.ONE * 2.0
	_mesh = MeshInstance3D.new()
	_mesh.mesh = bounds
	_mesh.material_override = _material
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.visible = false
	add_child(_mesh)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.66, 0.3)
	_light.omni_range = 3.0
	_light.light_energy = 0.0
	add_child(_light)
	_particles("Sparks", 4, 0.16, 23.0, Vector2(0.022, 0.19), Color(1,0.74,0.29))
	_particles("Embers", 3, 0.37, 9.0, Vector2(0.032, 0.07), Color(1,0.32,0.05))
	_particles("Smoke", 5, 0.78, 4.0, Vector2.ONE * 0.62, Color(0.38,0.40,0.44,0.16))
	_particles("Soot", 4, 0.46, 6.0, Vector2.ONE * 0.045, Color(0.04,0.035,0.035,0.52))

func _particles(label: String, count: int, life: float, speed: float, size: Vector2, tint: Color) -> void:
	var luminous := label == "Sparks" or label == "Embers"
	var pool := GPUParticles3D.new()
	pool.name = label
	pool.emitting = false
	pool.one_shot = true
	pool.amount = count
	pool.lifetime = life
	pool.explosiveness = 0.95
	pool.fixed_fps = 60
	pool.visibility_aabb = AABB(Vector3.ONE * -8.0, Vector3.ONE * 16.0)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY if luminous else GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD
	var motion := ParticleProcessMaterial.new()
	motion.direction = Vector3.FORWARD
	motion.spread = 16.0 if luminous else 24.0
	motion.initial_velocity_min = speed * 0.5
	motion.initial_velocity_max = speed
	motion.gravity = Vector3.UP * (-15.0 if luminous else 4.0)
	motion.damping_min = speed * 0.65
	motion.damping_max = speed * 1.25
	motion.scale_min = 0.55
	motion.scale_max = 1.2
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE if luminous else Color(1,1,1,0))
	fade.add_point(0.16, Color.WHITE)
	fade.set_color(2, Color(1,0.25,0.05,0) if luminous else Color(1,1,1,0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	motion.color_ramp = ramp
	if not luminous:
		var growth := CurveTexture.new()
		growth.curve = Curve.new()
		growth.curve.add_point(Vector2(0.0,0.22))
		growth.curve.add_point(Vector2(1.0,1.0))
		motion.scale_curve = growth
	pool.process_material = motion
	var draw := ShaderMaterial.new()
	draw.shader = preload("res://scripts/exhaust/exhaust_particle.gdshader")
	draw.set_shader_parameter("tint", tint)
	draw.set_shader_parameter("streak", luminous)
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = draw
	pool.draw_pass_1 = quad
	add_child(pool)
	_bursts.append(pool)

func place(at: Vector3, out_dir: Vector3) -> void:
	var dir := out_dir.normalized() if out_dir.length() > 0.001 else Vector3.FORWARD
	var up := Vector3.RIGHT if absf(dir.y) > 0.999 else Vector3.UP
	var pose := Transform3D(Basis.looking_at(dir, up), at + dir * 0.012)
	if is_inside_tree():
		global_transform = pose
	else:
		transform = pose

func configure(mouth: float) -> void:
	_mouth = mouth
	_left = 0.0
	_mesh.visible = false
	_light.light_energy = 0.0
	for pool in _bursts:
		pool.visible = false

func set_conditions(throttle: float, rpm: float, redline: float, exhaust_c: float, speed := 0.0, mixture := 1.0) -> void:
	_jet = maxf(speed,0.0)*Units.M_TO_SCENE
	_rich = 1.0-smoothstep(0.65,1.0,mixture)
	_throttle = clampf(throttle, 0.0, 1.0)
	_speed = clampf(rpm / maxf(redline, 1.0), 0.0, 1.0)
	_temperature = smoothstep(90.0, 850.0, exhaust_c)

func set_energy(energy_j: float) -> void:
	_share = clampf(sqrt(energy_j / REFERENCE_J), 0.0, 1.0)
	_radius = lerpf(MIN_RADIUS, MAX_RADIUS, _share)

func pop(energy_j: float) -> void:
	if energy_j <= 0.0:
		return
	set_energy(energy_j)
	_left = POP_SECONDS
	_travel = 0.0
	_phase = fmod(_phase + 7.31, 64.0)
	if _mesh == null:
		return
	_mesh.visible = true
	_draw_flash()
	for pool in _bursts:
		var rate := _share * (0.35 + 0.45 * _rich)
		if pool.name == "Soot":
			rate *= _rich
		elif pool.name != "Smoke":
			rate *= smoothstep(0.5,1.0,_share)
		if rate < 0.01:
			continue
		pool.visible = true
		pool.amount_ratio = rate
		# Larger incandescent fragments lag the jet. The gas carries
		# fine smoke and soot at its exit speed before rapid drag.
		var motion := pool.process_material as ParticleProcessMaterial
		var fine := pool.name == "Smoke" or pool.name == "Soot"
		var launch := _jet if fine else _jet * (0.35 if pool.name == "Sparks" else 0.18)
		motion.initial_velocity_min = launch*0.85
		motion.initial_velocity_max = launch
		var drag := launch*launch/(8.0*_mouth)
		motion.damping_min = drag*0.7
		motion.damping_max = drag
		pool.speed_scale = 1.0
		pool.restart()

func update(delta: float) -> void:
	if _left <= 0.0:
		return
	var dt := maxf(delta, 0.0)
	_left = maxf(_left - dt, 0.0)
	# Advance the burning front with the same entrainment length as the wisps.
	var mixing := 6.0*_mouth
	var next := sqrt(pow(mixing+_travel,2.0)+2.0*mixing*_jet*dt)-mixing
	_phase += (next-_travel)*8.0/maxf(_mesh.scale.z*2.0 if _mesh else _mouth, _mouth)
	_travel = next
	if _mesh != null:
		_mesh.visible = _left > 0.0
		_draw_flash()

func _draw_flash() -> void:
	var age := 1.0 - _left / POP_SECONDS
	var fade := 1.0 - age
	var heat := 0.22 + 0.48 * _temperature + 0.30 * _share
	var width := minf(_mouth*2.4, _radius*(1.25+0.6*_throttle)) * (1.0+age*0.15)
	var kernel := minf(_mouth, _radius)*(1.0+0.65*_throttle+0.35*_speed)
	var burn_length := _radius*(3.3+4.6*_throttle+2.0*_speed)
	# Keep feeding the base through the initial burn, then let the packet
	# separate. The front always advances by the integrated gas travel.
	var release := smoothstep(0.32,0.82,age)
	var offset := maxf(0.0,_travel-burn_length)*release
	var length := kernel+_travel-offset
	_mesh.scale = Vector3(width, width, length * 0.5)
	_mesh.position.z = -offset-length * 0.5
	_material.set_shader_parameter("age", age)
	_material.set_shader_parameter("heat", heat)
	_material.set_shader_parameter("power", 0.35 + 0.65 * _share)
	_material.set_shader_parameter("phase", _phase)
	_light.position.z = -offset-length * 0.24
	_light.light_energy = LIGHT_ENERGY * _share * fade * fade

func radius() -> float:
	return _radius

func visible_now() -> bool:
	return _mesh != null and _mesh.visible
