extends "res://scripts/ui/cluster.gd"

# The real instrument faces, drawn with the HUD cluster's state. Coordinates are pixels measured on the reference
# pictures named in docs/dash_references.md; DESIGN is the part of each picture that the face covers.

const DESIGN := {"r1m": Rect2(4, 4, 324, 184), "zx25r": Rect2(0, 75, 975, 520)}
const LCD := Color(0.83, 0.85, 0.86)
const INK := Color(0.06, 0.07, 0.08)
const WHITE := Color.WHITE
const GREY := Color(0.45, 0.46, 0.48)
const DARK := Color(0.19, 0.20, 0.21)
const RED := Color(0.90, 0.13, 0.10)
const GREEN := Color(0.15, 0.80, 0.30)
# where 1000..15000 rpm sit on the R1M's swept scale
const R1M_SCALE := [Vector2(16, 90), Vector2(24, 81), Vector2(35, 73), Vector2(49, 65), Vector2(68, 58), Vector2(94, 52),
	Vector2(123, 49), Vector2(151, 47), Vector2(179, 47), Vector2(209, 47), Vector2(228, 47), Vector2(246, 47),
	Vector2(264, 47), Vector2(282, 47), Vector2(301, 47)]
const ZX_HUB := Vector2(384, 345)
const ZX_RED_RPM := 17000.0 # printed face: 0 to 20, red from 17

var face := "r1m"


func _scale() -> float:
	var d: Rect2 = DESIGN[face]
	return minf(size.x / d.size.x, size.y / d.size.y)


func _origin() -> Vector2:
	var d: Rect2 = DESIGN[face]
	return (size - d.size * _scale()) * 0.5 - d.position * _scale()


func _draw() -> void:
	_k = _scale()
	draw_set_transform(_origin(), 0.0, Vector2(_k, _k))
	if face == "r1m":
		_draw_r1m()
	else:
		_draw_zx25r()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _mid(at: Vector2, text: String, fs: int, col: Color) -> void:
	_text(at, text, fs, col, HORIZONTAL_ALIGNMENT_CENTER, 700)


# The point on the R1M's scale for an engine speed.
static func r1m_point(speed: float) -> Vector2:
	var i := clampf(speed / 1000.0 - 1.0, 0.0, R1M_SCALE.size() - 1.001)
	return (R1M_SCALE[int(i)] as Vector2).lerp(R1M_SCALE[int(i) + 1], i - int(i))


# The ZX-25R needle's angle, radians clockwise from three o'clock: the bottom 4000 rpm are squeezed on the real face.
static func zx_angle(speed: float) -> float:
	var r := clampf(speed, 0.0, 20000.0)
	return deg_to_rad(84.6 + r / 4000.0 * 25.4 if r < 4000.0 else 110.0 + (r - 4000.0) * 0.011788)


