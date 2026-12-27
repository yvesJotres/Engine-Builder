class_name ExhaustFume
extends Node3D

# kg/s, K and metres internally. Only the effect nodes use scene units.
const AMOUNT_MAX := 144
const VAPOUR_FULL_K := 550.0
const VAPOUR_TOP_K := 900.0
const SOOT_LAMBDA := 0.75
const SOOT_BUILD_TAU := 3.0
const SOOT_CLEAR_TAU := 0.32 # Clear the gas column quickly when combustion cleans up.
const FLOW_REFERENCE := 0.05
const MIN_FLOW := 0.001

var _particles: GPUParticles3D
var _motion: ShaderMaterial
var _haze: MeshInstance3D
var _refraction: ShaderMaterial
var _vapour := 0.0
var _soot := 0.0
var _density := 0.0
var _phase := 0.0
var _radius := 0.16
var _flow := 0.0
var _gas_k := 0.0
var _mist := 0.0
var _speed := 0.0
var _heat := 0.0
static var _noise: NoiseTexture2D

func build() -> void:
	if not _noise:
		var field := FastNoiseLite.new()
		field.frequency = 0.033
		field.fractal_octaves = 4
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		_noise.noise = field
	_particles = GPUParticles3D.new()
	_particles.amount = AMOUNT_MAX
	_particles.lifetime = 1.35
	_particles.fixed_fps = 60
	_particles.local_coords = false
	_particles.emitting = false
	_particles.visibility_aabb = AABB(Vector3.ONE * -55.0, Vector3.ONE * 110.0)
	_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_motion = ShaderMaterial.new()
	_motion.shader = preload("res://scripts/exhaust/plume_motion.gdshader")
	_particles.process_material = _motion
	var draw := ShaderMaterial.new()
	draw.shader = preload("res://scripts/exhaust/plume_wisp.gdshader")
	draw.set_shader_parameter("billows", _noise)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = draw
	_particles.draw_pass_1 = quad
	add_child(_particles)
	_haze = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 2.0
	_haze.mesh = box
	_refraction = ShaderMaterial.new()
	_refraction.shader = preload("res://scripts/exhaust/plume_heat.gdshader")
	_refraction.set_shader_parameter("billows", _noise)
	_refraction.render_priority = -2
	_haze.material_override = _refraction
	_haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_haze.visible = false
	add_child(_haze)

func place(at: Vector3, out_dir: Vector3) -> void:
	var dir := out_dir.normalized() if out_dir.length() > 0.001 else Vector3.FORWARD
	var up := Vector3.RIGHT if absf(dir.y) > 0.999 else Vector3.UP
	var pose := Transform3D(Basis.looking_at(dir, up), at + dir * 0.02)
	if is_inside_tree():
		global_transform = pose
	else:
		transform = pose

func configure(radius: float, ambient_k: float) -> void:
	_radius = maxf(0.01, radius)
	_gas_k = ambient_k
	_flow = 0.0
	_speed = 0.0
	_soot = 0.0
	_mist = 0.0
	_heat = 0.0
	_density = 0.0
	_vapour = 0.0
	_particles.emitting = false
	_particles.restart()
	_particles.emitting = false
	_haze.visible = false

