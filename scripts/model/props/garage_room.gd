extends Node3D

# 20 × 20 × 10 ft nominal bay, EMB vertical-roof garage. Godot uses 10 units per metre.
const FOOT := 3.048
const SPAN := 20.0 * FOOT
const HALF := SPAN * 0.5
const EAVE := 10.0 * FOOT
const ROOF_PITCH := 3.0 / 12.0

func build(variation: Texture2D) -> void:
	var wall := _panel(variation, Color("aaa9a0"), Color("535d5c"), 0.62, true)
	var shutter := _panel(variation, Color("777e7f"), Color.WHITE, 1.83, false)
	var steel := _panel(variation, Color("7b807f"), Color.WHITE, 0.0, false)
	var trim := Materials.custom(Color("464f50"), 0.62, 0.25)
	var roof_angle := atan(ROOF_PITCH)
	var rise := HALF * ROOF_PITCH
	for side in [-1.0, 1.0]:
		_box("Side wall", Vector3(0.1, EAVE, SPAN), Vector3(side * HALF, EAVE * 0.5, 0), wall)
		_box("End wall", Vector3(SPAN, EAVE, 0.1), Vector3(0, EAVE * 0.5, side * HALF), wall)
		_box("Roof sheet", Vector3(HALF / cos(roof_angle), 0.1, SPAN),
			Vector3(side * HALF * 0.5, EAVE + rise * 0.5, 0), steel).rotation.z = -side * roof_angle
		_gable(side, rise, wall)
	for door_x in [-HALF * 0.49, HALF * 0.49]:
		_door(door_x, 8.0 * FOOT, 7.0 * FOOT, shutter, trim)
	var side_door := _door(0.0, 9.0 * FOOT, 8.0 * FOOT, shutter, trim)
	side_door.position = Vector3(HALF, 0, 8.0)
	side_door.rotation.y = -PI * 0.5
	# The opposite wall has continuous lining. Fixture mounts and structural
	# sections are represented by the lining surface rather than guessed framing.
	var lens := Materials.custom(Color("e1dfcb"), 0.31)
	lens.emission_enabled = true
	lens.emission = Color("fff0cf")
	lens.emission_energy_multiplier = 2.2
	# Lithonia 4-foot wrap dimensions, including the diffuser.
	var fixture_size := Vector3(1.4, 0.66, 12.04)
	for x in [-8.0, 8.0]:
		for z in [-10.0, 9.0]:
			var roof_height := EAVE + (HALF - absf(x)) * ROOF_PITCH
			_box("LED wrap diffuser", fixture_size, Vector3(x, roof_height - fixture_size.y * 0.5, z), lens).rotation.z = -signf(x) * roof_angle
			var light := SpotLight3D.new()
			light.position = Vector3(x, roof_height - 0.82, z)
			light.rotation_degrees.x = -90
			light.spot_range = 49.0
			light.spot_angle = 41.0
			light.light_color = Color("fff0d7")
			light.light_energy = 1.6
			light.light_volumetric_fog_energy = 1.15
			add_child(light)
	_bench(Vector3(HALF - 4.0, 0, -17.0), -PI * 0.5, variation, lens)
	_bench(Vector3(-9.0, 0, HALF - 4.0), PI, variation, lens)
	_tool_cabinet(Vector3(9.0, 0, HALF - 4.0), PI)
	_tool_cabinet(Vector3(-HALF + 4.0, 0, 7.0), PI * 0.5)
	_stencil("DYNO\n01", Vector3(HALF - 0.12, 16.5, -17.0), -PI * 0.5, 0.024)
	_stencil("SERVICE", Vector3(-9.0, 15.5, HALF - 0.12), PI, 0.014)

func _bench(at: Vector3, yaw: float, variation: Texture2D, lens: Material) -> void:
	const INCH := FOOT / 12.0
	const WIDTH := 72.0 * INCH
	const DEPTH := 23.0 * INCH
	const HEIGHT := 40.0 * INCH
	var bench := Node3D.new()
	bench.name = "Service workbench"
	bench.position = at
	bench.rotation.y = yaw
	add_child(bench)
	var hardwood := Materials.custom(Color("a7845d"), 0.72)
	hardwood.uv1_scale = Vector3(0.32, 0.85, 1.0)
	hardwood.roughness_texture = variation
	var frame := Materials.custom(Color("333537"), 0.48, 0.28)
	_box("Solid wood worktop", Vector3(WIDTH, 0.32, DEPTH), Vector3(0, HEIGHT - 0.16, 0), hardwood).reparent(bench, false)
	for x in [-WIDTH * 0.45, WIDTH * 0.45]:
		for z in [-DEPTH * 0.39, DEPTH * 0.39]:
			_box("Bench leg", Vector3(0.55, HEIGHT - 0.32, 0.55), Vector3(x, (HEIGHT - 0.32) * 0.5, z), frame).reparent(bench, false)
		_box("Side stretcher", Vector3(0.49, 0.52, DEPTH * 0.82), Vector3(x, HEIGHT * 0.29, 0), frame).reparent(bench, false)
	_box("Steel apron", Vector3(WIDTH * 0.92, 0.46, 0.38), Vector3(0, HEIGHT - 0.55, DEPTH * 0.39), frame).reparent(bench, false)
	# The same wrap fixture mounted on the wall behind the bench and aimed forward/down.
	var lamp := _box("Bench light", Vector3(12.04, 1.4, 0.66), Vector3(0, HEIGHT + 3.1, -3.65), lens)
	lamp.reparent(bench, false)
	var wash := SpotLight3D.new()
	wash.position = lamp.position + Vector3(0, 0, 0.45)
	wash.rotation_degrees = Vector3(-50.0, 180.0, 0.0)
	wash.spot_range = 12.0
	wash.spot_angle = 56.0
	wash.light_color = Color("fff0d7")
	wash.light_energy = 2.75
	bench.add_child(wash)

