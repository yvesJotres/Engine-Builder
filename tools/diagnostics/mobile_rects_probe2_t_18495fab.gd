extends SceneTree

# t_18495fab probe 2: every Pad/Lever with its rect at the A56 canvas, panel closed and open.
const CANVAS := Vector2i(1671, 771)
var _main: Node


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _dump(tag: String) -> void:
	print("---- ", tag)
	var tc: Node = null
	for child in _main.get_children():
		if child is TouchControls:
			tc = child
	var stack: Array[Node] = [tc]
	while stack:
		var n: Node = stack.pop_back()
		if n is TouchControls.Pad or n is TouchControls.Lever:
			var lab := ""
			for c in n.get_children():
				if c is Label:
					lab = (c as Label).text
			print("%-8s %-10s rect=%s vis=%s" % [n.get_class(), lab, (n as Control).get_global_rect(), (n as Control).is_visible_in_tree()])
		for c in n.get_children():
			stack.append(c)
	var kb: Control = _main._panel._kill_button
	print("IGNITION button vis=", kb.is_visible_in_tree(), " rect=", kb.get_global_rect(), " text=", kb.text)


func _init() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await _frames(30)
	root.size = CANVAS
	await _frames(10)
	var tc: Node = null
	for child in _main.get_children():
		if child is TouchControls:
			tc = child
	tc.visible = true
	_main._hud._compact = true
	_main._set_setup_open(false)
	tc._margin.add_theme_constant_override("margin_left", 24)
	await _frames(8)
	_dump("panel closed")
	_main._set_setup_open(true)
	tc._margin.add_theme_constant_override("margin_left", TouchControls.PHONE_PANEL_CLEARANCE)
	await _frames(8)
	_dump("panel open")
	quit()
