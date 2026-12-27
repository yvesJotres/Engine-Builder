extends Node3D

signal status_changed(flying: bool, has_launched: bool, contacts: int)

const NapoleonDisplay := preload("res://scripts/world/napoleon_display.gd")
const REPORT_UNIT_SIZE := 8.0
const BACKFIRE_SFX_STRENGTH := 300.0 # existing engine pop test's loud setting, independent of range motion
const VIEW_SIZE := Vector2i(1152, 640)
const BLOCK_COUNT := 6
const BLOCK_SIZE := Vector3(0.67, 0.62, 0.74)
const BALL_RADIUS := 0.17
const ROUND_SECONDS := 3.5
const CANNON_POSITION := Vector3(-4.15, 0, 0)
const LAUNCH_POINT := CANNON_POSITION + Vector3(0.93, 1.13, 0)

var _round: Node3D
var _ball: RigidBody3D
var _blocks: Array[RigidBody3D] = []
var _hits: Array[RigidBody3D] = []
var _carriage: RigidBody3D
var _camera: Camera3D
var _report: AudioStreamPlayer3D
var _flash: OmniLight3D
var _elapsed := 0.0
var _flying := false

var _block_material := _material(Color("96704f"))
var _hit_material := _material(Color("efb669"))


func _ready() -> void:
	_build_stage()
	_carriage = RigidBody3D.new()
	_carriage.position = CANNON_POSITION
	_carriage.gravity_scale = 0.0
	_carriage.collision_layer = 0
	_carriage.collision_mask = 0
	_carriage.axis_lock_linear_y = true
	_carriage.axis_lock_linear_z = true
	_carriage.lock_rotation = true
	_carriage.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	_carriage.linear_damp = 16.0
	_carriage.add_child(NapoleonDisplay.new())
	add_child(_carriage)
	_camera = Camera3D.new()
	_camera.current = true
	add_child(_camera)
	set_inspection(false)

	_report = AudioStreamPlayer3D.new()
	_report.stream = _build_report()
	_report.position = LAUNCH_POINT
	_report.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_report.unit_size = REPORT_UNIT_SIZE
	_report.max_distance = SpatialFalloff.CULL_FACTOR * REPORT_UNIT_SIZE
	_report.max_db = -8.0
	_report.attenuation_filter_db = 0.0
	add_child(_report)
	_flash = OmniLight3D.new()
	_flash.position = LAUNCH_POINT
	_flash.light_color = Color("ffac51")
	_flash.omni_range = 2.4
	_flash.hide()
	add_child(_flash)
	set_physics_process(false)


func set_inspection(inspect: bool) -> void:
	if inspect:
		_camera.fov = 39.0
		_camera.position = CANNON_POSITION + Vector3(3.2, 2.25, 3.1)
		_camera.look_at(CANNON_POSITION + Vector3(-0.4, 0.65, 0))
	else:
		_camera.fov = 49.0
		_camera.position = Vector3(0.2, 4.8, 9.4)
		_camera.look_at(Vector3(-0.5, 0.68, 0))


func reset() -> void:
	if is_instance_valid(_round):
		remove_child(_round)
		_round.queue_free()
	_carriage.linear_velocity = Vector3.ZERO
	_carriage.position = CANNON_POSITION
	_flash.hide()
	_report.stop()
	_round = Node3D.new()
	add_child(_round)
	_ball = null
	_blocks.clear()
	_hits.clear()
	_elapsed = 0.0
	_flying = false
	for row in range(3):
		for column in range(3 - row):
			var block := RigidBody3D.new()
			block.position = Vector3(2.65 + 0.70 * column + 0.35 * row,
				BLOCK_SIZE.y * (row + 0.5), 0)
			var shape := BoxShape3D.new()
			shape.size = BLOCK_SIZE
			_add_shape(block, shape)
			var view := _add_box(block, Vector3.ZERO, BLOCK_SIZE, _block_material)
			view.name = "BlockMesh"
			_round.add_child(block)
			_blocks.append(block)
	set_physics_process(false)
	_report_status()


