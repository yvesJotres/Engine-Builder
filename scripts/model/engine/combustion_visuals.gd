extends RefCounted

# The combustion drawn inside each cylinder for EngineModel: the flame disc, the spark and the flash light, the shadow culling of
# internal parts, and the per-frame update from the sim's burn state. Moved out of engine_model.gd unchanged (a pure move: same
# code, same node names, same creation order). Every function takes the model as `m` and the state stays on the model (_flames,
# _sparks, _spark_lights, _spark_left, _burn_seen, _flame_level, _flame_front, _chambers, ...), so nothing outside this file
# changes how it reaches them. Preloaded, not class_name, like the other model helpers.

# Combustion, drawn from the simulation's own burn state: the charge lights at the plug, the flame front fills the
# chamber as burn_energy_left falls, and the colour follows the gas temperature. The flame is a glow, not a combustion
# model - its SIZE is chosen to read on a 5 cm bore, its TIMING and heat are the simulation's. The spark is a flash plus
# a light, so it still shows with the covers on: the covers hide the flame, they cannot hide the light through them.
const FLAME_COOL_K := 1500.0 # K, a rich flame just after the spark: deep orange
const FLAME_HOT_K := 2500.0 # K, a fully burned charge at its peak: yellow-white
const FLAME_MIN_SCALE := 0.18 # bore radii: the kernel at the plug
const FLAME_MAX_SCALE := 0.49 # bore radii: the front reaching the barrel wall, never through it
const FLAME_FADE := 0.05 # s the glow takes to die once the burn is over
const SPARK_FLASH_TIME := 0.06 # s, long enough to read at 60 fps instead of flickering on a frame boundary
const SPARK_LIGHT_ENERGY := 4.0 # the flash's light, bright enough to light the head from inside


# The chamber's flame and spark, built inside the cylinder's own bank frame. The plug sits in the head, so its electrode
# is at the chamber roof: the flame is centred there and grows down into the bore.
static func _add_combustion(m: Node3D, bank: Node3D, x: float, bore: float, deck: float) -> void:
	var roof := deck - 0.01 # the head's underside, where the plug's electrode reaches into the charge
	var index: int = m._flames.size()
	var piston: Node3D = m._pistons.back() if not m._pistons.is_empty() else null
	m._flames.append(_add_flame(bank, index, Vector3(x, roof, 0.0)))
	m._sparks.append(_add_spark(bank, index, Vector3(x, roof - 0.02, 0.0)))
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
	mesh.radius = 0.035
	mesh.height = 0.07
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(0.85, 0.95, 1.0, 1.0)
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
	light.omni_range = bore * 2.6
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
static func _flame_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 0.5, 0.12, 0.0)
	mat.disable_receive_shadows = true
	return mat


# Fires the flame and the spark from the simulation's own numbers. cyls are the sim's cylinders (Cylinder or
# TwoStrokeCylinder: both carry burn_energy, burn_energy_left and temp). Call after update_crank, so the chamber is where
# the piston has just put it.
static func update_combustion(m: Node3D, cyls: Array, delta: float) -> void:
	if m._flames.is_empty():
		return
	for i in mini(cyls.size(), m._flames.size()):
		var c = cyls[i]
		var total: float = float(c.burn_energy)
		var left: float = float(c.burn_energy_left)
		var temp: float = float(c.temp)
		var bore: float = m._chambers[i].bore
		var fraction := 0.0
		if total > 1e-9:
			fraction = clampf(1.0 - left / total, 0.0, 1.0)
		# the charge lights: burn_energy_left starts falling. That instant is the spark.
		if fraction > 0.0 and m._burn_seen[i] <= 0.0:
			m._spark_left[i] = SPARK_FLASH_TIME
		m._burn_seen[i] = fraction
		# Two things, kept apart because they are two different facts: the FRONT grows with the burned fraction (a
		# sphere of flame from the plug, sqrt of the burned mass by volume), and the BRIGHTNESS peaks part way through,
		# when the burn is fastest. The burn ends at frame N, so the glow is held for FLAME_FADE instead of snapping.
		var target := 0.0
		if fraction > 0.0 and fraction < 1.0:
			target = pow(sin(PI * fraction), 0.6)
			m._flame_front[i] = sqrt(fraction)
		elif fraction <= 0.0:
			m._flame_front[i] = 0.0 # the charge was reset for a new cycle
		m._flame_level[i] = target if target >= m._flame_level[i] else maxf(target, m._flame_level[i] - delta / FLAME_FADE)
		var glow: float = m._flame_level[i]
		var heat := clampf((temp - FLAME_COOL_K) / (FLAME_HOT_K - FLAME_COOL_K), 0.0, 1.0) if temp > 0.0 else 0.5
		var flame: MeshInstance3D = m._flames[i]
		flame.visible = glow > 0.01
		# contained: the chamber is between the crown at this crank angle and the head, and inside the bore
		var piston: Node3D = m._chambers[i].piston
		var crown: float = float(m._chambers[i].roof)
		if piston != null:
			crown = piston.position.y + float(m._chambers[i].crown)
		var height := maxf(float(m._chambers[i].roof) - crown, 0.004)
		var r := bore * lerpf(FLAME_MIN_SCALE, FLAME_MAX_SCALE, m._flame_front[i])
		flame.scale = Vector3(maxf(r, 0.001), height, maxf(r, 0.001))
		flame.position.y = crown + height * 0.5
		var mat: StandardMaterial3D = flame.material_override
		mat.albedo_color = Color(1.0, lerpf(0.32, 0.82, heat), lerpf(0.05, 0.5, heat), glow)
		m._spark_left[i] = maxf(m._spark_left[i] - delta, 0.0)
		var flash: float = m._spark_left[i] / SPARK_FLASH_TIME
		m._sparks[i].visible = flash > 0.0
		# the light is the spark's flash AND the burn's glow: with the covers on, the flame is hidden inside the head but
		# the light it makes is not, so the engine flashes from the combustion rather than only from the spark plug
		m._spark_lights[i].visible = flash > 0.0 or glow > 0.02
		if m._spark_lights[i].visible:
			m._spark_lights[i].light_energy = SPARK_LIGHT_ENERGY * maxf(flash, glow * 0.7)
			m._spark_lights[i].light_color = Color(1.0, lerpf(0.5, 0.82, heat), lerpf(0.15, 0.55, heat))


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
