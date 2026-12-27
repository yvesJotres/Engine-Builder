extends SceneTree

# Dumps the R6 exhaust reference points and centre-lines for the high-resolution overlay workbench.
# Run: godot --headless --path . -s tools/diagnostics/export_r6_reference_model.gd

const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")
const OUT := "res://tools/diagnostics/out/r6_reference_model.json"


func _init() -> void:
	await process_frame
	var built: Dictionary = await Scene.build(self, "yamaha_yzf_r6")
	var layout: ExhaustLayout = built.layout
	var dt: Drivetrain = built.drivetrain
	var exhaust: Node3D = built.exhaust
	var points := {}
	var polylines := []
	var box_index := 0
	var colors := {"primary": [225, 60, 50], "secondary": [245, 145, 45], "collector": [150, 80, 210],
		"muffler": [45, 180, 90], "tail": [120, 120, 125], "catalyst": [40, 120, 225]}
	for pipe in layout.pipes:
		if pipe.pts.is_empty():
			continue
		var pts := []
		for p in pipe.pts:
			pts.append([p.x, p.y, p.z])
		polylines.append({"name": pipe.name, "kind": pipe.kind, "color": colors.get(pipe.kind, [180, 180, 180]),
			"points": pts})
		if pipe.kind == "primary":
			points["port%d" % (pipe.cyl + 1)] = [pipe.pts[0].x, pipe.pts[0].y, pipe.pts[0].z]
			for side in [-0.25, 0.25]:
				points["stud%d%s" % [pipe.cyl + 1, "L" if side < 0.0 else "R"]] = [
					pipe.pts[0].x + side, 2.245625, 1.105032]
		if pipe.kind == "muffler" and pipe.pts.size() >= 2:
			points["can_front_center"] = [pipe.pts[0].x, pipe.pts[0].y, pipe.pts[0].z]
			points["can_mid_center"] = [pipe.pts[0].lerp(pipe.pts[-1], 0.5).x, pipe.pts[0].lerp(pipe.pts[-1], 0.5).y,
				pipe.pts[0].lerp(pipe.pts[-1], 0.5).z]
			points["can_rear_center"] = [pipe.pts[-1].x, pipe.pts[-1].y, pipe.pts[-1].z]
		if pipe.kind == "tail" and not pipe.pts.is_empty():
			points["tail_outlet"] = [pipe.pts[0].x, pipe.pts[0].y, pipe.pts[0].z]
		if pipe.kind == "catalyst" and not pipe.pts.is_empty():
			box_index += 1
			points["box_lane_front%d" % box_index] = [pipe.pts[0].x, pipe.pts[0].y, pipe.pts[0].z]
			var rear: Vector3 = pipe.pts[-1]
			points["box_rear%d" % box_index] = [rear.x, rear.y, rear.z]
			var top_centre := Vector3(0.0, pipe.pts[0].y + ExhaustR6.BOX_HALF_HEIGHT * Units.MM_TO_SCENE,
				(pipe.pts[0].z + rear.z) * 0.5 + 0.34 * (pipe.pts[0].z - rear.z))
			points["box_top_center"] = [top_centre.x, top_centre.y, top_centre.z]
	# The visible header inlets on the box face are the two stacked secondary ends (BN6 outer/inner pairs),
	# not the two catalyst-lane fronts behind the box face.
	var inlet_ends: Array[PackedVector3Array] = []
	for pipe in layout.pipes:
		if pipe.kind == "secondary" and not pipe.pts.is_empty():
			inlet_ends.append(PackedVector3Array([pipe.pts[-1]]))
	inlet_ends.sort_custom(func(a: PackedVector3Array, b: PackedVector3Array) -> bool: return a[0].y < b[0].y)
	for i in inlet_ends.size():
		points["box_front%d" % (i + 1)] = [inlet_ends[i][0].x, inlet_ends[i][0].y, inlet_ends[i][0].z]
	for name in ["R6BoxMount1", "R6BoxMount2", "LambdaBoss", "LambdaBoss2", "R6SilencerHanger"]:
		var node := exhaust.get_node_or_null(name) as Node3D
		if node != null:
			points[name] = [node.global_position.x, node.global_position.y, node.global_position.z]
	points["axle_rear"] = [dt.rear_axle.x, dt.rear_axle.y, dt.rear_axle.z]
	points["axle_front"] = [dt.front_axle.x, dt.front_axle.y, dt.front_axle.z]
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify({"bike": "yamaha_yzf_r6", "units": "scene (1 unit = 100 mm)",
		"points": points, "polylines": polylines}, "\t"))
	f.close()
	print("Wrote %s (%d points, %d polylines)" % [OUT, points.size(), polylines.size()])
	built.world.queue_free()
	quit()