func launch() -> void:
	if _flying:
		return
	reset()
	_ball = RigidBody3D.new()
	_ball.position = LAUNCH_POINT
	_ball.gravity_scale = 0.62
	_ball.continuous_cd = true
	_ball.contact_monitor = true
	_ball.max_contacts_reported = 8
	var surface := PhysicsMaterial.new()
	surface.bounce = 0.52
	_ball.physics_material_override = surface
	var collider := SphereShape3D.new()
	collider.radius = BALL_RADIUS
	_add_shape(_ball, collider)
	var sphere := SphereMesh.new()
	sphere.radius = BALL_RADIUS
	sphere.height = BALL_RADIUS * 2.0
	var appearance := MeshInstance3D.new()
	appearance.mesh = sphere
	appearance.material_override = _material(Color("f8bf70"))
	_ball.add_child(appearance)
	_ball.body_entered.connect(_on_ball_contact)
	_round.add_child(_ball)
	_ball.apply_central_impulse(Vector3(8.3, 2.0, 0))
	_carriage.apply_central_impulse(Vector3(-2.7, 0, 0))
	_report.play()
	_flash.show()
	_flying = true
	set_physics_process(true)
	_report_status()


func _build_report() -> AudioStreamWAV:
	# Render the existing backfire voice on a silent bed and cache it in the positional player.
	var voice := EngineSound.new()
	voice.master_gain = 2.0 * EngineSound.FULL_SCALE_PA
	voice.backfire(BACKFIRE_SFX_STRENGTH)
	var samples := voice.render(ceili(EngineSound.RATE * (EngineSound.POP_SECONDS + 0.02)))
	voice.free()

	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for index in samples.size():
		pcm.encode_s16(index * 2, roundi(samples[index].x * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = int(EngineSound.RATE)
	stream.data = pcm
	return stream


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _flash.visible and _elapsed >= 0.08:
		_flash.hide()
	if _elapsed >= ROUND_SECONDS:
		_flying = false
		set_physics_process(false)
		_report_status()


func _on_ball_contact(body: Node) -> void:
	if _flying and body is RigidBody3D and _blocks.has(body) and not _hits.has(body):
		_hits.append(body)
		var view := body.get_node("BlockMesh") as MeshInstance3D
		view.material_override = _hit_material
		_report_status()


func _report_status() -> void:
	status_changed.emit(_flying, is_instance_valid(_ball), _hits.size())


func _build_stage() -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("354c58")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("b5c3d3")
	world.environment.ambient_light_energy = 0.5
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -36, 0)
	sun.light_color = Color("ffe3b8")
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	add_child(sun)

	var floor := StaticBody3D.new()
	floor.position.y = -0.28
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(70, 0.56, 70)
	_add_shape(floor, ground_shape)
	_add_box(floor, Vector3.ZERO, Vector3(240, 0.56, 240), _material(Color("3b5046")))
	add_child(floor)
	_add_box(self, Vector3(-0.2, -0.015, 0), Vector3(14, 0.036, 4.4), _material(Color("6f7766")))
	var marker := _material(Color("bbb497"))
	for side in [-1.0, 1.0]:
		_add_box(self, Vector3(-0.2, 0.008, side * 2.12), Vector3(13.8, 0.01, 0.028), marker)
	for tick in range(-6, 7):
		_add_box(self, Vector3(tick, 0.008, 1.98), Vector3(0.02, 0.009, 0.22), marker)


func _add_shape(body: CollisionObject3D, shape: Shape3D) -> void:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)


func _add_box(parent: Node3D, center: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = dimensions
	var view := MeshInstance3D.new()
	view.mesh = box
	view.position = center
	view.material_override = material
	parent.add_child(view)
	return view


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	return material