# 2015 R1 / R1M, street mode.
func _draw_r1m() -> void:
	draw_rect(DESIGN.r1m, Color.BLACK)
	draw_rect(Rect2(13, 12, 306, 17), GREY, false, 1.0)
	if lamps.has("qs"):
		draw_rect(Rect2(48, 14, 23, 13), WHITE)
		_mid(Vector2(59.5, 25), "QS", 11, Color.BLACK)
	draw_rect(Rect2(75, 14, 23, 13), WHITE)
	_mid(Vector2(86.5, 25), "LIF", 11, Color.BLACK)
	var now := Time.get_time_dict_from_system()
	_text(Vector2(314, 25), "%d:%02d" % [now.hour, now.minute], 12, WHITE, HORIZONTAL_ALIGNMENT_RIGHT)

	# the swept tach: a thin scale, filled up to the engine speed
	var line := PackedVector2Array([Vector2(16, 118)])
	line.append_array(PackedVector2Array(R1M_SCALE))
	draw_polyline(line, WHITE, 1.0, true)
	draw_line(r1m_point(13500.0), R1M_SCALE[14] + Vector2(18, 0), RED, 2.0)
	if on:
		var lit := PackedVector2Array([Vector2(17, 118)])
		for i in range(1, int(clampf(rpm, 1000.0, 15000.0) / 250.0) + 1):
			if i * 250.0 >= 1000.0:
				lit.append(r1m_point(i * 250.0) + Vector2(1, 3))
		if lit.size() > 1:
			draw_polyline(lit, WHITE, 6.0, true)
	for i in R1M_SCALE.size():
		_mid((R1M_SCALE[i] as Vector2) + Vector2(1, -5), str(i + 1), 10, RED if i >= 13 else WHITE)

	_mid(Vector2(198, 108), str(roundi(speed_kmh)), 46, WHITE)
	_text(Vector2(224, 108), "km/h", 9, WHITE)
	var n := gear.to_int()
	draw_rect(Rect2(166, 112, 89, 38), GREY, false, 1.0)
	_mid(Vector2(181, 139), str(n - 1) if n > 1 else ("1" if gear == "N" else ""), 22, GREY)
	_mid(Vector2(211, 143), gear, 36, GREEN if gear == "N" else WHITE)
	_mid(Vector2(242, 139), "2" if gear == "N" else (str(n + 1) if n < 6 else ""), 22, GREY)
	_text(Vector2(19, 130), "A.TEMP", 8, WHITE)
	_text(Vector2(140, 131), "-- °C", 14, WHITE, HORIZONTAL_ALIGNMENT_RIGHT) # no air temperature in the sim
	_text(Vector2(19, 148), "C.TEMP", 8, WHITE)
	_text(Vector2(140, 149), "%d °C" % roundi(coolant_c), 14, WHITE, HORIZONTAL_ALIGNMENT_RIGHT)

	# front brake pressure and fore-aft G: scales only, the sim hands the HUD neither
	for x: float in [278.0, 286.0]:
		draw_rect(Rect2(x, 63, 4, 84), DARK)
	for i in 8:
		draw_line(Vector2(265, 64 + i * 11.7), Vector2(276, 64 + i * 11.7), WHITE, 1.0)
		draw_line(Vector2(292, 64 + i * 11.7), Vector2(312, 64 + i * 11.7), GREY, 1.0)
	draw_arc(Vector2(270, 146), 5, 0, TAU, 12, WHITE, 1.5, true)
	draw_circle(Vector2(311, 92), 4, WHITE)
	draw_rect(Rect2(305, 99, 12, 22), WHITE)
	draw_circle(Vector2(311, 126), 5, WHITE)

	var boxes := [[14.0, "MODE-%s" % "A"], [94.0, "PWR 1"], [169.0, "TCS 3"], [243.0, "SCS 2"]] # the rider's settings are not modelled
	for i in boxes.size():
		var x: float = boxes[i][0]
		draw_rect(Rect2(x, 162, 74, 16), WHITE if i == 0 else DARK)
		_mid(Vector2(x + 37, 175), boxes[i][1], 12, Color.BLACK if i == 0 else WHITE)


func _lamp(at: Vector2, text: String, lit: Color, fs := 20) -> void:
	draw_rect(Rect2(at - Vector2(24, 17), Vector2(48, 34)), DARK)
	_mid(at + Vector2(0, fs * 0.35), text, fs, lit if lit.a > 0.0 else GREY)


