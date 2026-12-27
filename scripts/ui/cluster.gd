extends Control

# The instrument cluster: dial, bar, twin gauges or the compact phone strip, ported from docs/ui_design/engine_builder_ui.html.
# Everything is drawn in the design's own units (a style's VIEW size) and scaled to fit the control, so it stays crisp at any size.
# Loaded by preload, not a class_name: a patch cannot add a global class to an installed app.
# The data model is plain values (set_state) so the drawing and the info pages can be tested without a running sim.

enum Style { DIAL, BAR, TWIN, COMPACT }
const STYLE_NAMES := ["Dial", "Bar", "Twin"]
const VIEW := {Style.DIAL: Vector2(300, 350), Style.BAR: Vector2(400, 232), Style.TWIN: Vector2(680, 320), Style.COMPACT: Vector2(246, 176)}

const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")
const INK1 := UiTheme.INK_1
const INK2 := UiTheme.INK_2
const INK3 := UiTheme.INK_3
const INK00 := UiTheme.INK_00
const LINE := UiTheme.LINE
const LINE_HI := UiTheme.LINE_HI
const TEXT := UiTheme.TEXT
const MUTED := UiTheme.MUTED
const FAINT := UiTheme.FAINT
const HOT := UiTheme.HOT
const OK := UiTheme.OK
const KILL := UiTheme.KILL
const KILL_TEXT := UiTheme.KILL_TEXT # the red for digits and words; KILL is the red for lines and fills
const WARN := UiTheme.WARN
const KILL_LAMP := UiTheme.KILL_LAMP
const ZONE := UiTheme.ZONE
const TICK := UiTheme.TICK
const BAND_AMBER := UiTheme.BAND_AMBER
const BAND_RED := UiTheme.BAND_RED
const EDGE := UiTheme.EDGE
const FLASH := UiTheme.FLASH

const A0 := 150.0 # the dial's sweep starts here (degrees, clockwise from three o'clock) and runs 240 degrees
const SWEEP := 240.0
const MAX_K := 16.0 # the dial's last numeral, thousand rpm
const AMBER_RPM := 11500.0 # the arc is neutral to here, amber to RED_RPM, red above (the design's fixed zones)
const RED_RPM := 14500.0
const LAMP_LABEL := {"n": "N", "abs": "ABS", "lc": "LC", "qs": "QS", "shift": "SHIFT", "oil": "OIL", "fuel": "FUEL"}
const LOW_FUEL := 0.15 # the tank fraction under which the FUEL lamp and the range turn amber
const LOW_RANGE_KM := 40.0
const HOT_COOLANT_C := 105.0
const OIL_WARN_C := 120.0 # lamp thresholds, assumptions; the game reads sim.oil_c
const OIL_KILL_C := 135.0
const MIN_ECON_KMH := 3.0

var style := Style.DIAL
var info_page := 0
var flash_phase := false # the limiter flash, toggled by the host

# The state the host sets each frame.
var on := true # engine running or cranking (false: lamps self-test, gear "-")
var rpm := 0.0
var redline := 10000.0
var speed_kmh := 0.0
var gear := "N"
var throttle := 0.0
var fuel_fraction := 0.5
var oil_c := 25.0
var coolant_c := 25.0
var econ_now := -1.0 # km/L, negative when there is no figure
var econ_avg := 0.0
var trip_km := 0.0
var range_km := 0.0
var lamps := ["n", "shift", "fuel"] # the lamps this bike has fitted
var has_modes := false # the Power / ABS page exists only on bikes that have those
var power_mode := "F"
var abs_text := "OFF"
var launch_active := false
var quickshift_active := false
var abs_modulating := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = VIEW[Style.DIAL]


func set_style(new_style: int) -> void:
	style = new_style as Style
	custom_minimum_size = VIEW[style]
	queue_redraw()


# The pages a bike supports, most useful first.
func pages() -> Array:
	return ["range", "econ", "trip", "coolant", "mode"] if has_modes else ["range", "econ", "trip", "coolant"]


