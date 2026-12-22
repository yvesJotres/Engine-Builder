extends SceneTree

# t_18495fab probe: dump the phone-canvas rects the adb harness needs to tap, at the real A56 geometry
# (1671x771 logical = 2340x1080 physical / stretch scale 1.4). Emulates hud._compact like t_80a0f8c9 did.
# Run: godot --path . --windowed --resolution 1671x771 -s tools/diagnostics/mobile_rects_probe_t_18495fab.gd
const CANVAS := Vector2i(1671, 771)
var _main: Node
var _touch: CanvasLayer


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _rect_of(label: String) -> Rect2:
	var found := Rect2()
	var stack: Array[Node] = [_main]
	while stack:
		var n: Node = stack.pop_back()
		if n is Control and _text_of(n) != "":
			if label in _text_of(n) and (n as Control).is_visible_in_tree():
				found = (n as Control).get_global_rect()
		for c in n.get_children():
			stack.append(c)
	return found


func _text_of(n: Node) -> String:
	if n is Button:
		return (n as Button).text
	if n is Label:
		return (n as Label).text
	return ""


func _init() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await _frames(30)
	root.size = CANVAS
	await _frames(10)
	for child in _main.get_children():
		if child is TouchControls:
			_touch = child
	_touch.visible = true
	_main._hud._compact = true
	_main._hud.set_style(_main._hud.style)
	_main._set_setup_open(false)
	_touch._margin.add_theme_constant_override("margin_left", 24)
	await _frames(6)
	print("canvas=", root.size)
	print("panel_open=false: SETUP=", _rect_of("SETUP"), " STARTER=", _rect_of("STARTER"), " SHIFT_UP=", _rect_of("SHIFT +"), " CLUTCH=", _rect_of("CLUTCH"))
	# fresh install: tutorial runs and cuts ignition
	_main.start_tutorial()
	await _frames(150)
	var tut = _main._tutorial
	print("tutorial: step=", tut.step_id() if tut != null else "none", " ignition=", _main._ignition)
	if _main._panel.visible:
		_touch._margin.add_theme_constant_override("margin_left", TouchControls.PHONE_PANEL_CLEARANCE)
		await _frames(6)
	print("during tutorial: panel visible=", _main._panel.visible, " STARTER=", _rect_of("STARTER"), " SETUP=", _rect_of("SETUP"))
	# refusal toast geometry (what the screencap should show)
	_main._hud.flash("IGNITION IS OFF: SET IT TO RUN TO START")
	await _frames(3)
	print("toast A plate=", _main._hud._toast.get_global_rect(), " label=", _main._hud._toast_label.get_global_rect(), " fs=", _main._hud._toast_label.get_theme_font_size("font_size"))
	_main._hud.flash("PULL CLUTCH OR SHIFT TO NEUTRAL TO START")
	await _frames(3)
	print("toast B plate=", _main._hud._toast.get_global_rect(), " fs=", _main._hud._toast_label.get_theme_font_size("font_size"))
	# open the setup panel for real and find the IGNITION button
	_main._set_setup_open(true)
	_touch._margin.add_theme_constant_override("margin_left", TouchControls.PHONE_PANEL_CLEARANCE)
	await _frames(8)
	print("panel open: IGNITION=", _rect_of("IGNITION"), " STARTER=", _rect_of("STARTER"))
	print("ignition now=", _main._ignition)
	# set it RUN the way a tap does (Button.toggled -> _on_kill_toggled, same as a real press)
	_main._panel.toggle_kill()
	await _frames(6)
	print("after IGNITION tap: ignition=", _main._ignition, " label=", _main._panel._kill_button.text)
	quit()