func _tool_cabinet(at: Vector3, yaw: float) -> void:
	const INCH := FOOT / 12.0
	const WIDTH := 42.0 * INCH
	const DEPTH := 22.0 * INCH
	const HEIGHT := 41.25 * INCH
	const WHEEL := 5.0 * INCH
	var cabinet := Node3D.new()
	cabinet.name = "Rolling tool cabinet"
	cabinet.position = at
	cabinet.rotation.y = yaw
	add_child(cabinet)
	var red := Materials.custom(Color("a32225"), 0.43, 0.18)
	preload("res://scripts/model/wear.gd").apply(red, "paint")
	var dark := Materials.custom(Color("313235"), 0.65, 0.08)
	var body_height := HEIGHT - WHEEL
	_box("Powder-coated body", Vector3(WIDTH, body_height, DEPTH), Vector3(0, WHEEL + body_height * 0.5, 0), red).reparent(cabinet, false)
	_box("Rubber work mat", Vector3(WIDTH * 0.96, 0.07, DEPTH * 0.92), Vector3(0, HEIGHT, 0), dark).reparent(cabinet, false)
	for fraction in [0.92, 0.76]:
		_box("Full-width drawer pull", Vector3(WIDTH * 0.94, 0.12, 0.14),
			Vector3(0, WHEEL + body_height * fraction, DEPTH * 0.5 + 0.06), dark).reparent(cabinet, false)
	for fraction in [0.64, 0.54, 0.44, 0.26]:
		for bank in [Vector2(-0.19, 0.56), Vector2(0.29, 0.35)]:
			_box("Drawer pull", Vector3(WIDTH * bank.y, 0.12, 0.14),
				Vector3(WIDTH * bank.x, WHEEL + body_height * fraction, DEPTH * 0.5 + 0.06), dark).reparent(cabinet, false)
	var caster := CylinderMesh.new()
	caster.top_radius = WHEEL * 0.5
	caster.bottom_radius = WHEEL * 0.5
	caster.height = WHEEL * 0.35
	caster.radial_segments = 12
	caster.material = dark
	for x in [-WIDTH * 0.40, WIDTH * 0.40]:
		for z in [-DEPTH * 0.38, DEPTH * 0.38]:
			var wheel := MeshInstance3D.new()
			wheel.mesh = caster
			wheel.position = Vector3(x, WHEEL * 0.5, z)
			wheel.rotation.z = PI * 0.5
			cabinet.add_child(wheel)

func _stencil(words: String, at: Vector3, yaw: float, scale_per_pixel: float) -> void:
	var lettering := Label3D.new()
	lettering.text = words
	lettering.position = at
	lettering.rotation.y = yaw
	lettering.pixel_size = scale_per_pixel
	lettering.font_size = 108
	lettering.outline_size = 0
	lettering.shaded = true
	lettering.modulate = Color("dbcfad")
	add_child(lettering)

func _door(x: float, width: float, height: float, shutter: Material, trim: Material) -> Node3D:
	var frame := Node3D.new()
	frame.position = Vector3(x, 0, -HALF)
	add_child(frame)
	_box("Roll-up curtain", Vector3(width, height, 0.12), Vector3(0, height * 0.5, 0.14), shutter).reparent(frame, false)
	_box("Door guides and header", Vector3(width + 0.70, height + 0.43, 0.06), Vector3(0, height * 0.5 + 0.20, 0.06), trim).reparent(frame, false)
	return frame

func _gable(side: float, rise: float, material: Material) -> void:
	var draw := SurfaceTool.new()
	draw.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := side * HALF
	draw.add_vertex(Vector3(-HALF, EAVE, z))
	draw.add_vertex(Vector3(0, EAVE + rise, z))
	draw.add_vertex(Vector3(HALF, EAVE, z))
	draw.generate_normals()
	var instance := MeshInstance3D.new()
	instance.mesh = draw.commit()
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

func _box(label: String, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = label
	var box := BoxMesh.new()
	box.size = size
	instance.mesh = box
	instance.position = at
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance

func _panel(variation: Texture2D, paint: Color, skirting: Color, ribs: float, two_tone: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/model/props/garage_panel.gdshader")
	material.set_shader_parameter("variation", variation)
	material.set_shader_parameter("relief", preload("res://scripts/model/wear.gd").texture("paint_normal"))
	material.set_shader_parameter("paint", paint)
	material.set_shader_parameter("skirting", skirting)
	material.set_shader_parameter("ribs", ribs)
	material.set_shader_parameter("two_tone", two_tone)
	return material
