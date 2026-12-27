extends SceneTree

# Offline bake. Run with Godot --headless -s tools/bake_surfaces.gd.
# All channels are linear data except the gentle exhaust oxide tint.
const N := 512
const MASK := N-1
const DIR := "res://assets/surfaces/"
var rng := RandomNumberGenerator.new()

func _init() -> void:
	if OS.get_cmdline_user_args().has("flakes"):
		_bake_flakes()
		quit()
		return
	rng.seed = 77103
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var cloud := _field(0.025,51)
	var detail := _field(0.19,72)
	for kind in ["steel","cast","rubber","paint","floor"]:
		_bake(kind,cloud,detail)
	_bake_flakes()
	quit()

func _bake_flakes() -> void:
	# RG encode flake tilt, B carries the local concentration. Mips average
	# subpixel flakes toward a uniform film instead of flickering at distance.
	rng.seed = 18296
	var img := Image.create(N,N,false,Image.FORMAT_RGB8)
	for y in N:
		for x in N:
			var angle := rng.randf()*TAU
			var tilt := sqrt(rng.randf())*0.5
			img.set_pixel(x,y,Color(0.5+cos(angle)*tilt,0.5+sin(angle)*tilt,rng.randf()))
	_save(img,"flakes")

func _field(frequency: float, seed_value: int) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = frequency
	noise.fractal_octaves = 4
	return noise.get_seamless_image(N,N,false,false,0.2)

func _bake(kind: String, cloud: Image, detail: Image) -> void:
	var profile := PackedFloat32Array()
	profile.resize(N*N)
	var packed := Image.create(N,N,false,Image.FORMAT_RGB8)
	var normal := Image.create(N,N,false,Image.FORMAT_RGBA8 if kind == "paint" else Image.FORMAT_RGB8)
	var tint := Image.create(N,N,false,Image.FORMAT_RGB8)
	var scratches := PackedFloat32Array()
	scratches.resize(N*N)
	if kind == "steel":
		for i in 670:
			var sx := rng.randi_range(0,MASK)
			var sy := rng.randi_range(0,MASK)
			var slope := rng.randf_range(-0.23,0.23)
			var length := rng.randi_range(4,94)
			for j in length:
				var index := ((sy+roundi(j*slope)) & MASK)*N+((sx+j) & MASK)
				scratches[index] = sin(PI*j/length)
	for y in N:
		var brush := rng.randf()-0.5
		for x in N:
			var index := y*N+x
			var c := cloud.get_pixel(x,y).r
			var d := detail.get_pixel(x,y).r
			var grit := rng.randf()
			var pit := 1.0-smoothstep(0.08,0.32,d*0.7+grit*0.3)
			var h := 0.0
			var rough := 1.0
			var metal := 0.0
			match kind:
				"steel":
					var cut := scratches[index]
					var line := brush*0.42+detail.get_pixel(roundi(40.0+40.0*cos(TAU*x/N)),y).r*0.58
					h = 0.24*line+0.07*grit-0.55*cut
					rough = 0.62+0.24*c+0.19*line+0.19*cut
					metal = 0.99-0.15*smoothstep(0.5,0.93,c)-0.15*cut
					var oxide := smoothstep(0.32,0.86,c*0.85+d*0.15)
					var col := Color.WHITE.lerp(Color(0.98,0.87,0.73),oxide)
					tint.set_pixel(x,y,col.lerp(Color(0.77,0.79,0.94),smoothstep(0.76,1.0,oxide)))
				"cast":
					h = d*0.72+0.17*grit-0.31*pit
					rough = 0.7+0.18*c+0.12*d+0.15*pit
					metal = 0.69+0.26*d-0.37*pit
				"rubber":
					h = d*0.44+grit*0.18-0.24*pit
					rough = 0.69+0.25*c+0.14*grit+0.09*pit
				"paint":
					h = d*0.24+0.018*grit
					rough = 0.86+0.09*d+0.05*c
					metal = 1.0
				"floor":
					h = 0.35*d+0.21*grit-0.74*pit+0.25*c
					# The slab and room also use these seamless channels for large-scale weathering.
					packed.set_pixel(x,y,Color(c,grit,cloud.get_pixel(y,x).r))
			profile[index] = h
			if kind != "floor":
				packed.set_pixel(x,y,Color(1.0-0.32*pit,rough,metal))
	for y in N:
		for x in N:
			# Wrapped central differences keep bumps continuous across tile edges.
			var dx := profile[y*N+((x+1)&MASK)]-profile[y*N+((x-1)&MASK)]
			var dy := profile[((y+1)&MASK)*N+x]-profile[((y-1)&MASK)*N+x]
			var n := Vector3(-dx,dy,1.0).normalized()*0.5+Vector3.ONE*0.5
			normal.set_pixel(x,y,Color(n.x,n.y,n.z,profile[y*N+x]))
	_save(normal,kind+"_normal",true)
	_save(packed,kind)
	if kind == "steel":
		_save(tint,"heat")

func _save(image: Image, key: String, normals := false) -> void:
	image.generate_mipmaps(normals)
	var err := ResourceSaver.save(ImageTexture.create_from_image(image),DIR+key+".res",ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error(error_string(err))
		quit(1)
