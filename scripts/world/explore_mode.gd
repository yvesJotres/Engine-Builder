extends Node

# Explore mode: ride the current motorcycle round the streets of Badung. The engine, gearbox and brakes are the
# game's own; this adds steering, the street position, an easy-ride assist and the ride loop: reach the flag along
# the streets before the clock runs out, the leftover time carries over, and the best run is kept.

const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")
const START := Vector2(0.0, 0.0) # the map origin, Kuta/Legian
# Riding constants. All ESTIMATE, typical road sport bike figures, none measured for a preset.
const MAX_LEAN := deg_to_rad(42.0) # what a street rider uses; pegs touch near 50
const ROLL_RATE := deg_to_rad(50.0) # per second, how fast the bike is flicked over
const STEER_LOCK := deg_to_rad(28.0) # handlebar lock, sets the walking-pace turning circle
const ROAD_MU := 1.05 # Wheel.TYRE_MU_PEAK
const VERGE_GRIP := 0.55 # grass and gravel against asphalt
const VERGE_ROLLING := 0.08 # added rolling resistance coefficient on the verge
const ARRIVE_M := 12.0
const LEG_MIN := 400.0 # m of road to the next flag
const LEG_MAX := 1200.0
const PACE := 7.0 # m/s the clock allows for
const GRACE_S := 20.0
const SAVE := "user://explore.cfg"

var map := BadungMap.new()
var pos := Vector2.ZERO # m, map frame
var heading := 0.0 # compass radians
var target := -1 # map point of the flag
var route := PackedVector2Array() # flag first, start last
var time_left := 0.0
var flags := 0
var metres := 0.0 # road metres of the legs finished
var best := 0.0
var over := false
var manual := false # the rider shifted once: the gearbox is theirs for the run
var off_road := false
var lean := 0.0 # rad, positive leaning right
var lever := 1.0 # the assist's clutch lever, 1 = pulled in
var _shift_wait := 0.0
var _cranking := false
var _main: Node
var _flag: Node3D
var _land: Node3D
var _info: Label
var _minimap: Control
var _touch_steer := 0.0
var _touch_rear := false
var _dt := 1.0 / 60.0 # the last step ridden; assist() runs before it
var _rng := RandomNumberGenerator.new()


# False when the map cannot be loaded; the caller frees the node.
func setup(main: Node) -> bool:
	_main = main
	if not map.load_map():
		return false
	_rng.randomize()
	add_child(map)
	var config := ConfigFile.new()
	config.load(SAVE)
	best = float(config.get_value("explore", "best", 0.0))
	_build_world()
	_build_screen()
	restart()
	return true


func restart() -> void:
	flags = 0
	metres = 0.0
	time_left = 0.0
	over = false
	manual = false
	pos = START
	to_road()
	_next_flag()


# Puts the bike back on the nearest street, pointing along it, at a standstill.
func to_road() -> void:
	var road := map.nearest(pos, 4)
	if road.is_empty():
		road = map.nearest(START, 4)
	if road.is_empty():
		return
	pos = road.point
	var along: Vector2 = map.points[road.b] - map.points[road.a]
	heading = atan2(along.x, -along.y)
	_main._sim.speed = 0.0
	lean = 0.0
	lever = 1.0


