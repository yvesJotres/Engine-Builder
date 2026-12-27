extends RefCounted

# EngineModel owns the persistent per-cylinder drawing state. Each bank uses
# local coordinates so the burn stays aligned on inclined and V engines.
const FLAME_COOL_K := 1500.0 # K, a rich flame just after the spark: deep orange
const FLAME_HOT_K := 2500.0 # K, a fully burned charge at its peak: yellow-white
const FLAME_MIN_SCALE := 0.18 # radius as a fraction of bore diameter
const FLAME_MAX_SCALE := 0.49
const FLAME_FADE := 0.028 # visual persistence after the last heat release
const SPARK_FLASH_TIME := 0.016 # at least one rendered frame
const SPARK_LIGHT_ENERGY := 0.7


# The chamber's flame and spark, built inside the cylinder's own bank frame. The plug sits in the head, so its electrode
# is at the chamber roof: the flame is centred there and grows down into the bore.
static func _add_combustion(m: Node3D, bank: Node3D, x: float, bore: float, deck: float) -> void:
	var roof := deck - 0.01 # the head's underside, where the plug's electrode reaches into the charge
	var index: int = m._flames.size()
	var piston: Node3D = m._pistons.back() if not m._pistons.is_empty() else null
	m._flames.append(_add_flame(bank, index, Vector3(x, roof, 0.0)))
	m._sparks.append(_add_spark(bank, index, Vector3(x, roof - 0.014, m.IgnitionHardware.plug_offset(m).z)))
	m._spark_lights.append(_add_combustion_light(bank, index, Vector3(x, roof - 0.05, 0.0), bore))
	m._spark_left.append(0.0)
	m._burn_seen.append(0.0)
	m._flame_level.append(0.0)
	m._flame_front.append(0.0)
	m._chambers.append({"bank": bank, "x": x, "roof": roof, "bore": bore, "piston": piston, "crown": m.PISTON_CROWN * bore})


# The flame is a disc of light the diameter of the bore and the height of the chamber, so it fills the chamber and no more
# of it: the top sits on the head, the bottom on the piston crown, and the sides just inside the barrel wall. A sphere
# sized for the look would have poked through the head and out of the barrel.
static func _add_flame(bank: Node3D, index: int, at: Vector3) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 1.0
	mesh.height = 1.0
	mesh.radial_segments = 16
	var flame := MeshInstance3D.new()
	flame.name = "Flame%d" % index
	flame.mesh = mesh
	flame.material_override = _flame_material()
	flame.position = at
	flame.scale = Vector3.ONE * 0.001
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.visible = false
	bank.add_child(flame)
	return flame


static func _add_spark(bank: Node3D, index: int, at: Vector3) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.014
	mesh.height = 0.028
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(0.48, 0.78, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.54, 0.83, 1.0)
	mat.emission_energy_multiplier = 2.0
	mat.render_priority = 3
	var spark := MeshInstance3D.new()
	spark.name = "Spark%d" % index
	spark.mesh = mesh
	spark.material_override = mat
	spark.position = at
	spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spark.visible = false
	bank.add_child(spark)
	return spark


