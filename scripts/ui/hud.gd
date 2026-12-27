class_name Hud
extends CanvasLayer

# Minimal dashboard in the style of a modern sport bike TFT: a rev dial with a red redline zone,
# big speed on the right, the gear in the dial, the rpm figure under the speed, and one line of readouts.

const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")
const Cluster := preload("res://scripts/ui/cluster.gd") # preloaded, not a class_name: a patch cannot add a global class to an installed app
const DashView := preload("res://scripts/ui/dash_view.gd")
const DASH_SEEK_S := 0.5 # how often the bike is searched for a modelled dash (a rebuild drops the old one)
const MIN_SCALE := 0.8
const MAX_TRIP_STEP := 0.1 # s, a longer frame (a hitch, the pause) must not add a jump to the trip

signal reserve_changed(pixels: float) # the height the dash takes at the bottom right, so panels above it stay clear

var _panel: DashPanel
var _cluster: Control
var _dash_view: TextureRect # the modelled cockpit, shown in place of the cluster on a bike that has one
var _dash_live := false
var _dash_seek := 0.0
var _toast: PanelContainer
var _toast_label: Label
var _toast_box: StyleBoxFlat
var _refusal_box: StyleBoxFlat
var _toast_time := 0.0 # seconds left to show the message
var mode := 0
var style := 0 # Cluster.Style: 0 dial, 1 bar, 2 twin; a phone always gets the compact strip, its slot between the pads is narrow
var trip_km := 0.0
var trip_litres := 0.0
var _compact := false

# t_80a0f8c9 (the STARTER pad that looked dead on the A56): on a handset an interlock refusal is the only
# answer a pad press ever gets, and the desktop toast is ~1.5 mm of glyph on the 1671x771 phone canvas.
# A refusal is copy that says NO (main.gd:729-732 and kin), so on the phone it is drawn bigger, in the kill
# colour, with a longer hold. The desktop toast stays byte-identical: every branch below keys off _compact.
# The list keys on the game's refusal copy; a new refusal message must read as one or it is added here.
const FLASH_FS := 16
const PHONE_FLASH_FS := 24 # 33.6 physical px on the A56 (~2.2 mm), legible at a glance
const HOLD := 2.0 # the toast's normal hold, desktop and phone alike
const PHONE_REFUSAL_HOLD := 3.0 # a held pad re-flashes; this is the tail after the finger lifts
const REFUSAL_KEYS := ["IGNITION IS OFF", "PULL CLUTCH", "ENGINE STALLED", "BLOCKED", "SHIFT FAILED", "TOO FAST"]


static func is_refusal(text: String) -> bool:
	for key in REFUSAL_KEYS:
		if text.contains(key):
			return true
	return false


func set_mode(index: int) -> void:
	mode = index
	_panel.visible = index == 1
	_panel.engine_mode = index == 1
	_show_dash()


# The modelled dash takes the cluster's corner when the bike has one.
func _show_dash() -> void:
	_cluster.visible = mode == 0 and not _dash_live
	_dash_view.visible = mode == 0 and _dash_live
	_emit_reserve()


func _ready() -> void:
	_panel = DashPanel.new()
	_panel.anchor_left = 1.0
	_panel.anchor_top = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -640.0
	_panel.offset_top = -250.0
	_panel.offset_right = -16.0
	_panel.offset_bottom = -16.0
	add_child(_panel)
	_compact = OS.has_feature("mobile")
	_cluster = Cluster.new()
	_cluster.anchor_left = 1.0
	_cluster.anchor_top = 1.0
	_cluster.anchor_right = 1.0
	_cluster.anchor_bottom = 1.0
	add_child(_cluster)
	_dash_view = DashView.new()
	_dash_view.anchor_left = 1.0
	_dash_view.anchor_top = 1.0
	_dash_view.anchor_right = 1.0
	_dash_view.anchor_bottom = 1.0
	_dash_view.visible = false
	add_child(_dash_view)
	_build_toast()
	set_style(style)
	get_viewport().size_changed.connect(func() -> void: set_style(style))