# Called by main before the sim step: launches, shifts and restarts so W, Space and the steering are enough.
# Returns true while it wants the starter held.
func assist(key_clutch: bool) -> bool:
	var sim: EngineSim = _main._sim
	var spec: EngineSpec = _main.spec
	# Space or the brake button is the front lever; C is the rear pedal
	var pedal := 1.0 if _touch_rear or Input.is_physical_key_pressed(KEY_C) else 0.0
	# the right stick is free in explore (no camera on it): pulled back it is the pedal
	var pad := Gamepad.device()
	if pad >= 0:
		pedal = maxf(pedal, Gamepad.stick_axis(pad, Gamepad.right_y_axis, Gamepad.right_y_rest, Gamepad.right_y_inverted))
	sim.rear_pedal = move_toward(maxf(sim.rear_pedal, 0.0), pedal, _dt / EngineSim.BRAKE_APPLY_TIME)
	var own_clutch: bool = key_clutch or _main._touch_clutch > 0.0 or sim.clutch_pull > 0.0
	if KeyboardControls.shift_force(false) != 0.0 or Gamepad.shift_force(Gamepad.device()) != 0.0:
		manual = true
	# the starter stays held until the engine idles on its own, as a rider holds the button
	_cranking = not sim.running or (_cranking and sim.rpm < spec.idle_target_rpm * 0.9)
	if _cranking:
		if not manual:
			sim.gear.gear = 0
		return true
	if manual:
		return false
	if sim.gear.gear == 0 and _main._throttle > 0.05:
		sim.gear.gear = 1
		lever = 1.0
	if sim.gear.gear == 0:
		return false
	var radius := EngineSim.tire_radius_m(spec)
	var road_rpm: float = sim.speed / radius * spec.primary_ratio * float(spec.gear_ratios[sim.gear.gear - 1]) * spec.final_drive * 60.0 / TAU
	var slip := DrivenAxle.slip(sim.rear_wheel_rpm(spec) * TAU / 60.0, sim.speed, radius)
	if not own_clutch:
		sim.clutch_pull = _feather(sim, spec, road_rpm, slip, _dt)
	# gears change on road speed, so a spinning wheel cannot fool them
	_shift_wait = maxf(_shift_wait - _dt, 0.0)
	var up_at: float = spec.redline_rpm * lerpf(0.55, 0.87, _main._throttle)
	if _shift_wait <= 0.0 and road_rpm > up_at and sim.gear.gear < spec.gear_ratios.size():
		sim.gear.gear += 1
		_shift_wait = 0.4
	elif _shift_wait <= 0.0 and sim.gear.gear > 1:
		var lower: float = road_rpm * float(spec.gear_ratios[sim.gear.gear - 2]) / float(spec.gear_ratios[sim.gear.gear - 1])
		if road_rpm < spec.redline_rpm * 0.3 and lower < up_at * 0.85:
			sim.gear.gear -= 1
			_shift_wait = 0.4
	return false


# Pulls away the way a rider does: feeds the lever out only until the clutch carries what the rear tyre can hold, so the
# torque never lights it up, and lets go of the lever once engine and road speed have met. Returns the lever position.
func _feather(sim: EngineSim, spec: EngineSpec, road_rpm: float, slip: float, dt: float) -> float:
	var idle := spec.idle_target_rpm
	if road_rpm > idle * 1.6 and road_rpm > sim.rpm * 0.93:
		lever = move_toward(lever, 0.0, 1.5 * dt) # engine and road have met: home
	elif _main._throttle <= 0.02:
		if road_rpm < idle * 1.2:
			lever = 1.0 # coming to a stop
	else:
		var ratio := spec.primary_ratio * float(spec.gear_ratios[sim.gear.gear - 1]) * spec.final_drive
		# the rear's standing load; the transfer under drive is the margin
		var grip_nm := Wheel.TYRE_MU_PEAK * sim.corner_grip * sim.surface_grip_left * spec.road_mass_kg() * 9.81 * (1.0 - EngineSim.FRONT_STATIC_SHARE) 			* EngineSim.tire_radius_m(spec) / (ratio * EngineSim.DRIVE_EFFICIENCY)
		var engage := clampf(sqrt(grip_nm / maxf(sim.clutch_capacity(spec), 1.0)), 0.0, 1.0) # capacity goes with engagement squared
		var want := lerpf(EngineSim.CLUTCH_BITE_END, EngineSim.CLUTCH_BITE_START, engage)
		if sim.rpm < idle * 1.2 or slip > 0.15:
			want = 0.95
		lever = move_toward(lever, want, 1.5 * dt)
	return lever


func _process(delta: float) -> void:
	if _main._paused:
		return
	_dt = delta
	var sim: EngineSim = _main._sim
	var speed := maxf(sim.speed, 0.0)
	ride(delta, speed, _steer_input())
	pos += Vector2(sin(heading), -cos(heading)) * speed * delta
	var road := map.nearest(pos)
	off_road = road.is_empty() or road.distance > road.half_width + 1.0
	var surface := VERGE_GRIP if off_road else 1.0
	sim.surface_grip_left = surface
	sim.surface_grip_right = surface
	sim.extra_rolling = VERGE_ROLLING if off_road else 0.0
	if not over:
		advance_clock(delta)
	map.place(pos, heading, lean)
	_land.transform = BadungMap.roll(lean) * Transform3D(Basis(), Vector3(0.0, Ground.Y - 0.15, 0.0))
	_lean_view()
	_show(road)


