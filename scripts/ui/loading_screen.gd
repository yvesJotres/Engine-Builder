extends CanvasLayer

# The screen between the title and the game: an engine turning over (a piston on a crank, a flash at the top of each stroke) with a progress bar and
# a tip, so the wait is not a frozen menu. It sits on the root, above every scene, so it survives the scene change and stays up while the game
# builds its first engine, then fades out. The scene file loads on a thread (the bar follows it) and so does its instantiating, which was most of
# the old freeze. What has to happen on the main thread (the game's _ready) is cut into steps by main.gd (meta "staged_start"), a frame apart.

const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")
const MIN_SHOW_S := 0.8 # long enough to see the engine turn, even when the load is instant
const GIVE_UP_S := 25.0 # the screen never stays up for ever, whatever the game does
const SETTLE_FRAMES := 10 # frames after the first engine is built, so the first frames are not seen choppy
const TIPS := [
	"Hold J to crank the engine.",
	"Raise the cylinder count while the engine runs: no reload.",
	"Left-drag turns the camera, the wheel zooms, right-drag slides it.",
	"Save your engine under Builds to keep it.",
	"Space is the brake. Esc pauses.",
	"First gear is a shift down from neutral.",
]
const REVS_PER_S := 1.1

var _path := ""
var _t := 0.0
var _stage := 0 # 0 loading the file, 1 instantiating on a thread, 2 switching, 3 waiting for the game, 4 fading out
var _thread: Thread
var _node: Node
var _settle := 0
var _progress := 0.0
var _art: Control
var _bar: ProgressBar
var _label: Label
var _tip: Label
var _tip_at := -1


# Puts the screen over everything (on the root, so it outlives the scene change) and starts loading the scene; it changes to it by itself.
func begin(tree: SceneTree, scene_path: String) -> void:
	_path = scene_path
	add_to_group("loading_screen")
	tree.root.add_child(self)


func _ready() -> void:
	layer = 100
	var theme := UiTheme.build()
	var root := Control.new()
	root.theme = theme
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP # nothing underneath can be clicked while it loads
	add_child(root)
	var back := ColorRect.new()
	back.color = UiTheme.INK_0
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(back)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(centre)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(420, 0)
	column.add_theme_constant_override("separation", 14)
	centre.add_child(column)
	_art = Control.new()
	_art.custom_minimum_size = Vector2(420, 520)
	_art.draw.connect(_draw_engine)
	column.add_child(_art)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_override("font", UiTheme.font(UiTheme.Face.NUM, 700))
	_label.add_theme_font_size_override("font_size", 30)
	column.add_child(_label)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 6)
	_bar.max_value = 1.0
	column.add_child(_bar)
	_tip = Label.new()
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.custom_minimum_size = Vector2(420, 48)
	_tip.add_theme_color_override("font_color", UiTheme.TEXT) # nit 8: the hint sits over artwork; one step up, guaranteed body contrast
	column.add_child(_tip)
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.18)
	ResourceLoader.load_threaded_request(_path)


func _process(delta: float) -> void:
	_t += delta
	_art.queue_redraw()
	_label.text = "LOADING" + ".".repeat(int(_t * 3.0) % 4)
	var tip := int(_t / 3.0) % TIPS.size()
	if tip != _tip_at:
		_tip_at = tip
		_tip.text = TIPS[tip]
	var target := 0.0
	match _stage:
		0:
			var info := []
			var status := ResourceLoader.load_threaded_get_status(_path, info)
			target = maxf(0.7 * (float(info[0]) if not info.is_empty() else 0.0), 0.55 * minf(_t / MIN_SHOW_S, 1.0)) # never still: it climbs with the time on screen too
			if status == ResourceLoader.THREAD_LOAD_LOADED and _t >= MIN_SHOW_S:
				_stage = 1
			elif status == ResourceLoader.THREAD_LOAD_FAILED:
				push_error("Loading %s failed" % _path)
				_stage = 1
		1:
			target = 0.75
			if _thread == null:
				var scene = ResourceLoader.load_threaded_get(_path)
				if not scene is PackedScene:
					scene = load(_path)
				_thread = Thread.new()
				_thread.start(func() -> Node: return scene.instantiate())
			elif not _thread.is_alive():
				_node = _thread.wait_to_finish()
				_stage = 2
		2:
			# the scene replaces the title screen: added to the root with its start-up staged, made the current scene, the old one freed
			target = 0.8
			var old := get_tree().current_scene
			_node.set_meta("staged_start", true)
			get_tree().root.add_child(_node)
			get_tree().current_scene = _node
			if old != null:
				old.queue_free()
			_stage = 3
		3:
			target = 0.92
			var game := _node
			var built: bool = is_instance_valid(game) and game.process_mode != Node.PROCESS_MODE_DISABLED and int(game.get("rebuilds_done")) >= 1
			_settle = _settle + 1 if built else 0
			if _settle >= SETTLE_FRAMES or _t >= GIVE_UP_S:
				_stage = 4
				target = 1.0
				var fade := create_tween()
				fade.tween_property(get_child(0), "modulate:a", 0.0, 0.4)
				fade.tween_callback(queue_free)
	_progress = move_toward(_progress, target, delta * 0.9)
	_bar.value = _progress