# 0 dial, 1 bar, 2 twin. The cluster is sized in its own design units (its VIEW) times a scale and pinned to the bottom right.
func set_style(index: int) -> void:
	style = clampi(index, 0, 2)
	var s: int = Cluster.Style.COMPACT if _compact else style
	_cluster.set_style(s)
	var view: Vector2 = Cluster.VIEW[s]
	var k := _scale_for(s, view)
	_cluster.offset_left = -16.0 - view.x * k
	_cluster.offset_top = -16.0 - view.y * k
	_cluster.offset_right = -16.0
	_cluster.offset_bottom = -16.0
	_cluster.custom_minimum_size = view * k
	var dash_width := Cluster.VIEW[Cluster.Style.DIAL].x * _scale_for(Cluster.Style.DIAL, Cluster.VIEW[Cluster.Style.DIAL]) as float
	_dash_view.offset_left = -16.0 - dash_width
	_dash_view.offset_top = -16.0 - dash_width / DashView.ASPECT
	_dash_view.offset_right = -16.0
	_dash_view.offset_bottom = -16.0
	_emit_reserve()


func _emit_reserve() -> void:
	reserve_changed.emit(16.0 + ((-16.0 - _dash_view.offset_top if _dash_live else _cluster.custom_minimum_size.y) if mode == 0 else (234.0 if mode == 1 else 0.0)) + 16.0)


# The mockup draws the cluster 340 px wide on a 1280 px frame (the twin 640): that share of the viewport width, so it is as large as the design at any
# window size. The phone's compact strip stays 1:1, since it has to fit the slot between the pads.
func _scale_for(s: int, view: Vector2) -> float:
	if s == Cluster.Style.COMPACT:
		return 1.0
	var share := 0.5 if s == Cluster.Style.TWIN else 340.0 / 1280.0
	var k := get_viewport().get_visible_rect().size.x * share / view.x if is_inside_tree() else 1.0
	return maxf(k, MIN_SCALE) # a tiny or not yet sized viewport must not shrink the dash to nothing


func cycle_page() -> void:
	_cluster.cycle_page()


# A new trip: the distance, the fuel and so the average start again (at a refuel).
func reset_trip() -> void:
	trip_km = 0.0
	trip_litres = 0.0


# The toast: a short message at the top centre on a solid plate with a hot underline (shift hints, "TANK FILLED").
# F17: a filled card, not an empty outline; the underline is the same tab grammar, the plate is solid over the scene.
# R1: it starts at TOP_BAND, below the perf strip. The strip is an opaque plate on CanvasLayer 3 (fps_overlay.gd:21,
# above the HUD), anchored top-right and growing leftward with its text, so a toast inside the band loses its tail to
# it: measured on the stall sheets as "ENGINE STALLED: HOLD START TO RESTAR" at 1920x1080 and "...TO RES" at 540x960.
# The band already carries that rule (engine_stats.gd:19 starts its card at TOP_BAND for the same reason).
func _build_toast() -> void:
	_toast = PanelContainer.new()
	_toast.theme = UiTheme.build()
	var box := UiTheme.plate(UiTheme.R_CTL, 18, 8)
	box.set_border_width_all(1)
	box.border_color = UiTheme.EDGE # a boundary you can see; the underline stays the tabs' grammar (F16), so none here
	_toast_box = box
	_refusal_box = box.duplicate() # t_80a0f8c9: the same plate, ringed in the kill red — a refusal reads as a NO
	_refusal_box.border_color = UiTheme.KILL
	_refusal_box.set_border_width_all(2)
	_toast.add_theme_stylebox_override("panel", box)
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = UiTheme.TOP_BAND
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.visible = false
	_toast_label = Label.new()
	_toast_label.add_theme_font_override("font", UiTheme.font(UiTheme.Face.UI, 600))
	_toast_label.add_theme_font_size_override("font_size", FLASH_FS)
	_toast.add_child(_toast_label)
	add_child(_toast)


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		_toast.visible = _toast_time > 0.0 and mode != 2 and not _paused
	_cluster.flash_phase = Time.get_ticks_msec() % 180 >= 90
	_dash_view.screen.flash_phase = _cluster.flash_phase
	_dash_seek -= delta
	# shortcut: the phone keeps its strip, a second render of the scene is untested against its 120 fps gate
	if _dash_seek <= 0.0 and not _compact:
		_dash_seek = DASH_SEEK_S
		var live: bool = _dash_view.attach(get_parent())
		if live != _dash_live:
			_dash_live = live
			_show_dash()


