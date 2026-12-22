extends SceneTree

# Every preset's exhaust, built as main.gd builds it: the sharpest turn into a joint, the sharpest turn along a pipe, and
# every pair of pipes that pass through each other. "i6_bike" and "i6_car" cover the inline six, which has no preset.
# Run: godot --headless --path . -s res://tools/diagnostics/exhaust_audit.gd [-- <id>...]
# Shots (needs a window): godot --path . -s res://tools/diagnostics/exhaust_audit.gd -- --shots=<tag> [<id>...]

const Scene := preload("res://tools/diagnostics/exhaust_scene.gd")


func _init() -> void:
	await process_frame
	var ids: Array[String] = []
	var tag := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			tag = a.trim_prefix("--shots=")
		else:
			ids.append(a)
	if ids.is_empty():
		ids = Scene.all_ids()
	for id in ids:
		var built: Dictionary = await Scene.build(self, id)
		var layout: ExhaustLayout = built.layout
		var report := ExhaustClearance.flow_report(layout)
		print("%-24s joint %3.0f deg (%s)  bend %3.0f deg (%s)  tangles %d" % [id, report.joint_deg, report.joint_at,
			report.bend_deg, report.bend_at, report.tangles.size()])
		for line in report.tangles:
			print("    ", line)
		var clips: Dictionary = Scene.clips(built)
		for key in clips:
			print("    clip %-44s %4.0f mm" % [key, clips[key] * 100.0])
		if tag != "":
			await Scene.shoot(self, built, "%s_%s" % [tag, id])
		built.world.queue_free()
		await process_frame
	quit(0)
