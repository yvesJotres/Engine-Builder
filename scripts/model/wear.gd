# Baked, tileable linear data. Explicit dependencies keep the maps in exports.
extends RefCounted

const MAPS := {
	"steel": preload("res://assets/surfaces/steel.res"),
	"steel_normal": preload("res://assets/surfaces/steel_normal.res"),
	"cast": preload("res://assets/surfaces/cast.res"),
	"cast_normal": preload("res://assets/surfaces/cast_normal.res"),
	"rubber": preload("res://assets/surfaces/rubber.res"),
	"rubber_normal": preload("res://assets/surfaces/rubber_normal.res"),
	"paint": preload("res://assets/surfaces/paint.res"),
	"paint_normal": preload("res://assets/surfaces/paint_normal.res"),
	"heat": preload("res://assets/surfaces/heat.res"),
	"floor": preload("res://assets/surfaces/floor.res"),
	"floor_normal": preload("res://assets/surfaces/floor_normal.res"),
}
# Optical finish, projection frequency and bump scale are visual estimates.
const PROFILES := {
	"steel": ["steel",0.74,0.30],
	"polished": ["steel",0.82,0.15],
	"heat": ["steel",0.48,0.32],
	"cast": ["cast",1.08,0.49],
	"rubber": ["rubber",1.25,0.82],
	"paint": ["paint",0.88,0.34],
}

static func texture(kind: String) -> Texture2D:
	return MAPS[kind]

static func apply(mat: StandardMaterial3D, kind: String) -> void:
	# Keep authored materials and their UVs intact.
	if mat.albedo_texture or mat.roughness_texture or mat.normal_texture or mat.metallic_texture or mat.ao_texture:
		return
	var profile: Array = PROFILES[kind]
	var orm := texture(profile[0])
	mat.uv1_triplanar = true
	mat.uv1_triplanar_sharpness = 4.0
	mat.uv1_scale = Vector3.ONE * float(profile[1])
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.normal_enabled = true
	mat.normal_texture = texture(profile[0]+"_normal")
	mat.normal_scale = profile[2]
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.roughness_texture = orm
	if kind in ["cast","rubber"]:
		mat.ao_enabled = true
		mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.ao_texture = orm
	if kind in ["steel","polished","heat","cast"]:
		mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		mat.metallic_texture = orm
	if kind == "heat":
		mat.albedo_texture = texture("heat")
	elif kind == "rubber":
		mat.metallic = 0.0
		mat.metallic_specular = 0.34
	elif kind == "paint":
		# Godot's dielectric clearcoat adds a separate grazing-angle reflection.
		mat.clearcoat_enabled = true
		mat.clearcoat = 0.78
		mat.clearcoat_roughness = 0.16
