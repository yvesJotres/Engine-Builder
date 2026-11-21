extends SceneTree

func _init() -> void:
	for c in ClassDB.class_get_integer_constant_list("AudioStreamWAV"):
		print("const: ", c)
	var w := AudioStreamWAV.new()
	for p in w.get_property_list():
		if p.name in ["format", "stereo", "loop_mode", "mix_rate", "data"]:
			print("prop: ", p.name, " value: ", w.get(p.name))
	quit(0)