static func _add_combustion_light(bank: Node3D, index: int, at: Vector3, bore: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = "CombustionLight%d" % index
	light.position = at
	light.omni_range = bore * 0.64
	light.light_color = Color(1.0, 0.72, 0.4)
	light.light_energy = 0.0
	light.shadow_enabled = false # a flash this short is not worth a shadow map, and it would flicker
	light.visible = false
	bank.add_child(light)
	return light


static func _update_shadow_lod(m: Node3D) -> void:
	# Cull shadow casting from internal and inspection parts: shadows should only be cast by covers and exteriors.
	for shell in m._inspection_shells:
		_set_shadow_off(shell)
	for piston in m._pistons:
		_set_shadow_off(piston)
	for rod in m._rods:
		_set_shadow_off(rod)
	for v in m._valves:
		_set_shadow_off(v.node)
	for c in m._cams:
		_set_shadow_off(c.node)
	if m._crank_node != null:
		_set_shadow_off(m._crank_node)


static func _set_shadow_off(node: Node) -> void:
	if node is GeometryInstance3D:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_set_shadow_off(child)


# One material per flame: the colour changes every frame with the gas temperature.
static func _flame_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/model/engine/chamber_flame.gdshader")
	mat.render_priority = 2
	return mat


static func update_combustion(m: Node3D, cyls: Array, delta: float) -> void:
	var dt := maxf(delta, 0.0)
	for i in mini(cyls.size(), m._flames.size()):
		var c = cyls[i]
		var chamber: Dictionary = m._chambers[i]
		var bore: float = chamber.bore
		var cycle := 360.0 if c is TwoStrokeCylinder else 720.0
		var angle := fposmod(float(c.phi) + 90.0, cycle) - 90.0
		var firing := floori((float(c.phi) + 90.0) / cycle)
		var new_cycle := firing != int(chamber.get("firing", firing))
		chamber.firing = firing
		# A cut or quenched charge can have zero remaining energy without
		# burning it. The solver tracks the actual fraction separately.
		var fraction := 0.0
		if c.burn_energy > 0.0 and angle < 160.0:
			fraction = clampf(float(c._burnt), 0.0, 1.0)
			if fraction == 0.0 and c.burn_energy_left > 0.0:
				fraction = clampf(1.0 - c.burn_energy_left / c.burn_energy, 0.0, 1.0)
		var previous: float = 0.0 if new_cycle else m._burn_seen[i]
		if new_cycle:
			m._spark_left[i] = 0.0
			m._flame_level[i] = 0.0
		var ignited := previous == 0.0 and fraction > 0.0
		m._burn_seen[i] = fraction
		var target := 0.0
		if fraction > previous:
			# A fast burn can pass through the entire bright phase between frames.
			target = pow(sin(PI * clampf(0.5, previous, fraction)), 0.6)
			m._flame_front[i] = sqrt(fraction)
		if fraction <= 0.0:
			m._flame_front[i] = 0.0
			m._flame_level[i] = 0.0
			m._spark_left[i] = 0.0
		m._flame_level[i] = maxf(target, m._flame_level[i] - dt / FLAME_FADE)
		m._spark_left[i] = SPARK_FLASH_TIME if ignited else maxf(m._spark_left[i] - dt, 0.0)
		var glow: float = m._flame_level[i]
		var flash: float = m._spark_left[i] / SPARK_FLASH_TIME
		var heat := smoothstep(FLAME_COOL_K, FLAME_HOT_K, float(c.temp))
		var flame: MeshInstance3D = m._flames[i]
		var spark: MeshInstance3D = m._sparks[i]
		var lamp: OmniLight3D = m._spark_lights[i]
		var piston: Node3D = chamber.piston
		var crown: float = piston.position.y + chamber.crown
		var height: float = chamber.roof - crown
		flame.visible = height > 0.0001 and (glow > 0.01 or flash > 0.0)
		spark.visible = flame.visible and flash > 0.0
		lamp.visible = flame.visible
		var radius := bore * lerpf(FLAME_MIN_SCALE, FLAME_MAX_SCALE, m._flame_front[i])
		flame.scale = Vector3(radius, maxf(height, 0.0001), radius)
		flame.position.y = crown + height * 0.5
		if not flame.visible:
			continue
		var mat: ShaderMaterial = flame.material_override
		mat.set_shader_parameter("glow", glow)
		mat.set_shader_parameter("heat", heat)
		mat.set_shader_parameter("flash", flash)
		mat.set_shader_parameter("progress", fraction)
		mat.set_shader_parameter("phase", angle * 0.08 + i * 2.4)
		var gap := minf(0.014, height * 0.5)
		spark.position.y = chamber.roof - gap
		spark.scale.y = gap / 0.014
		lamp.position.y = flame.position.y
		lamp.light_energy = SPARK_LIGHT_ENERGY * maxf(flash, glow * 0.7)
		lamp.light_color = Color(1.0, lerpf(0.38, 0.72, heat), 0.16).lerp(Color(0.5,0.72,1.0), flash)


# ---- what a test (or a HUD) can ask about the combustion ----
static func flame_count(m: Node3D) -> int:
	return m._flames.size()


static func flame_visible(m: Node3D, i: int) -> bool:
	return i >= 0 and i < m._flames.size() and m._flames[i].visible


static func flame_radius(m: Node3D, i: int) -> float:
	return m._flames[i].scale.x if i >= 0 and i < m._flames.size() else 0.0


static func flame_position(m: Node3D, i: int) -> Vector3:
	return m._flames[i].global_position if i >= 0 and i < m._flames.size() else Vector3.ZERO


# Local (bank) space, so a test can see the flame is inside the chamber rather than in the head or the crankcase.
static func chamber_local(m: Node3D, i: int) -> Dictionary:
	if i < 0 or i >= m._chambers.size():
		return {}
	var c: Dictionary = m._chambers[i]
	var piston: Node3D = c.piston
	var crown: float = float(c.roof)
	if piston != null:
		crown = piston.position.y + float(c.crown)
	return {"crown": crown, "roof": float(c.roof), "bore": float(c.bore)}


static func flame_local(m: Node3D, i: int) -> Dictionary:
	if i < 0 or i >= m._flames.size():
		return {}
	var f: MeshInstance3D = m._flames[i]
	return {"bottom": f.position.y - f.scale.y * 0.5, "top": f.position.y + f.scale.y * 0.5, "radius": f.scale.x}


static func chamber_plug(m: Node3D, i: int) -> Vector3:
	if i < 0 or i >= m._chambers.size():
		return Vector3.ZERO
	var c: Dictionary = m._chambers[i]
	return c.bank.to_global(Vector3(c.x, c.roof, 0.0))


static func combustion_light_energy(m: Node3D, i: int) -> float:
	return m._spark_lights[i].light_energy if i >= 0 and i < m._spark_lights.size() and m._spark_lights[i].visible else 0.0


static func spark_visible(m: Node3D, i: int) -> bool:
	return i >= 0 and i < m._sparks.size() and m._sparks[i].visible
