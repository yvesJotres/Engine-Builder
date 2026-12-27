extends CanvasLayer

const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")

# Black readout strip: frame rate, frame time, GPU time, RAM and VRAM.
# Rewritten every 250 ms so the numbers stay readable. R1: it owns the top band (y 8..58), nothing else may
# start there; it never sits on a panel header or sheet at any viewport, and it never grows past the left edge.

const REFRESH_MS := 250
const NARROW := 1280.0

var shown := false
var stats := FrameStats.new()
var label: Label
var last_write := -REFRESH_MS


func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	layer = 3 # above the touch pads and the cards; the pause and render modals sit above it and dim it like anything else
	label = Label.new()
	# Top-right corner, inside the reserved band. The strip grows leftward with its text.
	label.anchor_left = 1.0
	label.anchor_right = 1.0
	label.anchor_top = 0.0
	label.anchor_bottom = 0.0
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	label.offset_left = -16.0
	label.offset_top = 16.0
	label.offset_right = -16.0
	label.add_theme_color_override("font_color", UiTheme.MUTED)
	label.add_theme_font_override("font", UiTheme.font(UiTheme.Face.MONO, 500))
	var strip := UiTheme.plate(UiTheme.R_CTL, 12, 6)
	label.add_theme_stylebox_override("normal", strip)
	add_child(label)
	_apply_layout()
	get_viewport().size_changed.connect(_apply_layout)


# R1: the layout is decided by the viewport, not by a device flag — the same build must not slice its own text
# at 540 px wide (the "e 10.64ms" cut) nor sit on the ENGINE STATS header at 1920 px.
func _apply_layout() -> void:
	var wide := get_viewport().get_visible_rect().size.x
	# Keep the toolbar compact. Hover for detailed GPU and memory counters.
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE if wide < NARROW else Control.MOUSE_FILTER_STOP
	label.add_theme_font_size_override("font_size", 15)


func _process(_delta: float) -> void:
	label.visible = shown
	if not shown:
		return
	var now := Time.get_ticks_msec()
	stats.tick(now)
	stats.gpu_ms = RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	var txt := stats.format_line(true)
	# The 250 ms throttle is for readability, but it used to strand the first write at "n/a": a screen (or a
	# capture rig) that looked at the strip under 250 ms after enabling it saw placeholders until the throttle
	# expired. As soon as real numbers exist they land on the next frame, whatever the throttle says.
	var stale := label.text == "" or label.text.contains("n/a")
	if now - last_write >= REFRESH_MS or (stale and not txt.contains("n/a")):
		last_write = now
		label.text = txt
		label.tooltip_text = stats.format_line(false)