func cycle_page() -> void:
	info_page = (info_page + 1) % pages().size()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var press: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var touch: bool = event is InputEventScreenTouch and event.pressed
	if (press or touch) and _info_rect().has_point(event.position):
		cycle_page()
		accept_event()


# The info row's hit area in control coordinates: the row plus a margin, since it is the one tap target on the dash.
func _info_rect() -> Rect2:
	var ys := {Style.DIAL: 338.0, Style.BAR: 224.0, Style.TWIN: 308.0, Style.COMPACT: 170.0}
	var k := _scale()
	return Rect2(Vector2(0, (ys[style] - 24.0) * k + _origin().y), Vector2(size.x, 36.0 * k))


func _scale() -> float:
	var v: Vector2 = VIEW[style]
	return minf(size.x / v.x, size.y / v.y)


func _origin() -> Vector2:
	var v: Vector2 = VIEW[style] * _scale()
	return Vector2((size.x - v.x) * 0.5, 0.0)


# ---- the data the pages show -------------------------------------------------------------------------------------

# Returns {l1, v1, c1, l2, v2, u}: labels, values, the first value's colour and the unit. Null-safe for every state.
func info_of(page: String) -> Dictionary:
	match page:
		"range":
			var known := range_km >= 0.0
			return {"l1": "RANGE ", "v1": str(roundi(range_km)) if known else "--", "c1": WARN if known and range_km < LOW_RANGE_KM else TEXT, "u": "KM"}
		"econ":
			var has := econ_now >= 0.0
			return {"l1": "NOW ", "v1": ("%.1f" % econ_now) if has else "--", "c1": (OK if econ_now >= econ_avg else WARN) if has else TEXT,
					"l2": "AVG ", "v2": ("%.1f" % econ_avg) if econ_avg > 0.0 else "--", "u": "KM/L"}
		"trip":
			return {"l1": "TRIP ", "v1": "%.1f" % trip_km, "u": "KM"}
		"coolant":
			return {"l1": "COOLANT ", "v1": str(roundi(coolant_c)), "c1": WARN if coolant_c >= HOT_COOLANT_C else TEXT, "u": "°C"}
	return {"l1": "POWER ", "v1": power_mode, "l2": "ABS ", "v2": abs_text, "u": ""}


# One lamp's colour: Color.TRANSPARENT when it is dark, the lamp colour otherwise; SHIFT flashes red/white at the limiter.
func lamp_colour(key: String) -> Color:
	match key:
		"n": return OK if on and gear == "N" else Color.TRANSPARENT
		"abs": return WARN if not on or abs_modulating else Color.TRANSPARENT # lit until the engine runs, as a self-test
		"lc": return WARN if launch_active else Color.TRANSPARENT
		"qs": return OK if quickshift_active else Color.TRANSPARENT
		"shift":
			if not on or rpm <= redline - 1500.0:
				return Color.TRANSPARENT
			if rpm > redline * 0.985:
				return FLASH if flash_phase else KILL_LAMP
			return WARN
		"oil": return KILL_LAMP if oil_c >= OIL_KILL_C else (WARN if oil_c >= OIL_WARN_C else Color.TRANSPARENT)
		"fuel": return WARN if fuel_fraction < LOW_FUEL else Color.TRANSPARENT
	return Color.TRANSPARENT


# The rpm that sits at the dial's last numeral: the next even thousand above the redline, so the red zone is always on the scale.
func _max_rpm() -> float:
	return maxf(8000.0, ceilf((redline + 500.0) / 2000.0) * 2000.0)


func _ang(r: float) -> float:
	return deg_to_rad(A0 + SWEEP * clampf(r / _max_rpm(), 0.0, 1.0))


func _zone_colour(r: float) -> Color:
	return KILL if r >= redline - 500.0 else (WARN if r >= redline - 3500.0 else ZONE)


# ---- drawing -----------------------------------------------------------------------------------------------------

