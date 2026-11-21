extends SceneTree

# Rule 2 sweep: every interactive control the player can actually tap must be at least UiTheme.TOUCH_MIN on both sides,
# measured in the real layout at the landscape phone sizes (960x540 and the 720x400 sheet) — not from the min-size property, which a
# container can override. A control is interactive when it is visible, not ignoring the mouse, and is a Button/OptionButton/
# LineEdit/TextEdit/Slider/SpinBox/CheckBox/ToggleSwitch; label-only nodes are exempt by design.
#   godot --path . --windowed --resolution 1000x1200 -s res://tools/diagnostics/touch_target_check.gd
const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")
const INTERACTIVE := ["Button", "OptionButton", "MenuBar", "LineEdit", "TextEdit", "HSlider", "VSlider",
	"HSpinBox", "VSpinBox", "CheckBox", "ToggleButton", "Segmented", "PanelToggle"]

var _main: Node
var _worst: Array[String] = []
var _count := 0


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _walk(n: Node, tag: String) -> void:
	for c in n.get_children():
		# is_visible_in_tree(), not .visible: a closed menu's children are individually visible=true and would be
		# measured at whatever size they were last laid out to, which is not a target the player can hit.
		if c is CanvasItem and not (c as CanvasItem).is_visible_in_tree():
			continue
		if c is Control:
			var ctl := c as Control
			var is_hot := false
			for kind in INTERACTIVE:
				if ctl.is_class(kind):
					is_hot = true
					break
			if is_hot and ctl.mouse_filter != Control.MOUSE_FILTER_IGNORE and ctl.size.x > 0.0 and ctl.size.y > 0.0:
				_count += 1
				if ctl.size.x < UiTheme.TOUCH_MIN or ctl.size.y < UiTheme.TOUCH_MIN:
					# only Button-derived nodes carry text; HSlider and friends do not, and .text on one is a script error
					var nm: String = (ctl as Button).text if ctl is Button else String(ctl.name)
					# show the declared minimum too: size < minimum means a container or a hand-set size is shrinking it
					_worst.append("%s %s %.0fx%.0f (min %.0fx%.0f, parent %s)" % [tag, nm, ctl.size.x, ctl.size.y,
						ctl.custom_minimum_size.x, ctl.custom_minimum_size.y, ctl.get_parent().name])
		_walk(c, tag)


func _init() -> void:
	await _frames(2)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await _frames(40)
	_main._panel.visible = true
	for entry in [["landscape", Vector2i(960, 540)], ["sheet", Vector2i(720, 400)]]:
		root.size = entry[1]
		await _frames(30)
		_walk(root, "panel-" + entry[0])
		# the menus, measured open: a closed menu has no targets to judge
		_main._set_paused(true)
		await _frames(20)
		_walk(root, "pause-" + entry[0])
		_main._set_paused(false)
		await _frames(6)
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	root.size = Vector2i(960, 540)
	await _frames(30)
	_walk(menu, "menu-landscape")
	root.size = Vector2i(720, 400)
	await _frames(20)
	_walk(menu, "menu-sheet")
	print("interactive controls measured: %d, under %d px: %d" % [_count, UiTheme.TOUCH_MIN, _worst.size()])
	for w in _worst:
		print("SMALL ", w)
	print("PASS touch targets" if _worst.is_empty() else "FAIL touch targets")
	quit(0 if _worst.is_empty() else 1)