# F22: paused is not a live screen: the toast is hidden while the pause menu is up (main.gd hides the perf strip).
func set_paused(on: bool) -> void:
	_paused = on
	_toast.visible = not on and _toast_time > 0.0 and mode != 2


var _paused := false


# Refreshes every readout from the bike state. Called once per frame.
func flash(text: String) -> void:
	_panel.flash(text)
	_toast_label.text = text
	var refusal := _compact and is_refusal(text) # t_80a0f8c9: only the phone grows the refusal; desktop is untouched
	_toast_label.add_theme_font_size_override("font_size", PHONE_FLASH_FS if _compact else FLASH_FS)
	if refusal:
		_toast_label.add_theme_color_override("font_color", UiTheme.KILL_TEXT)
		_toast.add_theme_stylebox_override("panel", _refusal_box)
	else:
		_toast_label.remove_theme_color_override("font_color")
		_toast.add_theme_stylebox_override("panel", _toast_box)
	_toast_time = PHONE_REFUSAL_HOLD if refusal else HOLD
	_toast.visible = mode != 2 and not _paused


# spl_db is the meter a metre behind the tailpipe (SplMeter); it is shown next to the rpm so an exhaust change can be
# read off the dash instead of guessed at by ear.
func update(sim: EngineSim, spec: EngineSpec, clutch_held: bool, throttle: float = 0.0, spl_db: float = -100.0) -> void:
	var kmh := sim.speed * 3.6
	var density: float = FuelTank.PROPERTIES[sim.fuel.kind].density
	var kml := Units.km_per_litre(kmh, sim.fuel_flow, density)
	# below this fuel flow the ratio is just noise (it divides by almost nothing), so the readout shows no value
	var economy := "%.1f km/L" % minf(kml, 999.0) if kmh > 3.0 and kml > 0.0 and sim.fuel_flow > 0.05 else "-- km/L"
	# ABS wins over the plain BRAKE hint while it is modulating: that is the moment the rider needs to see
	var hint := "ABS" if sim.abs_active() else "TC" if sim.traction_control_active() else ("CLUTCH IN" if clutch_held else ("BRAKE" if sim.brake > 0.0 else ""))
	var state := "RUNNING" if sim.running else ("CRANKING" if sim.rpm > 1.0 else "STOPPED")
	# the engine page shows the compression ratio as the gas sees it: late intake closing throws swept volume back out,
	# so the effective figure sits under the geometric one
	var info := "Throttle %.0f%%   O2 λ %.2f   Knocks %d   CR %.1f:1 (eff %.1f:1)" % [
		throttle * 100.0, sim.o2_lambda(), sim.knock_count,
		sim.compression_ratio_geometric(), sim.compression_ratio_effective()] if mode == 1 else "%s   %s" % [economy, hint]
	_panel.set_values(sim.rpm, spec.redline_rpm, kmh, sim.gear.label(), info, state, spl_db)
	_update_cluster(sim, spec, kmh, density, kml, throttle)