# A short mixing volume filters pulsating flow. The wall exchanges heat with
# the passing charge. Residence time and heat-transfer coefficients are estimates.
func advance(dt: float, inlet_k: float, mass_flow: float, volume_flow: float, mixture: float,
		wall_k: float, ambient_k: float, pressure: float, firing: bool, fan: bool) -> void:
	if dt <= 0.0:
		return
	_flow = lerpf(_flow, maxf(mass_flow, 0.0), 1.0-exp(-dt/0.055))
	var area := PI * pow(_radius / Units.M_TO_SCENE, 2.0)
	var density_kg_m3 := pressure / (287.0 * maxf(_gas_k, 180.0))
	var mean_volume := _flow / maxf(density_kg_m3, 0.1)
	_speed = (mean_volume if is_nan(volume_flow) else maxf(volume_flow,0.0)) / area
	var transfer := exp(-0.005 / maxf(_flow, 0.0001))
	var target := lerpf(wall_k, inlet_k, transfer) if _flow > 0.0001 else ambient_k
	_gas_k = lerpf(_gas_k, target, 1.0-exp(-dt*clampf(mean_volume/0.002,1.2,45.0)))
	# Condensation visibility is a proxy for cooling and mixing with ambient air.
	var cold_air := 1.0-smoothstep(268.0, 301.0, ambient_k)
	var cold_wall := 1.0-smoothstep(minf(ambient_k+5.0, 335.0), 354.0, wall_k)
	var water := maxf(cold_wall*(0.28+0.72*cold_air), cold_air*(1.0-smoothstep(340.0,730.0,_gas_k)))
	_mist = lerpf(_mist, water if firing else 0.0, 1.0-exp(-dt/0.13))
	_vapour = _mist if _flow > 0.0001 else 0.0
	_carbon(mixture, firing and _flow > 0.0001, dt)
	_heat = smoothstep(ambient_k+25.0, ambient_k+410.0, _gas_k)*smoothstep(0.0,0.003,_flow)
	var reach := _haze_length()
	_phase = fmod(_phase + dt*_speed*Units.M_TO_SCENE*0.85/reach, 256.0)
	_apply(_flow, fan)

# Direct outlet samples for the diagnostics that already provide tail temperature.
func update(gas_temp_k: float, mass_flow: float, mixture: float, delta: float) -> void:
	var flowing := mass_flow > MIN_FLOW
	_speed = maxf(mass_flow,0.0)*287.0*gas_temp_k/(101325.0*PI*pow(_radius/Units.M_TO_SCENE,2.0))
	_vapour = clampf((VAPOUR_TOP_K-gas_temp_k)/(VAPOUR_TOP_K-VAPOUR_FULL_K),0.0,1.0) if flowing else 0.0
	_carbon(mixture, flowing, maxf(delta,0.0))
	_apply(mass_flow, false)

func _carbon(mixture: float, firing: bool, dt: float) -> void:
	var target := 1.0-smoothstep(SOOT_LAMBDA-0.12, SOOT_LAMBDA+0.08, mixture) if firing and mixture > 0.0 else 0.0
	var tau := SOOT_BUILD_TAU if target > _soot else SOOT_CLEAR_TAU
	_soot = lerpf(_soot,target,1.0-exp(-dt/tau))

func _haze_length() -> float:
	return _radius * (5.0+minf(16.0,2.4*sqrt(_speed)))

func _apply(flow: float, fan: bool) -> void:
	var share := clampf(flow/FLOW_REFERENCE,0.0,1.0)
	_density = share * maxf(_vapour, _soot)
	if not _particles:
		return
	_particles.emitting = _density > 0.002 and _speed > 0.0
	if not _particles.emitting and _heat <= 0.015:
		_haze.visible = false
		return
	_particles.amount_ratio = clampf(sqrt(_density),0.24,1.0)
	_motion.set_shader_parameter("jet_speed", _speed * Units.M_TO_SCENE)
	_motion.set_shader_parameter("wind", 2.0 if fan else 0.0)
	_motion.set_shader_parameter("mouth",_radius)
	_motion.set_shader_parameter("lift",1.25+2.1*_heat)
	_motion.set_shader_parameter("spread",0.16+0.11*share)
	_motion.set_shader_parameter("opacity",sqrt(_density))
	_motion.set_shader_parameter("soot_share",_soot/maxf(_soot+_vapour,0.0001))
	_haze.visible = _heat > 0.015
	if _haze.visible:
		var reach := _haze_length()
		_haze.position.z = -reach * 0.5
		_haze.scale = Vector3(_radius*2.2,_radius*2.2,reach*0.5)
		_refraction.set_shader_parameter("strength",_heat)
		_refraction.set_shader_parameter("phase",_phase)

func density() -> float:
	return _density

func vapour() -> float:
	return _vapour

func soot() -> float:
	return _soot

func emitting_now() -> bool:
	return _particles != null and _particles.emitting
