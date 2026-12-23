extends SceneTree

# The Parts drawer: every group hides only its own parts, comes back as it was, and "Engine only" leaves no bike.
const Parts := preload("res://scripts/ui/panel/parts_filter.gd")
var _fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL " + msg)


func _init() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 90:
		await process_frame
	var panel: Node = main._panel
	var parts := func() -> Array: return main.find_children("*", "GeometryInstance3D", true, false)
	var before := {}
	for part: GeometryInstance3D in parts.call():
		before[part] = part.layers
	for group: String in Parts.GROUPS:
		panel._part_buttons[group].button_pressed = false
		var gone: int = parts.call().filter(func(p: GeometryInstance3D) -> bool: return before.get(p, 0) != 0 and p.layers == 0).size()
		check(gone > 0, group + " hides nothing")
		panel._part_buttons[group].button_pressed = true
		check(parts.call().all(func(p: GeometryInstance3D) -> bool: return not before.has(p) or p.layers == before[p]), group + " does not come back")
	panel._show_parts(["engine", "exhaust"])
	check(main._tank.get_node("TankShell").layers == 0 and main._drivetrain.get_node("Chassis/HeadTube").layers == 0, "engine only still shows the bike")
	await main._rebuild_scene()
	check(main._tank.get_node("TankShell").layers == 0 and main._drivetrain.get_node("Chassis/HeadTube").layers == 0, "a rebuild brings hidden parts back")
	check(main._drivetrain.get_node("FrontWheel/Tyre").layers == 0, "wheels back after a rebuild")
	print("RESULT: " + ("PASS" if _fails == 0 else "%d failed" % _fails))
	quit(1 if _fails else 0)