# Fuel economy now, the trip average, the range left in the tank: distance and fuel are summed each frame; the average is distance
# over fuel since the last reset, and the range is the fuel left times that average (the economy now stands in until the trip has fuel).
func _update_cluster(sim: EngineSim, spec: EngineSpec, kmh: float, density: float, kml: float, throttle: float) -> void:
	var dt := minf(get_process_delta_time(), MAX_TRIP_STEP)
	trip_km += kmh / 3600.0 * dt
	trip_litres += sim.fuel_flow / density * dt # g/s over kg/m3 is litres per second
	var has_now := kmh > Cluster.MIN_ECON_KMH and sim.fuel_flow > 0.05 and kml > 0.0
	for c: Control in [_cluster, _dash_view.screen]:
		c.on = sim.running or sim.rpm > 1.0
		c.rpm = sim.rpm
		c.redline = spec.redline_rpm
		c.speed_kmh = kmh
		c.gear = sim.gear.label()
		c.throttle = throttle
		c.fuel_fraction = sim.fuel.fraction()
		c.oil_c = sim.oil_c
		c.coolant_c = sim.coolant_c
		c.econ_now = minf(kml, 99.9) if has_now else -1.0
		c.econ_avg = trip_km / trip_litres if trip_litres > 0.01 else maxf(c.econ_now, 0.0)
		c.trip_km = trip_km
		c.range_km = c.fuel_fraction * FuelTank.TANK_LITRES * c.econ_avg if c.econ_avg > 0.0 else -1.0
		c.speed_scale_kmh = _speed_scale(sim, spec)
		c.has_modes = spec.has_quickshifter or spec.has_launch_control or spec.abs_hardware()
		c.power_mode = spec.power_mode
		c.abs_text = "ON" if spec.abs_hardware() else "OFF"
		c.abs_modulating = sim.abs_active()
		c.launch_active = sim.ecu.is_launch_active()
		c.quickshift_active = sim.ecu.is_quickshifter_active()
		c.lamps = _lamps(spec)
		c.queue_redraw()


# The lamps a bike has fitted and the sim can drive (the ZX-25R has a quickshifter and launch control; a bike without ABS has no ABS lamp).
func _lamps(spec: EngineSpec) -> Array:
	var l := ["n"]
	if spec.abs_hardware():
		l.append("abs")
	if spec.has_launch_control:
		l.append("lc")
	if spec.has_quickshifter:
		l.append("qs")
	l.append_array(["shift", "fuel"])
	return l


# The twin's speed gauge ends at the next 40 km/h above the top-gear speed at the redline.
func _speed_scale(_sim: EngineSim, spec: EngineSpec) -> float:
	var ratios: Array = spec.gear_ratios
	if ratios.is_empty():
		return 240.0
	var total: float = spec.primary_ratio * float(ratios.back()) * spec.final_drive
	if total <= 0.0:
		return 240.0
	var top := spec.redline_rpm * TAU / 60.0 / total * EngineSim.tire_radius_m(spec) * 3.6
	return maxf(80.0, ceilf(top / 40.0) * 40.0)