var _k := 1.0 # the current design-to-pixel scale, set at the top of _draw


func _draw() -> void:
	_k = _scale()
	draw_set_transform(_origin(), 0.0, Vector2(_k, _k))
	draw_rect(Rect2(Vector2.ZERO, VIEW[style]), UiTheme.PLATE_BG)
	draw_rect(Rect2(Vector2.ZERO, VIEW[style]), LINE, false, 1.0)
	match style:
		Style.DIAL: _draw_dial()
		Style.BAR: _draw_bar()
		Style.TWIN: _draw_twin()
		Style.COMPACT: _draw_compact()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _font(weight: int) -> Font:
	return UiTheme.font(UiTheme.Face.NUM, weight)


# anchor: the baseline point, like the design's SVG text-anchor
func _text(pos: Vector2, s: String, fs: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, weight := 500) -> void:
	var font := _font(weight)
	# Rasterize at display resolution rather than enlarging small glyphs with the dial.
	var pixels := maxi(1, roundi(fs * _k))
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	var x := pos.x * _k - (w * 0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else (w if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_string(font, (_origin() + Vector2(x, pos.y * _k)).round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, col)
	draw_set_transform(_origin(), 0.0, Vector2(_k, _k))


func _text_w(s: String, fs: int, weight := 500) -> float:
	return _font(weight).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(1, roundi(fs * _k))).x / _k


func _arc(c: Vector2, r: float, a0: float, a1: float, col: Color, w: float) -> void:
	if a1 - a0 <= 0.001:
		return
	draw_arc(c, r, a0, a1, maxi(8, int((a1 - a0) / 0.05)), col, w, true)


# F38: an off lamp is a dim chip with a hairline, a lit lamp a solid colour chip with ink on it, a kill lamp a red
# chip with white ink, the limiter flash alternates white and red. Off, on and warning are now three visible grammars.
func _lamp_strip(width: float, fs: int, center: bool) -> void:
	var gap := 3.0
	var n := lamps.size()
	var w := minf(52.0, (width - 8.0 - (n - 1) * gap) / maxf(n, 1))
	var x0 := (width - (n * w + (n - 1) * gap)) * 0.5 if center else 4.0
	for i in n:
		var key: String = lamps[i]
		var col := lamp_colour(key)
		var lit := col.a > 0.0
		var rect := Rect2(x0 + i * (w + gap), 8, w, 20)
		if lit:
			draw_rect(rect, col)
			draw_rect(rect, INK00, false, 1.0)
		else:
			draw_rect(rect, INK2)
			draw_rect(rect, LINE_HI, false, 1.0)
		var ink := INK00
		if lit:
			ink = FLASH if (col == KILL_LAMP) else INK00
		else:
			ink = FAINT
		_text(Vector2(rect.position.x + w * 0.5, 23), LAMP_LABEL[key], fs, ink, HORIZONTAL_ALIGNMENT_CENTER, 600)


# "RANGE 187 KM  ·  PAGE 1/5": the info row, centred on x. Tap it (or press I) for the next page.
# F46: the pager token is labelled now — a bare 1/5 is dev shorthand. MUTED: the footer is copy, not a whisper.
func _info_row(x: float, y: float, fs: int) -> void:
	var pg: Array = pages()
	var n := info_page % pg.size()
	var info := info_of(pg[n])
	var parts: Array = []
	parts.append([info.l1, MUTED])
	parts.append([info.v1, info.get("c1", TEXT), 600])
	if info.has("l2"):
		parts.append(["  " + info.l2, MUTED])
		parts.append([info.v2, TEXT, 600])
	if info.u != "":
		parts.append([" " + info.u, MUTED])
	parts.append(["   PAGE %d/%d" % [n + 1, pg.size()], FAINT])
	var total := 0.0
	for p in parts:
		total += _text_w(p[0], fs, p[2] if p.size() > 2 else 500)
	var cx := x - total * 0.5
	for p in parts:
		var weight: int = p[2] if p.size() > 2 else 500
		_text(Vector2(cx, y), p[0], fs, p[1], HORIZONTAL_ALIGNMENT_LEFT, weight)
		cx += _text_w(p[0], fs, weight)


# F39: _numeric_rpm is the one convention through UiTheme (spaces group thousands beyond the first).
func _numeric_rpm() -> String:
	return UiTheme.rpm_text(rpm)


func _gear_text() -> String:
	return "–" if not on else gear


func _gear_colour() -> Color:
	return OK if on and gear == "N" else TEXT


# F40/F44: one encoding. The track carries the zones (neutral, amber, red, all >= 3:1 on the LCD); the needle is the
# value; a thin hot rail on the track traces how far the needle has swept. The white progress arc is gone: it mixed
# a progress bar into a tachometer and gave the orange needle tip its worst pairing.
func _rpm_arcs(c: Vector2, r: float, w: float, red_outer: float) -> void:
	var amber := _ang(redline - 3500.0)
	var red := _ang(redline - 500.0)
	var end := deg_to_rad(A0 + SWEEP)
	var start := deg_to_rad(A0)
	_arc(c, r, start, amber, INK3, w)
	_arc(c, r, amber, red, BAND_AMBER, w)
	_arc(c, r, red, end, BAND_RED, w)
	_arc(c, r + red_outer, red, end, KILL, 4.0)
	var a := _ang(rpm)
	if rpm > 0.0:
		_arc(c, r, start, a, HOT, 5.0)


func _rpm_ticks(c: Vector2, r_out: float, r_big: float, r_small: float, r_num: float, fs: int) -> void:
	var top := int(_max_rpm() / 1000.0)
	for k in range(0, top + 1):
		var a := _ang(k * 1000.0)
		var big := k % 2 == 0
		var r1 := r_big if big else r_small
		var hot := k * 1000.0 >= redline - 500.0
		# F42: red on red was invisible: inside the red zone the ticks go bright on the band instead
		draw_line(c + Vector2.from_angle(a) * r_out, c + Vector2.from_angle(a) * r1, FLASH if hot else TICK, 2.0 if big else 1.0, true)
		if big:
			# F41: the numerals sit outside the sweep radius now, so the needle never crosses a label
			var p := c + Vector2.from_angle(a) * r_num
			_text(Vector2(p.x, p.y + 5), str(k), fs, MUTED, HORIZONTAL_ALIGNMENT_CENTER)


func _needle(c: Vector2, ang: float, length: float, col: Color) -> void:
	var d := Vector2.from_angle(ang)
	var n := d.orthogonal()
	draw_colored_polygon(PackedVector2Array([c - d * 4 - n * 6, c + d * length - n * 1, c + d * length + n * 1, c - d * 4 + n * 6]), col)
	draw_circle(c, 7.0, col)
	draw_circle(c, 4.0, INK1)


func _draw_dial() -> void:
	var c := Vector2(150, 158)
	_lamp_strip(300, 15, false)
	_rpm_arcs(c, 108.0, 14.0, 11.0)
	_rpm_ticks(c, 93.0, 78.0, 84.0, 132.0, 16) # F41: numerals outside the sweep; nit 5: 132 keeps the 8 clear of the lamp strip and the 14/16 clear of the red arc and the plate edge
	_needle(c, _ang(rpm), 104.0, FLASH) # F40: a white needle over the hot rail and every zone band
	var rs := _numeric_rpm()
	var rw := _text_w(rs, 28, 600) + 5 + _text_w("RPM", 15)
	_text(Vector2(150 - rw * 0.5, 216), rs, 28, TEXT, HORIZONTAL_ALIGNMENT_LEFT, 600)
	_text(Vector2(150 - rw * 0.5 + _text_w(rs, 28, 600) + 5, 216), "RPM", 15, MUTED)
	_oil_text(Vector2(150, 190), 13)
	_text(Vector2(150, 232), "×1000", 13, MUTED, HORIZONTAL_ALIGNMENT_CENTER) # F39: the face legend, 0-16 vs "9 000 RPM"; nit 6: 13 px, readable
	draw_rect(Rect2(4, 242, 292, 74), INK00)
	draw_rect(Rect2(4, 242, 292, 74), LINE, false, 1.0)
	draw_rect(Rect2(12, 250, 52, 58), INK2)
	draw_rect(Rect2(12, 250, 52, 58), LINE_HI, false, 1.0)
	# F47: one grid. Gear, speed and fuel share the 250..308 band; the digits sit on one baseline (297).
	_text(Vector2(38, 297), _gear_text(), 48, _gear_colour(), HORIZONTAL_ALIGNMENT_CENTER, 700)
	_text(Vector2(196, 297), str(roundi(speed_kmh)), 58, TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 600)
	_text(Vector2(200, 297), "KM/H", 15, MUTED)
	_text(Vector2(262, 258), "FUEL", 12, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(232, 258), "E", 11, MUTED, HORIZONTAL_ALIGNMENT_CENTER) # nit 6: the graduations read E/F at the bar ends
	_text(Vector2(292, 258), "F", 11, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_fuel_bar(Rect2(232, 266, 60, 12))
	_info_row(150, 338, 16)


func _oil_text(pos: Vector2, fs: int) -> void:
	var col := KILL_TEXT if oil_c >= OIL_KILL_C else (WARN if oil_c >= OIL_WARN_C else MUTED)
	_text(pos, "OIL %d °C" % roundi(oil_c), fs, col, HORIZONTAL_ALIGNMENT_CENTER, 600)


# F45: a real fuel gauge: 12 px tall, an EDGE-bordered track you can see, quarter ticks, amber at low.
func _fuel_bar(r: Rect2) -> void:
	draw_rect(r, INK3)
	var f := clampf(fuel_fraction, 0.0, 1.0)
	draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y)), WARN if fuel_fraction < LOW_FUEL else ZONE)
	for q in [0.25, 0.5, 0.75]:
		var x: float = r.position.x + r.size.x * q # q comes from an untyped array: the type is stated, not inferred
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), INK00, 1.0)
	draw_rect(r, EDGE, false, 1.0)