# One cylinder, drawn from the crank's geometry: the piston is where a slider-crank puts it, and the chamber flashes at the top of the stroke.
func _draw_engine() -> void:
	var w := _art.size.x
	var cx := w / 2.0
	var crank := Vector2(cx, 405.0)
	var r := 58.0 # crank throw
	var rod := 210.0
	var angle := _t * TAU * REVS_PER_S
	var pin := crank + Vector2(r * sin(angle), -r * cos(angle))
	var pin_y := pin.y - sqrt(rod * rod - (pin.x - cx) * (pin.x - cx)) # the gudgeon pin, straight above the crank
	var piston_top := pin_y - 30.0
	var bore := 52.0
	var head := 92.0
	var line := UiTheme.LINE_HI
	var metal := UiTheme.TEXT
	var hot := UiTheme.HOT
	# the cylinder: two walls and a head
	_art.draw_line(Vector2(cx - bore, head), Vector2(cx - bore, 300.0), line, 4.0, true)
	_art.draw_line(Vector2(cx + bore, head), Vector2(cx + bore, 300.0), line, 4.0, true)
	_art.draw_arc(Vector2(cx, head), bore, PI, TAU, 24, line, 4.0, true)
	# the flash: brightest as the piston reaches the top, fading as it goes down
	var phase := fposmod(angle + PI, TAU) - PI # 0 at the top of the stroke
	var flash := exp(-pow(phase / 0.55, 2.0))
	if flash > 0.02:
		_art.draw_rect(Rect2(cx - bore + 3.0, head, 2.0 * bore - 6.0, maxf(piston_top - head, 0.0)), Color(hot, 0.55 * flash))
		_art.draw_circle(Vector2(cx, head + 14.0), 22.0 + 46.0 * flash, Color(UiTheme.HOT_HI, 0.3 * flash))
		_art.draw_circle(Vector2(cx, head + 14.0), 9.0 + 12.0 * flash, Color(1.0, 1.0, 1.0, 0.9 * flash))
	# the piston and its rings
	_art.draw_rect(Rect2(cx - bore + 4.0, piston_top, 2.0 * bore - 8.0, 62.0), Color(UiTheme.INK_3, 1.0))
	_art.draw_rect(Rect2(cx - bore + 4.0, piston_top, 2.0 * bore - 8.0, 62.0), metal, false, 3.0)
	for ring in 3:
		_art.draw_line(Vector2(cx - bore + 4.0, piston_top + 10.0 + 10.0 * ring), Vector2(cx + bore - 4.0, piston_top + 10.0 + 10.0 * ring), line, 2.0)
	# the rod, the crank and its flywheel
	_art.draw_line(Vector2(cx, pin_y), pin, metal, 9.0, true)
	_art.draw_circle(Vector2(cx, pin_y), 8.0, hot)
	_art.draw_arc(crank, r + 36.0, 0.0, TAU, 48, line, 3.0, true)
	for tick in 12: # a ring of marks turning with the crank
		var a := angle + tick * TAU / 12.0
		_art.draw_line(crank + Vector2(sin(a), -cos(a)) * (r + 36.0), crank + Vector2(sin(a), -cos(a)) * (r + 48.0), hot if tick == 0 else line, 3.0, true)
	_art.draw_line(crank, pin, metal, 14.0, true)
	_art.draw_circle(crank, 14.0, UiTheme.INK_3)
	_art.draw_arc(crank, 14.0, 0.0, TAU, 24, metal, 3.0, true)
	_art.draw_circle(pin, 10.0, hot)