# The dashboard itself: everything is drawn here, so it stays crisp at any window size.
class DashPanel extends Control:
	const TEXT := UiTheme.TEXT
	const DIM := UiTheme.MUTED
	const RED := UiTheme.KILL
	const GREEN := UiTheme.OK
	const RULE := UiTheme.LINE

	var rpm := 0.0
	var redline := 10000.0
	var speed := 0.0
	var gear := "N"
	var info := ""
	var top_info := ""
	var flash_text := ""
	var flash_time := 0.0 # seconds left to show the shift message
	var engine_mode := false
	var spl := -100.0 # dB SPL, a metre behind the tailpipe

	func _init() -> void:
		custom_minimum_size = Vector2(640, 240)
		grow_horizontal = Control.GROW_DIRECTION_BEGIN
		grow_vertical = Control.GROW_DIRECTION_BEGIN
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func flash(text: String) -> void:
		flash_text = text
		flash_time = 2.0
		queue_redraw()

	func _process(delta: float) -> void:
		if flash_time > 0.0:
			flash_time = maxf(flash_time - delta, 0.0)
			queue_redraw()

	func set_values(new_rpm: float, new_redline: float, new_speed: float, new_gear: String, new_info: String, new_top: String, new_spl: float) -> void:
		rpm = new_rpm
		redline = new_redline
		speed = new_speed
		gear = new_gear
		info = new_info
		top_info = new_top
		spl = new_spl
		queue_redraw()

	func _fit_font_size(font: Font, text: String, width: float, font_size: int) -> int:
		var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		return maxi(1, floori(font_size * minf(1.0, width / maxf(text_width, 1.0))))

	func _draw() -> void:
		var font := UiTheme.font(UiTheme.Face.NUM, 600)
		draw_rect(Rect2(Vector2.ZERO, size), UiTheme.PLATE_BG)
		draw_rect(Rect2(Vector2.ZERO, size), RULE, false, 1.0)
		draw_string(font, Vector2(20.0, 25.0), "ENGINE SPEED  /  x1000 RPM", HORIZONTAL_ALIGNMENT_LEFT, 240, 14, DIM)
		var header := flash_text if flash_time > 0.0 else top_info
		draw_string(font, Vector2(size.x - 320.0, 25.0), header, HORIZONTAL_ALIGNMENT_RIGHT, 300, _fit_font_size(font, header, 300.0, 16), UiTheme.HOT_HI if flash_time > 0.0 else DIM)

		var max_rpm := maxf(3000.0, ceilf((redline + 1000.0) / 1000.0) * 1000.0)
		var bar_width := size.x - 40.0
		var bar := Rect2(20.0, 39.0, bar_width, 12.0)
		draw_rect(bar, UiTheme.INK_3)
		var red_start := clampf(redline / max_rpm, 0.0, 1.0) * bar_width
		draw_rect(Rect2(20.0 + red_start, 39.0, bar_width - red_start, 12.0), UiTheme.BAND_RED)
		var filled := clampf(rpm / max_rpm, 0.0, 1.0) * bar_width
		if filled > 0.0:
			draw_rect(Rect2(20.0, 39.0, minf(filled, red_start), 12.0), UiTheme.ZONE)
			if filled > red_start:
				draw_rect(Rect2(20.0 + red_start, 39.0, filled - red_start, 12.0), RED)
		var tick_step := 2000.0 if max_rpm <= 16000.0 else 4000.0
		var tick := 0.0
		while tick <= max_rpm:
			var tick_x := 20.0 + tick / max_rpm * bar_width
			draw_line(Vector2(tick_x, 54.0), Vector2(tick_x, 58.0), DIM, 1.0)
			draw_string(font, Vector2(clampf(tick_x - 14.0, 20.0, size.x - 48.0), 73.0), str(roundi(tick / 1000.0)), HORIZONTAL_ALIGNMENT_CENTER, 28, 12, DIM)
			tick += tick_step

		draw_string(font, Vector2(24.0, 102.0), "GEAR", HORIZONTAL_ALIGNMENT_LEFT, 100, 14, DIM)
		draw_string(font, Vector2(24.0, 176.0), gear, HORIZONTAL_ALIGNMENT_LEFT, 100, 68, GREEN if gear == "N" else TEXT)
		draw_line(Vector2(135.0, 90.0), Vector2(135.0, 182.0), RULE, 1.0)
		draw_string(font, Vector2(158.0, 102.0), "REDLINE" if engine_mode else "SPEED", HORIZONTAL_ALIGNMENT_LEFT, 160, 14, DIM)
		var speed_text := str(roundi(redline if engine_mode else speed))
		draw_string(font, Vector2(158.0, 176.0), speed_text, HORIZONTAL_ALIGNMENT_LEFT, 140, _fit_font_size(font, speed_text, 140.0, 68), TEXT)
		draw_string(font, Vector2(310.0, 176.0), "rpm" if engine_mode else "km/h", HORIZONTAL_ALIGNMENT_LEFT, 70, 18, DIM)
		draw_line(Vector2(390.0, 90.0), Vector2(390.0, 182.0), RULE, 1.0)
		draw_string(font, Vector2(414.0, 102.0), "RPM", HORIZONTAL_ALIGNMENT_LEFT, 160, 14, DIM)
		var rpm_text := UiTheme.thousands(roundi(rpm)) # rule 9: one thousands convention on every screen
		draw_string(font, Vector2(414.0, 160.0), rpm_text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 434.0, _fit_font_size(font, rpm_text, size.x - 434.0, 40), RED if rpm >= redline else TEXT)
		draw_string(font, Vector2(414.0, 188.0), "MIC 0.5 m 45°  " + SplMeter.text(spl), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 434.0, 15, DIM)
		draw_line(Vector2(20.0, size.y - 42.0), Vector2(size.x - 20.0, size.y - 42.0), RULE, 1.0)
		draw_string(font, Vector2(24.0, size.y - 15.0), info, HORIZONTAL_ALIGNMENT_LEFT, size.x - 48.0, 16, DIM)