func _draw_bar() -> void:
	_lamp_strip(400, 15, false)
	_segments(40, Vector2(10, 36), 9.7, Vector2(8, 34), true)
	# Scale labels stay clear of the digital readouts below.
	for k in range(0, int(_max_rpm() / 1000.0) + 1, 2):
		var x := clampf(10.0 + k / (_max_rpm() / 1000.0) * 388.0, 14.0, 386.0)
		_text(Vector2(x, 90), str(k), 15, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(390, 103), "RPM ×1000", 11, FAINT, HORIZONTAL_ALIGNMENT_RIGHT)

	# Three stable columns keep gear, road speed and engine speed legible at a glance.
	draw_rect(Rect2(10, 108, 74, 70), INK2)
	draw_rect(Rect2(10, 108, 74, 70), LINE_HI, false, 1.0)
	draw_rect(Rect2(10, 108, 74, 2), HOT)
	_text(Vector2(47, 122), "GEAR", 12, MUTED, HORIZONTAL_ALIGNMENT_CENTER, 600)
	_text(Vector2(47, 168), _gear_text(), 52, _gear_colour(), HORIZONTAL_ALIGNMENT_CENTER, 700)

	_text(Vector2(166, 160), str(roundi(speed_kmh)), 58, TEXT, HORIZONTAL_ALIGNMENT_CENTER, 700)
	_text(Vector2(166, 176), "KM/H", 13, MUTED, HORIZONTAL_ALIGNMENT_CENTER, 600)
	draw_line(Vector2(242, 116), Vector2(242, 174), LINE_HI, 1.0)
	var limiter := on and rpm > redline * 0.985
	_text(Vector2(318, 153), _numeric_rpm(), 36, KILL_TEXT if limiter else TEXT, HORIZONTAL_ALIGNMENT_CENTER, 600)
	_text(Vector2(318, 176), "RPM", 13, MUTED, HORIZONTAL_ALIGNMENT_CENTER, 600)

	# The status band leaves the footer as the existing page-change target.
	draw_rect(Rect2(10, 184, 380, 28), INK00)
	draw_line(Vector2(10, 184), Vector2(390, 184), LINE_HI, 1.0)
	_text(Vector2(18, 202), "FUEL", 12, MUTED, HORIZONTAL_ALIGNMENT_LEFT, 600)
	_fuel_bar(Rect2(51, 193, 78, 9))
	_oil_text(Vector2(316, 203), 14)
	_info_row(200, 226, 16)


