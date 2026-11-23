extends SceneTree
# t_0c001c86: does AudioStreamPlayer3D round-trip unit_size / max_distance bit-exactly?
func _init() -> void:
	var p := AudioStreamPlayer3D.new()
	p.unit_size = 12.3
	p.max_distance = 100.0 * 12.3
	print("unit_size: set 12.3 -> readback %.17f (equal: %s)" % [p.unit_size, p.unit_size == 12.3])
	print("max_distance: set %.17f -> readback %.17f (equal: %s)" % [100.0 * 12.3, p.max_distance, p.max_distance == 100.0 * 12.3])
	p.unit_size = 15.0
	p.max_distance = 1500.0
	print("control 15.0: unit equal %s max equal %s" % [p.unit_size == 15.0, p.max_distance == 1500.0])
	quit(0)