# A motorcycle turns by leaning: at lean phi and speed v it turns at g tan(phi) / v (steady-state cornering). The stick
# asks for a turn; the handlebar lock limits it at walking pace and the lean limit at speed. The grip spent cornering is
# taken from what is left to drive and brake with (friction circle).
func ride(delta: float, speed: float, steer: float) -> void:
	var spec: EngineSpec = _main.spec
	var wheelbase := maxf(spec.wheelbase_m(), 1.0)
	var lean_limit := minf(MAX_LEAN, atan(ROAD_MU * (VERGE_GRIP if off_road else 1.0) * 0.95))
	var curve := tan(STEER_LOCK) / wheelbase
	if speed > 0.1:
		curve = minf(curve, 9.81 * tan(lean_limit) / (speed * speed))
	var wanted := atan(speed * speed * curve * steer / 9.81)
	lean = move_toward(lean, wanted, ROLL_RATE * delta)
	# below this the handlebar steers the bike; above it the lean does
	var yaw := 0.0
	if speed > 0.1:
		var bar := speed * curve * steer
		yaw = lerpf(bar, 9.81 * tan(lean) / speed, clampf((speed - 2.0) / 3.0, 0.0, 1.0))
	heading = wrapf(heading + yaw * delta, -PI, PI)
	var used := absf(tan(lean)) / (ROAD_MU * (VERGE_GRIP if off_road else 1.0))
	_main._sim.corner_grip = sqrt(maxf(1.0 - used * used, 0.05))


# The bike stays upright in the scene, so the world and the camera roll the other way round the tyres' contact line:
# on screen the horizon is level and the bike is leaned.
func _lean_view() -> void:
	var camera: Camera3D = _main._orbit.camera
	_main._orbit._update()
	camera.global_transform = BadungMap.roll(lean) * camera.global_transform


func advance_clock(delta: float) -> void:
	if target < 0:
		return
	if pos.distance_to(map.points[target]) <= ARRIVE_M:
		flags += 1
		metres += pos.distance_to(route[route.size() - 1]) if route.size() < 2 else _route_length()
		_main._hud.flash("FLAG %d" % flags)
		_next_flag()
		return
	time_left -= delta
	if time_left <= 0.0:
		time_left = 0.0
		over = true
		if metres > best:
			best = metres
			var config := ConfigFile.new()
			config.set_value("explore", "best", best)
			config.save(SAVE)


func _route_length() -> float:
	var total := 0.0
	for i in route.size() - 1:
		total += route[i].distance_to(route[i + 1])
	return total


func _next_flag() -> void:
	target = -1
	route.clear()
	var road := map.nearest(pos, 4)
	if road.is_empty():
		return
	var found := map.routes(road.a, LEG_MAX)
	var far: Array = []
	var farthest := -1
	for id: int in found.dist:
		var d: float = found.dist[id]
		if d >= LEG_MIN:
			far.append(id)
		if farthest < 0 or d > found.dist[farthest]:
			farthest = id
	if farthest < 0 or farthest == road.a:
		return
	target = far[_rng.randi_range(0, far.size() - 1)] if not far.is_empty() else farthest
	time_left += float(found.dist[target]) / PACE + GRACE_S
	var id := target
	route.append(map.points[id])
	while found.from.has(id):
		id = found.from[id]
		route.append(map.points[id])


func _steer_input() -> float:
	var steer := _touch_steer
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		steer += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		steer -= 1.0
	var pad := Gamepad.device()
	if pad >= 0:
		steer += Gamepad.stick_axis(pad, Gamepad.left_x_axis, Gamepad.left_x_rest, Gamepad.left_x_inverted)
	return clampf(steer, -1.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	var again: bool = (event is InputEventKey and event.pressed and event.keycode == KEY_ENTER) \
		or (event is InputEventJoypadButton and event.pressed and event.button_index == Gamepad.RESET_BUTTON)
	if over and again and not _main._paused:
		restart()
		get_viewport().set_input_as_handled()


func _build_world() -> void:
	var land := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12000, 12000)
	land.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.24, 0.12)
	mat.roughness = 1.0
	land.material_override = mat
	land.position.y = Ground.Y - 0.15
	add_child(land)
	_land = land

	_flag = Node3D.new()
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.45, 0.1)
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.disable_fog = true
	var pole := MeshInstance3D.new()
	var post := CylinderMesh.new()
	post.top_radius = 6.0
	post.bottom_radius = 6.0
	post.height = 300.0 # 30 m: seen over the next bends
	pole.mesh = post
	pole.position.y = 150.0
	pole.material_override = glow
	_flag.add_child(pole)
	add_child(_flag)