# 2020 ZX-25R: analog tachometer with the gear and clock window, and the LCD beside it.
func _draw_zx25r() -> void:
	draw_rect(DESIGN.zx25r, Color(0.13, 0.14, 0.15))
	draw_circle(ZX_HUB, 240, Color(0.32, 0.34, 0.35))
	draw_circle(ZX_HUB, 224, Color(0.045, 0.047, 0.055))
	draw_arc(ZX_HUB, 214, zx_angle(ZX_RED_RPM), zx_angle(20000.0), 24, RED, 7.0, true)
	for k in 21:
		var way := Vector2.from_angle(zx_angle(k * 1000.0))
		var col := RED if k * 1000.0 >= ZX_RED_RPM else WHITE
		if k >= 3:
			draw_line(ZX_HUB + way * 128, ZX_HUB + way * (162 if k % 2 == 0 else 150), col, 4.0 if k % 2 == 0 else 2.0, true)
		if k % 2 == 0 and k != 2:
			_mid(ZX_HUB + way * 188 + Vector2(0, 11), str(k), 32, col)
	_mid(Vector2(352, 286), "x1000", 19, WHITE)
	_mid(Vector2(396, 304), "r/min", 17, WHITE)

	# gear and clock window, inside the right of the dial
	draw_colored_polygon(PackedVector2Array([Vector2(452, 330), Vector2(492, 270), Vector2(580, 264), Vector2(603, 310),
		Vector2(603, 462), Vector2(580, 478), Vector2(490, 478), Vector2(452, 405)]), LCD)
	_mid(Vector2(526, 301), "GEAR", 22, INK)
	_mid(Vector2(526, 370), gear, 80, INK)
	draw_line(Vector2(470, 390), Vector2(590, 370), INK, 2.0)
	_text(Vector2(478, 404), "CLOCK", 13, INK)
	var now := Time.get_time_dict_from_system()
	_mid(Vector2(540, 432), "%d:%02d" % [posmod(now.hour - 1, 12) + 1, now.minute], 34, INK)

	draw_colored_polygon(PackedVector2Array([Vector2(600, 214), Vector2(858, 168), Vector2(890, 428), Vector2(626, 478)]), LCD)
	_text(Vector2(618, 221), "F", 17, INK)
	for i in 6: # fuel, filled from the bottom
		draw_rect(Rect2(608, 298 - i * 13, 36, 9), INK if i < roundi(fuel_fraction * 6.0) else Color(0.66, 0.68, 0.70))
	_text(Vector2(646, 318), "E", 17, INK)
	_text(Vector2(646, 334), "H", 17, INK)
	for i in 6: # coolant, 40 to 120 °C
		draw_rect(Rect2(622 + i * 3, 405 - i * 12, 24, 8), INK if coolant_c >= 40.0 + i * 16.0 else Color(0.66, 0.68, 0.70))
	_text(Vector2(646, 434), "C", 17, INK)
	_text(Vector2(848, 218), "%.1f" % trip_km, 34, INK, HORIZONTAL_ALIGNMENT_RIGHT, 700)
	_text(Vector2(851, 229), "km", 13, INK, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(Vector2(704, 236), "TRIP A", 14, INK)
	draw_line(Vector2(650, 250), Vector2(858, 219), INK, 2.0)
	_text(Vector2(852, 318), str(roundi(speed_kmh)), 88, INK, HORIZONTAL_ALIGNMENT_RIGHT, 700)
	_text(Vector2(869, 332), "km/h", 17, INK, HORIZONTAL_ALIGNMENT_RIGHT, 700)
	draw_line(Vector2(652, 348), Vector2(872, 334), INK, 2.0)
	_text(Vector2(668, 357), "POWER KTRC KQS", 14, INK)
	draw_colored_polygon(PackedVector2Array([Vector2(668, 365), Vector2(706, 361), Vector2(676, 412)]), INK)
	_mid(Vector2(683, 385), power_mode, 24, LCD)
	_mid(Vector2(741, 397), "-", 32, INK) # the traction level is not handed to the HUD
	_text(Vector2(768, 381), "AV", 14, INK)
	_text(Vector2(852, 404), "%.1f" % econ_avg if econ_avg > 0.0 else "--.-", 32, INK, HORIZONTAL_ALIGNMENT_RIGHT, 700)
	_text(Vector2(882, 420), "km/L", 13, INK, HORIZONTAL_ALIGNMENT_RIGHT)

	for button: Vector2 in [Vector2(130, 262), Vector2(164, 496)]:
		draw_circle(button, 34, DARK)
	_lamp(Vector2(140, 195), "◀", Color.TRANSPARENT, 28)
	_lamp(Vector2(578, 137), "▶", Color.TRANSPARENT, 28)
	_lamp(Vector2(63, 254), "KTRC", Color.TRANSPARENT, 16)
	_lamp(Vector2(55, 304), "FI", Color.TRANSPARENT)
	_lamp(Vector2(53, 350), "HI", Color.TRANSPARENT)
	_lamp(Vector2(102, 334), "!", Color.TRANSPARENT, 24)
	_lamp(Vector2(82, 388), "N", lamp_colour("n"), 28)
	_lamp(Vector2(62, 432), "ABS", lamp_colour("abs"), 17)
	var shift := lamp_colour("shift")
	draw_rect(Rect2(612, 500, 70, 40), shift if shift.a > 0.0 else Color(0.25, 0.05, 0.03))

	# the needle
	var tip := Vector2.from_angle(zx_angle(rpm if on else 0.0))
	var side := tip.orthogonal()
	draw_colored_polygon(PackedVector2Array([ZX_HUB - side * 7, ZX_HUB + tip * 195 - side * 2, ZX_HUB + tip * 195 + side * 2,
		ZX_HUB + side * 7]), Color(1.0, 0.36, 0.34))
	draw_circle(ZX_HUB, 33, Color(0.15, 0.16, 0.18))
