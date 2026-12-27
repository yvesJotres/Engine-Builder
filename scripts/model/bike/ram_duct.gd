extends RefCounted

# The run of the ram air duct from the air box, past the steering head, to a mouth ahead of it in the fairing.
# Only for bikes whose duct layout is referenced (docs/fuel_system_references.md); the route and sizes are estimates.

static func build(host: Node3D, preset_id: String, mat: Material) -> void:
	var box: AABB = host.airbox
	var parts := Presets.oe_parts(preset_id)
	var sides: Array = parts.get("ram_duct_sides", []) # +1 is the rider's left
	if sides.is_empty() or not box.has_volume():
		return
	var head := BikeForks.steer_point(host, -0.15)
	for side: float in sides:
		var start := Vector3(box.get_center().x + side * (box.size.x * 0.5 - 0.15), box.position.y + 0.25, box.end.z - 0.08)
		if parts.get("air_cleaner") == "side_elbow":
			start = Vector3(box.end.x + 0.17, box.position.y + 0.38, box.end.z) # the end of the air cleaner's elbow
		var beside := Vector3(side * 0.6, head.y, head.z - 0.1)
		var mouth := Vector3(side * 0.45, head.y - 0.1, head.z + 1.0)
		var run := PackedVector3Array([start, start.lerp(beside, 0.5) + Vector3(side * 0.15, 0, 0), beside, mouth])
		CableMesh.add(host, "RamDuct%d" % int(side), run, 0.14, mat)
		CableMesh.add(host, "RamMouth%d" % int(side), PackedVector3Array([mouth, mouth + Vector3(0, 0, 0.14)]), 0.19, mat)