func _build_screen() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var box := VBoxContainer.new()
	box.position = Vector2(16, 12)
	layer.add_child(box)
	_info = Label.new()
	_info.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.PLATE_BG, UiTheme.R_CTL, 14, 8))
	_info.add_theme_color_override("font_color", UiTheme.TEXT)
	_info.add_theme_font_size_override("font_size", 18)
	box.add_child(_info)

	_minimap = Control.new()
	_minimap.custom_minimum_size = Vector2(220, 220)
	_minimap.clip_contents = true
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.draw.connect(_draw_minimap)
	layer.add_child(_minimap)
	_minimap.anchor_left = 1.0
	_minimap.anchor_right = 1.0
	_minimap.offset_left = -236.0
	_minimap.offset_right = -16.0
	_minimap.offset_top = 56.0 # under the frame-rate strip
	_minimap.offset_bottom = 276.0

	var credit := Label.new() # the ODbL licence asks for this wherever the map is shown
	credit.text = "Map data © OpenStreetMap contributors"
	credit.add_theme_font_size_override("font_size", 12)
	credit.add_theme_color_override("font_color", UiTheme.TEXT)
	layer.add_child(credit)
	credit.anchor_left = 1.0
	credit.anchor_right = 1.0
	credit.offset_left = -16.0
	credit.offset_right = -16.0
	credit.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	credit.offset_top = 280.0

	if DisplayServer.is_touchscreen_available():
		for side in [-1.0, 1.0]:
			var button := Button.new()
			button.text = "◀" if side < 0.0 else "▶"
			button.custom_minimum_size = Vector2(96, 72)
			button.focus_mode = Control.FOCUS_NONE
			button.button_down.connect(func() -> void: _touch_steer = side)
			button.button_up.connect(func() -> void: _touch_steer = 0.0)
			layer.add_child(button)
			button.anchor_left = 0.5
			button.anchor_right = 0.5
			button.offset_left = side * 80.0 - 48.0
			button.offset_top = 16.0
		var rear := Button.new()
		rear.text = "REAR BRAKE"
		rear.focus_mode = Control.FOCUS_NONE
		rear.custom_minimum_size = Vector2(200, 72)
		rear.button_down.connect(func() -> void: _touch_rear = true)
		rear.button_up.connect(func() -> void: _touch_rear = false)
		box.add_child(rear)
		var again := Button.new()
		again.text = "Ride again"
		again.focus_mode = Control.FOCUS_NONE
		again.custom_minimum_size = Vector2(200, 56)
		again.pressed.connect(func() -> void:
			if over:
				restart())
		box.add_child(again)


func _show(road: Dictionary) -> void:
	var street: String = "off road" if off_road else str(road.name)
	var away := pos.distance_to(map.points[target]) if target >= 0 else 0.0
	var text := "Flag %d   %.0f m   %d s\nRidden %.2f km   Best %.2f km\n%s" % [
		flags + 1, away, ceili(time_left), metres / 1000.0, best / 1000.0, street if street != "" else "unnamed street"]
	if over:
		text = "OUT OF TIME\n%d flags, %.2f km (best %.2f km)\nPress Enter to ride again" % [flags, metres / 1000.0, best / 1000.0]
	else:
		text += "\n%s   A/D steer   Space/A front brake, C/right stick back rear   R back to street" % ("manual gears" if manual else "auto gears (Q/E for manual)")
	_info.text = text
	if target >= 0:
		var rel := (map.points[target] - pos) * BadungMap.SCALE
		var forward := Vector2(sin(heading), -cos(heading))
		var right := Vector2(cos(heading), sin(heading))
		_flag.transform = BadungMap.roll(lean) * Transform3D(Basis(), Vector3(-rel.dot(right), Ground.Y, rel.dot(forward)))
	_minimap.queue_redraw()


# Heading up: the street map 250 m around the bike, the route to the flag, and the flag held at the rim when far.
func _draw_minimap() -> void:
	var size := _minimap.size
	var mid := size * 0.5
	var px := size.x / 500.0
	var to_screen := func(p: Vector2) -> Vector2: return mid + (p - pos).rotated(-heading) * px
	_minimap.draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.06, 0.08, 0.85))
	var home := BadungMap._cell(pos)
	for dx in [-2, -1, 0, 1, 2]:
		for dz in [-2, -1, 0, 1, 2]:
			for s: int in map._grid.get(home + Vector2i(dx, dz), PackedInt32Array()):
				var kind := map.segments[s * 4 + 2]
				_minimap.draw_line(to_screen.call(map.points[map.segments[s * 4]]), to_screen.call(map.points[map.segments[s * 4 + 1]]),
					Color(0.75, 0.75, 0.78) if kind <= 3 else Color(0.45, 0.47, 0.5), 3.0 if kind <= 3 else 1.5)
	for i in route.size() - 1:
		_minimap.draw_line(to_screen.call(route[i]), to_screen.call(route[i + 1]), UiTheme.HOT, 3.0)
	if target >= 0:
		var flag: Vector2 = to_screen.call(map.points[target])
		_minimap.draw_circle(flag.clamp(Vector2(8, 8), size - Vector2(8, 8)), 6.0, UiTheme.HOT)
	_minimap.draw_colored_polygon(PackedVector2Array([mid + Vector2(0, -9), mid + Vector2(6, 7), mid + Vector2(-6, 7)]), Color.WHITE)
