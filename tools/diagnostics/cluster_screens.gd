extends SceneTree

# Screenshots of the real game window with each instrument cluster style (dial, bar, twin, the compact phone strip) in a cruising state and at the
# limiter, plus every info page. The cluster is fed fixed values with the game's own update paused, so the shots are repeatable.
# Needs a window. Run: godot --path . -s res://tools/diagnostics/cluster_screens.gd
# Writes tools/diagnostics/out/cluster_<name>.png

var _main: Node


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await _frames(4)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/diagnostics/out"))
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://tools/diagnostics/out/cluster_%s.png" % name))
	print("shot ", name, " cluster ", _main._hud._cluster.size, " vp ", root.get_visible_rect().size, " win ", root.size)


# F37: the rig hand-feeds the dash a synthetic state with the sim frozen, so the live stats card would keep its last
# real (boot-time) numbers and read RPM 0 against a 9000 rpm needle. Push the same state through the card's own setter
# so the two agree in the shot. Rig-side only: no sim file is touched, and the card's real read path is untouched.
func _sync_stats(rpm: float, kmh: float, gear: String, thr: float, fuel: float) -> void:
	var torque := 0.0 if rpm < 1.0 else 118.0
	var power := 0.0 if rpm < 1.0 else torque * rpm * TAU / 60.0 / 745.7
	_main._stats.set_engine_data("RPM %.0f   Instant crank torque %.1f N·m\nInstant power %.1f hp\nGear %s   Speed %.0f km/h\nThrottle %d%%\nFuel %.0f%%" % [rpm, torque, power, gear, kmh, roundi(thr * 100.0), fuel * 100.0])
	_main._stats.set_sensors("Chamber peak: mean 843 °C\nHottest cylinder 861 °C\nExhaust 704 °C   O2 λ 0.88")


func _state(c: Control, rpm: float, kmh: float, gear: String, thr := 0.5, fuel := 0.62) -> void:
	c.on = true
	c.rpm = rpm
	c.redline = 15000.0
	c.speed_kmh = kmh
	c.gear = gear
	c.throttle = thr
	c.fuel_fraction = fuel
	c.oil_c = 96.0
	c.coolant_c = 88.0
	c.econ_now = 18.4 if kmh > 3.0 else -1.0
	c.econ_avg = 21.6
	c.trip_km = 42.7
	c.range_km = fuel * 12.0 * 21.6
	c.has_modes = true
	c.speed_scale_kmh = 160.0
	c.lamps = ["n", "abs", "lc", "qs", "shift", "fuel"]
	c.queue_redraw()
	_sync_stats(rpm, kmh, gear, thr, fuel)


func _init() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await _frames(10)
	_main.set_process(false)
	_main._panel.visible = false
	# F37: keep the stats card in frame (it is in the real HUD, and was in the before set) and make it read the same
	# synthetic state as the dash — see _sync_stats. In the running game both read the same _sim, so this only aligns
	# what the frozen rig feeds them.
	_main._stats.visible = true
	var hud: Hud = _main._hud
	hud.set_mode(0)
	hud.set_process(false)
	var c: Control = hud._cluster
	for style in 3:
		hud.set_style(style)
		var tag: String = ["dial", "bar", "twin"][style]
		_state(c, 9000.0, 96.0, "4")
		await _shot("%s_cruise" % tag)
		_state(c, 14900.0, 118.0, "6", 1.0)
		c.flash_phase = true
		await _shot("%s_limiter" % tag)
		c.flash_phase = false
	hud.set_style(0)
	for page in 5:
		_state(c, 5200.0, 62.0, "3")
		c.info_page = page
		await _shot("dial_page%d" % (page + 1))
	_state(c, 1400.0, 0.0, "N", 0.0, 0.08)
	c.info_page = 0
	await _shot("dial_idle_lowfuel")
	hud._compact = true
	hud.set_style(0)
	_state(c, 9000.0, 96.0, "4")
	await _shot("compact_cruise")
	root.size = Vector2i(960, 540)
	await _frames(6)
	await _shot("compact_small_window")
	quit(0)
