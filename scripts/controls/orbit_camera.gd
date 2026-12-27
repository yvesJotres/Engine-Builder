class_name OrbitCamera
extends Node3D

# Mouse-controlled camera: left drag orbits, right drag pans, wheel zooms.
# Starts in side view so the chain and wheel show.
# A gamepad drives the same camera through its sticks: left stick orbits like a left drag, right stick pans like a
# right drag and its vertical axis zooms. main.gd turns pad_enabled off while paused or in setup.

const ORBIT_SPEED := 2.5 # rad/s with the left stick at full travel
const ZOOM_SPEED := 1.5 # e-folds per second with the right stick at full travel
const PAN_SPEED := 0.8 # orbit radii per second with the right stick at full travel
const PITCH_LIMIT := 1.4
const MIN_DISTANCE := 2.0
const MAX_DISTANCE := 40.0

var target := Vector3(0.0, 1.0, -2.0) # the point the camera looks at
var yaw := -PI / 2.0
var pitch := 0.133
var distance := 11.0
var camera: Camera3D
var room_bounds := AABB()
var pad_enabled := true # false while main.gd is paused / in setup, so the menu owns the sticks
var _orbiting := false
var _panning := false


func _ready() -> void:
	camera = Camera3D.new()
	add_child(camera)
	_update()


func _process(delta: float) -> void:
	_poll_sticks(delta)
	_update()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		# A panel, button, slider or dropdown under the pointer owns the mouse. Without this, the wheel over the
		# settings panel stepped a spin box and zoomed the bike at the same time: scrolling the page pulled the
		# camera in with it.
		if _pointer_over_ui():
			_orbiting = false
			_panning = false
			return
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_orbiting = event.pressed
			MOUSE_BUTTON_RIGHT:
				_panning = event.pressed
			MOUSE_BUTTON_WHEEL_UP:
				distance = maxf(distance * 0.9, MIN_DISTANCE)
			MOUSE_BUTTON_WHEEL_DOWN:
				distance = minf(distance / 0.9, MAX_DISTANCE)
	elif event is InputEventMouseMotion:
		if _orbiting:
			yaw -= event.relative.x * 0.01
			pitch = clampf(pitch + event.relative.y * 0.01, -PITCH_LIMIT, PITCH_LIMIT)
		elif _panning:
			var cam_basis := camera.global_transform.basis
			target += (-event.relative.x * cam_basis.x + event.relative.y * cam_basis.y) * distance * 0.0015


# Polls the active pad's sticks and hands the shaped values to _apply_stick. The calibrated axes, rest values,
# inversions and deadzone all come from Gamepad, so a calibrated controller and an SDL-mapped one both work.
func _poll_sticks(delta: float) -> void:
	if not _sticks_allowed():
		return
	var pad := Gamepad.device()
	if pad < 0:
		return
	var left := Vector2(
		Gamepad.stick_axis(pad, Gamepad.left_x_axis, Gamepad.left_x_rest, Gamepad.left_x_inverted),
		Gamepad.stick_axis(pad, Gamepad.left_y_axis, Gamepad.left_y_rest, Gamepad.left_y_inverted))
	var right := Vector2(
		Gamepad.stick_axis(pad, Gamepad.right_x_axis, Gamepad.right_x_rest, Gamepad.right_x_inverted),
		Gamepad.stick_axis(pad, Gamepad.right_y_axis, Gamepad.right_y_rest, Gamepad.right_y_inverted))
	_apply_stick(left, right, delta)


# A focused Control (menu, panel, overlay) owns the sticks for navigation, the same way the pointer-over-UI guard
# keeps the mouse from moving the bike behind a panel. main.gd also sets pad_enabled = false while paused / in setup.
func _sticks_allowed() -> bool:
	if not pad_enabled:
		return false
	var viewport := get_viewport()
	return viewport == null or viewport.gui_get_focus_owner() == null


# Applies one frame of already-shaped stick input (each axis -1..1; zero inside the deadzone).
func _apply_stick(left: Vector2, right: Vector2, delta: float) -> void:
	if left != Vector2.ZERO:
		var orbit := stick_orbit(yaw, pitch, left, delta)
		yaw = orbit.x
		pitch = orbit.y
	if right.x != 0.0:
		target = stick_pan(target, camera.global_transform.basis, right.x, distance, delta)
	if right.y != 0.0:
		distance = stick_zoom(distance, right.y, delta)


# --- pure stick maths, kept out of the node so it is testable without a pad ---------------------------------------

# Left stick: x swings yaw the way a mouse drag does (push right = drag right = yaw falls, the camera swings around
# the bike), y tilts pitch the way a mouse drag does (push down = drag down = pitch rises). Pitch stays in the
# mouse's -1.4..1.4 limits.
static func stick_orbit(from_yaw: float, from_pitch: float, stick: Vector2, delta: float) -> Vector2:
	return Vector2(
		from_yaw - stick.x * ORBIT_SPEED * delta,
		clampf(from_pitch + stick.y * ORBIT_SPEED * delta, -PITCH_LIMIT, PITCH_LIMIT))


# Right stick vertical: exponential so a second of stick moves the camera by the same fraction of its distance
# whether it is close or far. Up (stick_y < 0) zooms in, down zooms out; the mouse wheel's 2..40 limits still apply.
static func stick_zoom(from_distance: float, stick_y: float, delta: float) -> float:
	return clampf(from_distance * exp(ZOOM_SPEED * stick_y * delta), MIN_DISTANCE, MAX_DISTANCE)


# Right stick horizontal: pans the target in the camera's own right/up plane like the mouse's right-drag, by a
# distance-proportional step, so the world moves at the same on-screen speed whether the camera is close or far.
static func stick_pan(from_target: Vector3, cam_basis: Basis, stick_x: float, at_distance: float, delta: float) -> Vector3:
	return from_target + (-stick_x * cam_basis.x) * at_distance * PAN_SPEED * delta


func _update() -> void:
	var offset := Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw))
	camera.position = target + offset * distance
	var focus := target
	if room_bounds.has_volume():
		camera.position = camera.position.clamp(room_bounds.position, room_bounds.end)
		focus = focus.clamp(room_bounds.position, room_bounds.end)
	if camera.position.distance_squared_to(focus) > 0.00001:
		camera.look_at(focus)


# True when the pointer is over a Control that uses the mouse: a panel, or any button, slider, dropdown or spin box.
# The camera leaves those events to the UI, so scrolling or clicking a setting never moves the bike.
func _pointer_over_ui() -> bool:
	var viewport := get_viewport()
	if viewport == null:
		return false
	var hovered := viewport.gui_get_hovered_control()
	if hovered == null:
		return false # the pointer has never moved over the window: nothing to hand the event to
	if hovered.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return true
	# A label inside a panel is IGNORE itself, but the panel under it still owns the area.
	var node: Node = hovered
	while node != null:
		if node is PanelContainer or node is Panel or node is ScrollContainer:
			return true
		node = node.get_parent()
	return false
