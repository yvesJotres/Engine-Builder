class_name Materials
extends RefCounted

# Every material the model is drawn with, in one place. Geometry code asks for a name - "steel", "alu", "tyre" - instead of
# carrying its own colour literal, so a bike that looks right in the chassis looks right in the engine, and changing the
# palette is one edit rather than thirty.
#
# The named materials are shared, cached instances: the renderer batches better when two parts are the same material
# resource. Anything that must differ per part (the exhaust's per-pipe heat glow) asks for custom() and gets a fresh
# material it may then mutate.
#
# Colours are sRGB albedo. The palette is tuned for the dyno cell's lighting: a dark room with a soft key light, so metals
# sit around 0.5-0.75 or they read as chalk.

const PALETTE := {
	"bearing_race": {"colour": Color(0.34, 0.36, 0.40), "roughness": 0.27, "metallic": 0.91},
	"sprocket": {"colour": Color(0.12, 0.13, 0.15), "roughness": 0.35, "metallic": 0.73},
	"cable_jacket": {"colour": Color(0.095, 0.10, 0.11), "roughness": 0.54, "metallic": 0.0},
	"clutch_reservoir": {"colour": Color(0.84, 0.78, 0.55), "roughness": 0.35, "metallic": 0.0},
	"steel": {"colour": Color(0.45, 0.45, 0.48), "roughness": 0.40, "metallic": 0.92},
	"alu": {"colour": Color(0.70, 0.70, 0.72), "roughness": 0.30, "metallic": 0.88},
	"chrome": {"colour": Color(0.92, 0.92, 0.95), "roughness": 0.15, "metallic": 0.95, "clearcoat": 1.0, "clearcoat_roughness": 0.05},
	"cast": {"colour": Color(0.52, 0.52, 0.55), "roughness": 0.62, "metallic": 0.77},
	"titanium": {"colour": Color(0.48, 0.50, 0.52), "roughness": 0.35, "metallic": 0.89},
	"dark": {"colour": Color(0.15, 0.15, 0.17), "roughness": 0.60, "metallic": 0.20},
	"black": {"colour": Color(0.08, 0.09, 0.11), "roughness": 0.55, "metallic": 0.0},
	"tyre": {"colour": Color(0.14, 0.14, 0.15), "roughness": 0.80, "metallic": 0.0}, # dark grey, so the tread keeps its shape under light
	"rubber": {"colour": Color(0.12, 0.12, 0.13), "roughness": 0.90, "metallic": 0.0},
	"soot": {"colour": Color(0.015, 0.015, 0.017), "roughness": 0.95, "metallic": 0.0}, # the inside of an exhaust
	"copper": {"colour": Color(0.72, 0.45, 0.25), "roughness": 0.50, "metallic": 0.80},
	"cork": {"colour": Color(0.55, 0.40, 0.25), "roughness": 0.90, "metallic": 0.0},
	"header": {"colour": Color(0.74, 0.74, 0.78), "roughness": 0.40, "metallic": 0.50},
	"catalyst": {"colour": Color(0.50, 0.38, 0.28), "roughness": 0.60, "metallic": 0.30},
	"canister": {"colour": Color(0.36, 0.37, 0.42), "roughness": 0.40, "metallic": 0.40},
	"clamp": {"colour": Color(0.45, 0.45, 0.50), "roughness": 0.45, "metallic": 0.55},
	"glass": {"colour": Color(0.85, 0.88, 0.92), "roughness": 0.08, "metallic": 0.10},
	"reservoir": {"colour": Color(0.72, 0.69, 0.55), "roughness": 0.55, "metallic": 0.0}, # brake fluid cup, amber plastic
	"clip": {"colour": Color(0.8, 0.8, 0.2), "roughness": 0.40, "metallic": 0.45}, # chain clip link, yellow so it reads
	"gear": {"colour": Color(0.55, 0.55, 0.6), "roughness": 0.35, "metallic": 0.70},
	"rubber_grip": {"colour": Color(0.10, 0.10, 0.11), "roughness": 0.95, "metallic": 0.0},
}

static var _cache := {}


# A named material, shared and cached. The same name always returns the same resource: callers must not mutate it.
static func named(material_name: String) -> StandardMaterial3D:
	if _cache.has(material_name):
		return _cache[material_name]
	if not PALETTE.has(material_name):
		push_error("Materials: no material called '%s'" % material_name)
		return custom(Color.MAGENTA, 0.5)
	var entry: Dictionary = PALETTE[material_name]
	var metallic: float = float(entry["metallic"]) if entry.has("metallic") else 0.0
	var material := custom(entry["colour"], float(entry["roughness"]), metallic)
	const Wear := preload("res://scripts/model/wear.gd")
	match material_name:
		"tyre", "rubber", "rubber_grip", "cable_jacket":
			Wear.apply(material, "rubber")
		"cast":
			Wear.apply(material, "cast")
		"chrome", "bearing_race":
			Wear.apply(material, "polished")
		"dark":
			Wear.apply(material, "steel")
		_:
			if metallic >= 0.35:
				Wear.apply(material, "steel")
	if entry.has("clearcoat"):
		material.clearcoat_enabled = true
		material.clearcoat = float(entry["clearcoat"])
		material.clearcoat_roughness = float(entry.get("clearcoat_roughness", 0.1))
	material.resource_name = material_name
	_cache[material_name] = material
	return material


# Restrict the lathe finish to the friction ring. Other wheel hardware
# continues to share the original steel, including the ABS pickup ring.
static func brake_track(base: Material) -> ShaderMaterial:
	var track := ShaderMaterial.new()
	track.shader = preload("res://scripts/model/bike/parts/brake_track.gdshader")
	if base is StandardMaterial3D:
		track.set_shader_parameter("steel",base.albedo_color)
	return track


# A fresh material for a part that has to differ from the palette: the exhaust's per-pipe glow, a tinted light, a dev
# overlay. Not cached, not shared - the caller owns it and may change it.
static func custom(colour: Color, roughness: float, metallic := 0.0, vertex_colours := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = roughness
	material.metallic = metallic
	material.vertex_color_use_as_albedo = vertex_colours
	return material


# Unlit near-black, for the inside of a pipe: no light reaches it, and pretending otherwise makes a bore read as a face.
static func unlit(colour := Color(0.015, 0.015, 0.017)) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


# The palette as plain colours, for the few places that need an albedo without a material (a HUD swatch, a light tint).
static func colour_of(material_name: String) -> Color:
	if not PALETTE.has(material_name):
		return Color.MAGENTA
	return PALETTE[material_name]["colour"]


static func steel() -> StandardMaterial3D: return named("steel")
static func alu() -> StandardMaterial3D: return named("alu")
static func chrome() -> StandardMaterial3D: return named("chrome")
static func cast() -> StandardMaterial3D: return named("cast")
static func titanium() -> StandardMaterial3D: return named("titanium")
static func dark() -> StandardMaterial3D: return named("dark")
static func black() -> StandardMaterial3D: return named("black")
static func tyre() -> StandardMaterial3D: return named("tyre")
static func rubber() -> StandardMaterial3D: return named("rubber")
static func soot() -> StandardMaterial3D: return named("soot")
static func copper() -> StandardMaterial3D: return named("copper")
static func cork() -> StandardMaterial3D: return named("cork")
static func glass() -> StandardMaterial3D: return named("glass")
