extends Node3D

# The dyno cell's equipment: a pit deck, a roller under each wheel, a cooling fan in front, and a readout panel for the
# sensors. Physics (the drum's inertia and the eddy-current brake) lives in EngineSim.cell_mass_kg and cell_load_n;
# this script only draws the equipment and shows the readings.

# Dynojet 200iP/250iP, DynoWare RT pre-installation guide, pp. 16–17.
const ROLLER_RADIUS_M := 0.4572 * 0.5
const ROLLER_RADIUS := ROLLER_RADIUS_M * Units.M_TO_SCENE
const ROLLER_WIDTH := 0.508 * Units.M_TO_SCENE
const COVER_WIDTH := 2.085 * Units.M_TO_SCENE
const COVER_LENGTH := 1.3725 * Units.M_TO_SCENE
const PIT_DEPTH := 0.47 * Units.M_TO_SCENE
const GUARD_HEIGHT := 0.054 * Units.M_TO_SCENE
const SLOT_HALF := Vector2(ROLLER_WIDTH * 0.5, ROLLER_RADIUS) + Vector2.ONE * 0.08

# XPOWER FD-650DC product sheet. Fan mesh coordinates are in metres.
const FAN_SIZE_M := Vector3(30.1, 29.0, 9.3) * Units.IN_TO_M
const FAN_RADIUS_M := 0.328 # shroud, scaled from the front photo

var _rollers: Array[Node3D] = []
var _fan_blades: Node3D
var _fan_on := true
var _readout: Label
var _roller_finish: StandardMaterial3D
var brake_heat := 0.0


static func deck_half_size(rear_z: float, front_z: float) -> Vector2:
	return Vector2(COVER_WIDTH, COVER_LENGTH + absf(front_z - rear_z)) * 0.5


func build(ground_y: float, rear_z: float, front_z: float, show_readout: bool = true) -> void:
	var steel := _finish("8d969e", 0.82, 0.54)
	preload("res://scripts/model/wear.gd").apply(steel, "steel")
	var roller := _finish("555e65", 0.72, 0.49)
	preload("res://scripts/model/wear.gd").apply(roller, "heat")
	_roller_finish = roller
	roller.emission_enabled = true
	roller.emission = Color(1.0, 0.36, 0.08)
	roller.emission_energy_multiplier = 0.0
	_build_deck(ground_y, rear_z, front_z, steel)
	for z in [rear_z, front_z]:
		var drum := Node3D.new()
		drum.name = "RearDrum" if _rollers.is_empty() else "FrontDrum"
		drum.position = Vector3(0.0, ground_y - ROLLER_RADIUS, z)
		add_child(drum)
		var cylinder := _part(drum, "SteelRoller", _cylinder(ROLLER_RADIUS, ROLLER_WIDTH, 80),
			Vector3.ZERO, roller)
		cylinder.rotation.z = PI / 2.0 # the drum's axis runs across the bike
		_rollers.append(drum)
	var fan_z := maxf(rear_z, front_z) + COVER_LENGTH * 0.5 + FAN_SIZE_M.z * Units.M_TO_SCENE
	_build_fan(Vector3(0, ground_y, fan_z))
	if show_readout:
		_build_readout()


func _build_deck(y: float, rear_z: float, front_z: float, steel: Material) -> void:
	var deck := Node3D.new()
	deck.name = "PitDeck"
	deck.position = Vector3(0, y, (rear_z + front_z) * 0.5)
	add_child(deck)
	var half_size := deck_half_size(rear_z, front_z)
	var axle_offset := absf(front_z - rear_z) * 0.5
	var recess := _finish("272d31", 0.2, 0.74)
	var cover := _finish("656e76", 0.54, 0.65)
	preload("res://scripts/model/wear.gd").apply(cover, "steel")

	# Long side plates and three cross plates leave real openings for the drums.
	var side_width := half_size.x - SLOT_HALF.x
	for side in [-1.0, 1.0]:
		_box(deck, "SideCover", Vector3(side_width, 0.12, half_size.y * 2.0),
			Vector3(side * (SLOT_HALF.x + side_width * 0.5), -0.06, 0), cover)
		for z in [-axle_offset, axle_offset]:
			_box(deck, "DrumEndGuard", Vector3(0.10, GUARD_HEIGHT, SLOT_HALF.y * 2.0),
				Vector3(side * (SLOT_HALF.x + 0.05), GUARD_HEIGHT * 0.5, z), steel)
	var end_length := COVER_LENGTH * 0.5 - SLOT_HALF.y
	for side in [-1.0, 1.0]:
		_box(deck, "EndCover", Vector3(SLOT_HALF.x * 2.0, 0.12, end_length),
			Vector3(0, -0.06, side * (half_size.y - end_length * 0.5)), steel)
	var bridge_length := (axle_offset - SLOT_HALF.y) * 2.0
	if bridge_length > 0.0:
		_box(deck, "BridgeCover", Vector3(SLOT_HALF.x * 2.0, 0.12, bridge_length),
			Vector3(0, -0.06, 0), steel)
	_box(deck, "PitFloor", Vector3(half_size.x * 2.0, 0.15, half_size.y * 2.0),
		Vector3(0, -PIT_DEPTH - 0.075, 0), recess)
	for side in [-1.0, 1.0]:
		_box(deck, "PitWall", Vector3(0.15, PIT_DEPTH, half_size.y * 2.0),
			Vector3(side * (half_size.x - 0.075), -PIT_DEPTH * 0.5, 0), recess)


