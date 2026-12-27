extends SceneTree

# A bike with a modelled dash shows it in place of the HUD cluster; one without keeps the cluster.
var _failed := 0


func _init() -> void:
	await process_frame
	var main := Node3D.new()
	root.add_child(main)
	var hud := Hud.new()
	main.add_child(hud)
	await _seek(hud)
	check(hud._cluster.visible and not hud._dash_view.visible, "no dash: the 2D cluster")
	var dash := Node3D.new()
	dash.name = "Dash"
	main.add_child(dash)
	await _seek(hud)
	await _seek(hud)
	check(hud._dash_view.visible and not hud._cluster.visible, "dash: the cockpit view")
	check(dash.get_child_count() == 1 and dash.has_node("LiveScreen"), "one live screen on the dash")
	hud.set_mode(2)
	check(not hud._dash_view.visible and not hud._cluster.visible, "HUD off hides both")
	hud.set_mode(0)
	dash.visible = false
	await _seek(hud)
	check(hud._cluster.visible and not hud._dash_view.visible, "dash hidden: back to the cluster")
	dash.free()
	await _seek(hud)
	check(hud._cluster.visible, "dash freed by a rebuild")
	print("dash_view_test RESULT: %s" % ("PASS" if _failed == 0 else "FAIL %d" % _failed))
	quit(1 if _failed > 0 else 0)


func _seek(hud: Hud) -> void:
	hud._dash_seek = 0.0
	await process_frame
	await process_frame


func check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		print("FAIL " + what)
