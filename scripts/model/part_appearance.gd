extends RefCounted

const PARTS := {
	"body": "Tank and bodywork",
	"frame": "Frame",
	"swingarm": "Swingarm",
	"wheels": "Wheel rims",
	"forks": "Fork legs",
	"calipers": "Brake calipers",
	"covers": "Engine covers",
	"pipes": "Exhaust pipes",
	"muffler": "Muffler can",
}
const LAYERED := ["metallic", "pearl", "candy"]
const PAINT := ["matte", "satin", "gloss", "metallic", "pearl", "candy"]
const Wear := preload("res://scripts/model/wear.gd")
const FINISHES := {
	"factory": ["Factory", 0.0, 0.0, Color.TRANSPARENT],
	"matte": ["Matte", 0.77, 0.0, Color("21232a")],
	"satin": ["Satin", 0.46, 0.025, Color("727984")],
	"gloss": ["Gloss", 0.25, 0.02, Color("393f4a")],
	"metallic": ["Metallic", 0.32, 0.57, Color("8093ab")],
	"pearl": ["Pearl", 0.29, 0.24, Color("e8ecef")],
	"candy": ["Candy", 0.245, 0.44, Color("ba1231")],
	"brushed": ["Brushed titanium", 0.37, 0.76, Color("a6a3a0")],
	"polished": ["Polished steel", 0.17, 0.89, Color("d3d8df")],
}
const BASE := &"appearance_base_materials"
const FACTORY_DIR := "res://assets/appearance"

static func factory_colors(vehicle_id: String) -> Dictionary:
	var path := FACTORY_DIR.path_join(vehicle_id.validate_filename() + ".json")
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not data.get("variants") is Dictionary:
		push_warning("Invalid factory color file " + path)
		return {}
	if not data.variants.has(data.get("default", "")):
		push_warning("Factory color default is missing in " + path)
		return {}
	for id in data.variants:
		var variant: Variant = data.variants[id]
		if not variant is Dictionary or not variant.get("name") is String or not variant.get("parts") is Dictionary:
			push_warning("Invalid factory color variant in " + path)
			return {}
		for part in variant.parts:
			var style: Variant = variant.parts[part]
			if not PARTS.has(part) or not style is Dictionary:
				push_warning("Invalid factory color part in " + path)
				return {}
			if style.has("color"):
				style["color"] = Color.from_string(style.color, Color.WHITE)
			for zone in style.get("accents", {}):
				style.accents[zone] = Color.from_string(style.accents[zone], Color.WHITE)
	return data

static func apply(root: Node3D, overrides: Dictionary, samples: Dictionary) -> void:
	if root == null:
		return
	preload("res://scripts/model/parts/mesh_finish.gd").apply(root)
	var variants := {}
	for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null or node.is_queued_for_deletion():
			continue
		var part := _part(node, root)
		if part.is_empty():
			continue
		var settings: Dictionary = overrides.get(part, {})
		var zone := _body_zone(node) if settings.has("accents") else ""
		var accent: Variant = settings.accents.get(zone) if not zone.is_empty() else null
		var style_key := part
		if accent is Color:
			settings = settings.duplicate()
			settings["color"] = accent
			style_key += "/" + zone
		var base := node.get_meta(BASE, []) as Array
		if not samples.has(part):
			var source: Material = base[0] if not base.is_empty() else node.material_override
			if source == null and node.mesh.get_surface_count() > 0:
				source = node.mesh.surface_get_material(0)
			if source is StandardMaterial3D:
				samples[part] = source.albedo_color
		if base.is_empty():
			if settings.is_empty():
				continue
			base.append(node.material_override)
			for surface in node.mesh.get_surface_count():
				base.append(node.get_surface_override_material(surface))
			node.set_meta(BASE, base)
		if base[0] is StandardMaterial3D:
			var original := base[0] as StandardMaterial3D
			# Exhaust heat uses material_overlay, independent of the finish.
			node.material_override = _variant(original, style_key, settings, variants)
		elif base[0] == null:
			for surface in node.mesh.get_surface_count():
				var original: Material = base[surface + 1]
				if original == null:
					original = node.mesh.surface_get_material(surface)
				if original is StandardMaterial3D:
					node.set_surface_override_material(surface, base[surface + 1] if settings.is_empty()
						else _variant(original, style_key, settings, variants))

