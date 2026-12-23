extends RefCounted

# The run of the ram air duct from the air box, past the steering head, to a mouth ahead of it in the fairing.
# Only for bikes whose duct layout is referenced (docs/fuel_system_references.md); the route and sizes are estimates.

# +1 is the rider's left
const SIDES := {"kawasaki_zx25r": [1.0], "kawasaki_zx25r_se": [1.0], "yamaha_yzf_r6": [-1.0, 1.0]}


static func build(host: Node3D, preset_id: String, mat: Material) -> void:
	var box: AABB = host.airbox
	if not SIDES.has(preset_id) or not box.has_volume():
		return
	var head := BikeForks.steer_point(host, -0.15)
	for side: float in SIDES[preset_id]:
		var start := Vector3(box.get_center().x + side * (box.size.x * 0.5 - 0.15), box.position.y + 0.25, box.end.z - 0.08)
		if preset_id.begins_with("kawasaki_zx25r"):
			start = Vector3(box.end.x + 0.17, box.position.y + 0.38, box.end.z) # the end of the air cleaner's elbow
		var beside := Vector3(side * 0.6, head.y, head.z - 0.1)
		var mouth := Vector3(side * 0.45, head.y - 0.1, head.z + 1.0)
		var run := PackedVector3Array([start, start.lerp(beside, 0.5) + Vector3(side * 0.15, 0, 0), beside, mouth])
		CableMesh.add(host, "RamDuct%d" % int(side), run, 0.14, mat)
		CableMesh.add(host, "RamMouth%d" % int(side), PackedVector3Array([mouth, mouth + Vector3(0, 0, 0.14)]), 0.19, mat)