# F48/F49/F51/F52: the segment scale gets its redline band coloured while unlit, major/minor grouping every 2 000 rpm,
# and a hot value cursor linked to the digital readout; at the limiter the lit segments flash.
func _segments(count: int, origin: Vector2, pitch: float, seg: Vector2, accent := false) -> void:
	var lit := roundi(count * clampf(rpm / _max_rpm(), 0.0, 1.0))
	var limiter := on and rpm > redline * 0.985 and flash_phase
	var span := float(count) * pitch + seg.x - pitch
	for i in count:
		var value := float(i) / count * _max_rpm()
		var col := INK3
		if value >= redline - 500.0:
			col = BAND_RED
		if i < lit:
			col = FLASH if limiter else (HOT if accent and value < redline - 3500.0 else _zone_colour(value))
		draw_rect(Rect2(origin.x + i * pitch, origin.y, seg.x, seg.y), col)
	var k := 2000.0
	while k < _max_rpm():
		var gx := origin.x + k / _max_rpm() * span - pitch * 0.5
		draw_line(Vector2(gx, origin.y - 2.0), Vector2(gx, origin.y + seg.y + 2.0), INK00, 2.0)
		k += 2000.0
	var x := origin.x + clampf(rpm / _max_rpm(), 0.0, 1.0) * span
	draw_line(Vector2(x, origin.y - 5.0), Vector2(x, origin.y + seg.y + 5.0), HOT, 3.0)