static func _variant(original: StandardMaterial3D, part: String, settings: Dictionary, variants: Dictionary) -> Material:
	if settings.is_empty():
		return original
	var key := "%s/%s" % [part, original.get_instance_id()]
	if variants.has(key):
		return variants[key]
	var finish := str(settings.get("finish", "factory"))
	var kind := part.get_slice("/",0)
	if finish in LAYERED:
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://scripts/model/shell_paint.gdshader") if original.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else preload("res://scripts/model/vehicle_paint.gdshader")
		var tint: Color = settings.get("color", original.albedo_color)
		paint.set_shader_parameter("pigment",Color(tint,original.albedo_color.a))
		paint.set_shader_parameter("finish",LAYERED.find(finish))
		paint.set_shader_parameter("flakes",preload("res://assets/surfaces/flakes.res"))
		paint.set_shader_parameter("peel",Wear.texture("paint_normal"))
		if original.albedo_texture and original.albedo_texture != Wear.texture("heat"):
			paint.set_shader_parameter("decals",original.albedo_texture)
			paint.set_shader_parameter("uv_transform",Vector4(original.uv1_scale.x,original.uv1_scale.y,original.uv1_offset.x,original.uv1_offset.y))
		variants[key] = paint
		return paint
	var material := original.duplicate() as StandardMaterial3D
	_style(material, settings)
	if finish in PAINT or finish in ["polished","brushed"]:
		# Only replace our generated surface maps. Retain imported UVs and decals.
		if original.normal_texture in Wear.MAPS.values():
			material.normal_texture = null
			material.roughness_texture = null
			material.ao_texture = null
			material.ao_enabled = false
			material.metallic_texture = null
			if original.albedo_texture == Wear.texture("heat"):
				material.albedo_texture = null
		if finish in ["polished","brushed"]:
			Wear.apply(material, "polished" if finish == "polished" else "steel")
			material.clearcoat_enabled = false
		else:
			Wear.apply(material, "paint")
			material.clearcoat_enabled = finish == "gloss"
			material.clearcoat = 1.0
			material.clearcoat_roughness = 0.12
			material.metallic_specular = 0.5
	elif kind == "body":
		Wear.apply(material, "paint")
	variants[key] = material
	return material

static func _style(material: StandardMaterial3D, settings: Dictionary) -> void:
	var finish := str(settings.get("finish", "factory"))
	if FINISHES.has(finish) and finish != "factory":
		material.roughness = FINISHES[finish][1]
		material.metallic = FINISHES[finish][2]
		if finish not in PAINT:
			material.albedo_color = Color(FINISHES[finish][3],material.albedo_color.a)
	var tint: Variant = settings.get("color")
	if tint is Color:
		material.albedo_color = Color(tint.r, tint.g, tint.b, material.albedo_color.a)

static func _part(node: MeshInstance3D, root: Node3D) -> String:
	var part := str(node.name)
	if node.has_meta(&"appearance_part"):
		return node.get_meta(&"appearance_part")
	if part in ["SilencerSleeve", "SilencerCap"]:
		return "muffler"
	if part == "SilencerBox":
		return "pipes"
	if _begins(part, ["TankShell", "TailCowl", "FrontFender", "SidePanel"]):
		return "body"
	if _begins(part, ["Frame", "HeadTube", "SeatRail", "Subframe", "PivotPlate", "TankRail"]):
		return "frame"
	if _begins(part, ["Swingarm", "AxleHousing"]) and part != "SwingarmKey":
		return "swingarm"
	if _begins(part, ["RimBarrel", "RimSpoke", "RimHub"]):
		return "wheels"
	if _begins(part, ["ForkUpper", "ForkLower", "ForkAxleCasting"]):
		return "forks"
	if _begins(part, ["CrankcaseCover", "ClutchCover", "CrankEndCover", "AlternatorCover",
			"HeadCover", "RockerCover", "SideCover", "OilFilterCover"]):
		return "covers"
	var parent := node.get_parent()
	while parent != null and parent != root:
		var name := str(parent.name)
		if name == "AuthoredRim":
			return "wheels"
		if name == "AuthoredTankShell":
			return "body"
		if name == "AuthoredMuffler":
			return "muffler"
		if _begins(name, ["FrontCaliper", "RearCaliper"]) or (name.ends_with("Caliper") and _begins(name, ["Front", "Rear"])):
			return "calipers" if _begins(part, ["Half", "Jaw", "Bridge", "Body"]) else ""
		parent = parent.get_parent()
	return ""

static func _begins(name: String, prefixes: Array) -> bool:
	for prefix in prefixes:
		if name.begins_with(prefix):
			return true
	return false

static func _body_zone(node: MeshInstance3D) -> String:
	var name := str(node.name)
	if name.begins_with("FrontFender"):
		return "front_fender"
	if name.begins_with("TailCowl"):
		return "tail"
	if name.begins_with("SidePanel"):
		return "side_panels"
	return ""
