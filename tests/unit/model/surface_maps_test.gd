extends SceneTree

const Wear := preload("res://scripts/model/wear.gd")
const Appearance := preload("res://scripts/model/part_appearance.gd")
var failures := 0

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", why)

func _init() -> void:
	for kind in ["steel","cast","rubber","paint","floor"]:
		var img := Wear.texture(kind+"_normal").get_image()
		check(img.has_mipmaps() and img.get_size() == Vector2i(512,512),kind+" resolution and mip chain")
		var variance := 0.0
		for y in range(0,512,13):
			for x in range(0,512,17):
				var c := img.get_pixel(x,y)
				var n := Vector3(c.r,c.g,c.b)*2.0-Vector3.ONE
				check(absf(n.length()-1.0)<0.017 and n.z > 0.0,kind+" unit normal")
				variance += n.x*n.x+n.y*n.y
		check(variance > 0.2,kind+" non-flat")
	var metal := Materials.steel()
	check(metal.roughness_texture == metal.metallic_texture and metal.roughness_texture != null,"shared packed map")
	check(metal.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_GREEN and metal.metallic_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_BLUE,"roughness and metal channels")
	check(Materials.tyre().metallic == 0 and Materials.tyre().normal_enabled,"rubber dielectric")
	var paint := Materials.custom(Color.RED,0.4)
	Wear.apply(paint,"paint")
	check(paint.clearcoat_enabled and paint.albedo_color == Color.RED,"paint retains hue")
	var matte := Appearance._variant(paint,"body",{"finish":"matte"},{})
	check(not matte.clearcoat_enabled and paint.clearcoat_enabled,"matte override leaves base intact")
	var authored := StandardMaterial3D.new()
	authored.normal_texture = Wear.texture("rubber_normal")
	Wear.apply(authored,"steel")
	check(not authored.uv1_triplanar and authored.normal_texture == Wear.texture("rubber_normal"),"authored textures preserved")
	print("Surface maps ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