func _draw_compact() -> void:
	_lamp_strip(246, 13, false)
	_segments(24, Vector2(4, 32), 9.9, Vector2(8, 24))
	for k in range(0, int(_max_rpm() / 1000.0) + 1, 4):
		_text(Vector2(8.0 + k / (_max_rpm() / 1000.0) * 230.0, 70), str(k), 12, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	draw_rect(Rect2(4, 84, 44, 62), INK2)
	draw_rect(Rect2(4, 84, 44, 62), LINE_HI, false, 1.0)
	_text(Vector2(26, 132), _gear_text(), 44, _gear_colour(), HORIZONTAL_ALIGNMENT_CENTER, 700)
	_text(Vector2(118, 124), str(roundi(speed_kmh)), 44, TEXT, HORIZONTAL_ALIGNMENT_CENTER, 600)
	_text(Vector2(118, 146), "KM/H", 12, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(242, 112), _numeric_rpm(), 30, TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 600)
	_text(Vector2(242, 146), "RPM", 12, MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_oil_text(Vector2(118, 84), 12)
	_info_row(123, 170, 13)


func _draw_twin() -> void:
	var ks: Array = lamps if lamps.has("oil") else lamps.duplicate()
	if not lamps.has("oil"):
		var i := ks.find("fuel")
		if i >= 0:
			ks.insert(i, "oil")
		else:
			ks.append("oil")
	var saved := lamps
	lamps = ks
	_lamp_strip(680, 15, true)
	lamps = saved
	var tc := Vector2(160, 170)
	var sc := Vector2(520, 170)
	_rpm_arcs(tc, 100.0, 12.0, 10.0)
	_arc(sc, 100.0, deg_to_rad(A0), deg_to_rad(A0 + SWEEP), INK3, 12.0)
	var top_kmh := _top_speed()
	var sa := deg_to_rad(A0 + SWEEP * clampf(speed_kmh / top_kmh, 0.0, 1.0))
	if speed_kmh > 0.0:
		_arc(sc, 100.0, deg_to_rad(A0), maxf(deg_to_rad(A0) + 0.01, sa), HOT, 5.0) # F44: same encoding as the dial
	_rpm_ticks(tc, 91.0, 76.0, 82.0, 122.0, 16) # twin: the same clearance rule as the dial (nit 5)
	var step := 20 if top_kmh <= 240.0 else 40
	var v := 0.0
	while v <= top_kmh + 0.1:
		var a := deg_to_rad(A0 + SWEEP * v / top_kmh)
		var big := int(v) % (step * 2) == 0
		draw_line(sc + Vector2.from_angle(a) * 91.0, sc + Vector2.from_angle(a) * (76.0 if big else 82.0), TICK, 2.0 if big else 1.0, true)
		if big:
			var p := sc + Vector2.from_angle(a) * 116.0 # F41: off the sweep band, both faces
			_text(Vector2(p.x, p.y + 5), str(roundi(v)), 15, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		v += step
	_needle(tc, _ang(rpm), 96.0, FLASH)
	_needle(sc, sa, 96.0, ZONE)
	var rs := _numeric_rpm()
	var rw := _text_w(rs, 28, 600) + 5 + _text_w("RPM", 15)
	_text(Vector2(160 - rw * 0.5, 240), rs, 28, TEXT, HORIZONTAL_ALIGNMENT_LEFT, 600)
	_text(Vector2(160 - rw * 0.5 + _text_w(rs, 28, 600) + 5, 240), "RPM", 15, MUTED)
	var ss := str(roundi(speed_kmh))
	var sw := _text_w(ss, 28, 600) + 5 + _text_w("KM/H", 15)
	_text(Vector2(520 - sw * 0.5, 240), ss, 28, TEXT, HORIZONTAL_ALIGNMENT_LEFT, 600)
	_text(Vector2(520 - sw * 0.5 + _text_w(ss, 28, 600) + 5, 240), "KM/H", 15, MUTED)
	draw_rect(Rect2(300, 44, 80, 86), INK2)
	draw_rect(Rect2(300, 44, 80, 86), LINE_HI, false, 1.0)
	_text(Vector2(340, 112), _gear_text(), 64, _gear_colour(), HORIZONTAL_ALIGNMENT_CENTER, 700)
	_text(Vector2(340, 154), "OIL", 14, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	var os := str(roundi(oil_c))
	var ow := _text_w(os, 28, 600) + 3 + _text_w("°C", 15)
	_text(Vector2(340 - ow * 0.5, 190), os, 28, TEXT, HORIZONTAL_ALIGNMENT_LEFT, 600)
	_text(Vector2(340 - ow * 0.5 + _text_w(os, 28, 600) + 3, 190), "°C", 15, MUTED)
	draw_rect(Rect2(296, 202, 88, 8), INK3)
	var oil_frac := clampf((oil_c - 50.0) / 90.0, 0.0, 1.0)
	draw_rect(Rect2(296, 202, 88 * oil_frac, 8), KILL if oil_c >= OIL_KILL_C else (WARN if oil_c >= OIL_WARN_C else ZONE))
	_text(Vector2(340, 238), "FUEL", 14, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(296, 238), "E", 11, MUTED, HORIZONTAL_ALIGNMENT_CENTER) # nit 6: same E/F graduations as the dial
	_text(Vector2(384, 238), "F", 11, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_fuel_bar(Rect2(296, 246, 88, 10))
	_info_row(340, 308, 20)


# The speed gauge's full scale in km/h, set by the host from the bike's top-gear speed at the redline.
var speed_scale_kmh := 240.0


func _top_speed() -> float:
	return maxf(80.0, speed_scale_kmh)