func _build_fan(at: Vector3) -> void:
	var fan := Node3D.new()
	fan.name = "CoolingFan"
	fan.position = at
	fan.scale = Vector3.ONE * Units.M_TO_SCENE
	add_child(fan)
	var dark := _finish("272d32", 0.4, 0.38)
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wire := _finish("424a51", 0.56, 0.36)
	var blades := _finish("88939c", 0.78, 0.36)
	preload("res://scripts/model/wear.gd").apply(blades, "steel")
	blades.cull_mode = BaseMaterial3D.CULL_DISABLED
	var center := Vector3(0, FAN_SIZE_M.y - FAN_RADIUS_M, 0)
	var half_depth := 0.092
	var barrel := _cylinder(FAN_RADIUS_M, half_depth * 2.0, 64)
	barrel.cap_top = false
	barrel.cap_bottom = false
	_part(fan, "Shroud", barrel, center, dark).rotation.x = PI * 0.5
	var rolled_lip := _ring(FAN_RADIUS_M - 0.004, 0.004)
	var guard := _fan_guard()
	for side in [-1.0, 1.0]:
		var face := center + Vector3(0, 0, side * half_depth)
		_part(fan, "RolledLip", rolled_lip, face, dark).rotation.x = PI * 0.5
		_part(fan, "FingerGuard", guard, face, wire)
	_part(fan, "Motor", _cylinder(0.057, 0.08, 32), center + Vector3(0, 0, 0.066),
		dark).rotation.x = PI * 0.5

	_fan_blades = Node3D.new()
	_fan_blades.name = "Impeller"
	_fan_blades.position = center
	fan.add_child(_fan_blades)
	var blade := _fan_blade()
	for i in 3:
		_part(_fan_blades, "Blade", blade, Vector3.ZERO, blades).rotation.z = i * TAU / 3.0
	_part(_fan_blades, "Hub", _cylinder(0.052, 0.05, 32), Vector3.ZERO,
		dark).rotation.x = PI * 0.5

	var pivot_x := FAN_SIZE_M.x * 0.5 - 0.010
	var foot_z := FAN_SIZE_M.z * 0.5 - 0.010
	for side in [-1.0, 1.0]:
		var pivot := Vector3(side * pivot_x, center.y, 0)
		for z in [-foot_z, foot_z]:
			_tube(fan, "StandLeg", pivot, Vector3(pivot.x, 0.010, z), 0.010, dark)
		_part(fan, "TiltPivot", _cylinder(0.021, 0.018, 24), pivot,
			dark).rotation.z = PI * 0.5
	for z in [-foot_z, foot_z]:
		_tube(fan, "StandCrossbar", Vector3(-pivot_x, 0.010, z), Vector3(pivot_x, 0.010, z),
			0.010, dark)
	var wheel := _cylinder(0.041, 0.022, 24)
	for z in [-foot_z + 0.041, foot_z - 0.041]:
		_part(fan, "TransportWheel", wheel, Vector3(pivot_x - 0.012, 0.041, z),
			dark).rotation.z = PI * 0.5


func _fan_guard() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var guard_basis := Basis(Vector3.RIGHT, PI * 0.5)
	for i in 21:
		var ring := _ring(0.055 + i * 0.013, 0.0014)
		surface.append_from(ring, 0, Transform3D(guard_basis, Vector3.ZERO))
	var spoke := BoxMesh.new()
	spoke.size = Vector3(0.003, FAN_RADIUS_M, 0.003)
	for i in 10:
		var basis := Basis(Vector3.BACK, i * TAU / 10.0)
		surface.append_from(spoke, 0, Transform3D(basis, basis.y * FAN_RADIUS_M * 0.5))
	return surface.commit()


