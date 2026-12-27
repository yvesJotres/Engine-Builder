extends SceneTree

# Print the current R6 exhaust layout and the bike anchors for the reference pass.
# Run: godot --headless --path . -s tools/diagnostics/probe_r6_exhaust.gd

const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")


func _init() -> void:
	await process_frame
	var built: Dictionary = await Scene.build(self, "yamaha_yzf_r6")
	var dt: Drivetrain = built.drivetrain
	var engine: EngineModel = built.engine
	print("R6 axle rear=%s front=%s crank=%s pivot=%s" % [str(dt.rear_axle), str(dt.front_axle), str(engine.crank_position()), str((dt.get_node("Chassis/SwingarmPivot") as Node3D).global_position)])
	var layout: ExhaustLayout = built.layout
	for i in layout.pipes.size():
		var p: ExhaustLayout.Pipe = layout.pipes[i]
		if p.kind in ["primary", "secondary", "collector", "catalyst", "mid", "muffler", "tail"]:
			var pts := []
			for v in p.pts:
				pts.append("(%.3f,%.3f,%.3f)" % [v.x, v.y, v.z])
			print("PIPE %d %s %s pts %s" % [i, p.name, p.kind, " ".join(pts)])
	quit()
