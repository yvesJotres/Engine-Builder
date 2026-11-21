extends CanvasLayer

const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")

# Black readout strip: frame rate, frame time, GPU time, RAM and VRAM.
# Rewritten every 250 ms so the numbers stay readable. R1: it owns the top band (y 8..58), nothing else may
# start there; it never sits on a panel header or sheet at any viewport, and it never grows past the left edge.

const REFRESH_MS := 250
const NARROW := 1280.0 # below this viewport width the full five-field line cannot fit: it collapses (R1)

var shown := false
var stats := FrameStats.new()
var label: Label
var last_write := -REFRESH_MS
var _narrow := false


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
	label.offset_top = UiTheme.SP_2
	label.offset_right = -UiTheme.SP_2
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", UiTheme.TEXT)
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
	_narrow = OS.has_feature("mobile") or wide < NARROW
	label.add_theme_font_size_override("font_size", 15 if _narrow else 20)
	# A resize re-shapes the text NOW, on the same frame: waiting for the 250 ms throttle left the wide-form
	# line hanging off the left edge of a phone-sized viewport for a quarter second (capturable, and real).
	if shown:
		last_write = Time.get_ticks_msec()
		label.text = stats.format_line(_narrow)


func _process(_delta: float) -> void:
	label.visible = shown
	if not shown:
		return
	var now := Time.get_ticks_msec()
	stats.tick(now)
	stats.gpu_ms = RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	var txt := stats.format_line(_narrow) # F14: a narrow viewport gets the collapsed one-line form
	# The 250 ms throttle is for readability, but it used to strand the first write at "n/a": a screen (or a
	# capture rig) that looked at the strip under 250 ms after enabling it saw placeholders until the throttle
	# expired. As soon as real numbers exist they land on the next frame, whatever the throttle says.
	var stale := label.text == "" or label.text.contains("n/a")
	if now - last_write >= REFRESH_MS or (stale and not txt.contains("n/a")):
		last_write = now
		label.text = txt