func _fan_blade() -> ArrayMesh:
	# Rounded paddle outline and approximate pitch from the front photo. The tip
	# stays inside the nominal 24-inch swept diameter throughout its rotation.
	var outline := PackedVector3Array([
		Vector3(-0.017, 0.038, -0.009), Vector3(-0.046, 0.135, -0.019),
		Vector3(-0.057, 0.252, -0.023), Vector3(-0.038, 0.290, -0.016),
		Vector3(0.016, 0.299, 0.005), Vector3(0.053, 0.273, 0.020),
		Vector3(0.057, 0.221, 0.023), Vector3(0.039, 0.097, 0.015),
		Vector3(0.024, 0.038, 0.009),
	])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, outline.size() - 1):
		surface.add_vertex(outline[0])
		surface.add_vertex(outline[i])
		surface.add_vertex(outline[i + 1])
	surface.generate_normals()
	return surface.commit()


func _tube(parent: Node3D, label: String, a: Vector3, b: Vector3, radius: float, finish: Material) -> void:
	var axis := (b - a).normalized()
	var tube := _part(parent, label, _cylinder(radius, a.distance_to(b), 12), (a + b) * 0.5, finish)
	tube.quaternion = Quaternion(Vector3.UP, axis)


func _cylinder(radius: float, length: float, segments: int) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = segments
	mesh.rings = 1
	return mesh


func _ring(radius: float, wire_radius: float) -> TorusMesh:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - wire_radius
	mesh.outer_radius = radius + wire_radius
	mesh.rings = 64
	mesh.ring_segments = 6
	return mesh


func _box(parent: Node3D, label: String, size: Vector3, at: Vector3, finish: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_part(parent, label, mesh, at, finish)


func _part(parent: Node3D, label: String, mesh: Mesh, at: Vector3, finish: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.material_override = finish
	part.position = at
	parent.add_child(part, true)
	return part


func _finish(color: String, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color)
	material.metallic = metallic
	material.roughness = roughness
	return material


# Shows the readout panel and the equipment; the cell's own panel (drum on/off, brake load) is built by main.gd
func _build_readout() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -320.0
	panel.offset_right = -16.0
	panel.offset_top = 300.0
	layer.add_child(panel)
	_readout = Label.new()
	_readout.add_theme_font_size_override("font_size", 16)
	panel.add_child(_readout)


func set_drum(on: bool) -> void:
	visible = on
	_fan_on = on
	if not on and _roller_finish:
		brake_heat = 0.0
		_roller_finish.emission_energy_multiplier = 0.0


# Visual proxy only. The simulator reports absorbed power, not drum temperature.
func update_brake_glow(delta: float, watts: float) -> void:
	var target := smoothstep(0.0, 35000.0, watts)
	var seconds := 4.0 if target > brake_heat else 14.0
	brake_heat = lerpf(brake_heat, target, 1.0 - exp(-delta / seconds))
	_roller_finish.emission_energy_multiplier = 0.55 * brake_heat * brake_heat


# Turns the rollers with the drum speed and spins the fan while the cell is on.
func update(delta: float, speed_m_s: float) -> void:
	if not visible:
		return
	var spin := -speed_m_s / ROLLER_RADIUS_M * delta
	for drum in _rollers:
		drum.rotate_object_local(Vector3.RIGHT, spin)
	if _fan_on:
		_fan_blades.rotate_object_local(Vector3.FORWARD, 12.0 * delta)


# Sensor readings: the same quantities the engine stats panel uses, shown together
func show_readings(sim: EngineSim, _spec: EngineSpec, load_percent: float) -> void:
	if _readout == null or not visible:
		return
	var stopped := sim.rpm < 1.0
	var torque := 0.0 if stopped else sim.torque
	var power_hp := 0.0 if stopped else Units.w_to_hp(Units.power_w(sim.torque, sim.rpm))
	_readout.text = "DYNO CELL   load %d%%\nSpeed  %.0f km/h\nRPM    %.0f\nTorque %.1f N·m\nPower  %.1f hp\nAFR    %.1f (λ %.2f)\nEGT    %.0f °C\nFuel   %.2f g/s\nIntake %.2f psi\nCoolant %.0f °C   Oil %.0f °C" % [
		load_percent, sim.speed * 3.6, sim.rpm, torque, power_hp,
		14.7 * sim.o2_lambda(), sim.o2_lambda(), sim.exhaust_temp_c(), sim.fuel_flow,
		Units.pa_to_psi(sim.intake.pressure), sim.coolant_c, sim.oil_c]
