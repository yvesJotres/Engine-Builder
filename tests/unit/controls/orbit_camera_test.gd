extends SceneTree

# Stick camera control: the pure stick maths, the Gamepad shaping it relies on, and one real OrbitCamera driven
# without hardware so the node wiring (clamping, camera follow, no-pad idle, focus guard) is covered too.
# Run: godot --headless --path . -s tests/unit/controls/orbit_camera_test.gd (prints PASS or FAIL)

var _fails := 0


func _init() -> void:
	await process_frame

	# --- left stick: orbit, in the same direction a mouse drag moves the view
	var right := OrbitCamera.stick_orbit(0.0, 0.0, Vector2(1.0, 0.0), 1.0)
	check(right.x < 0.0, "left stick right turns the view the same way as a mouse drag right (yaw falls)")
	check(is_equal_approx(right.x, -OrbitCamera.ORBIT_SPEED), "a full second of full left-stick x orbits by ORBIT_SPEED (%.2f rad)" % absf(right.x))
	check(is_equal_approx(right.y, 0.0), "left stick x leaves the pitch alone")
	check(is_equal_approx(OrbitCamera.ORBIT_SPEED, 2.5), "the orbit speed is the requested ~2.5 rad/s at full stick")
	var left := OrbitCamera.stick_orbit(0.0, 0.0, Vector2(-1.0, 0.0), 1.0)
	check(left.x > 0.0 and is_equal_approx(left.x, -right.x), "left stick left orbits the opposite way")
	check(is_equal_approx(OrbitCamera.stick_orbit(0.0, 0.0, Vector2(0.5, 0.0), 1.0).x, right.x * 0.5), "half stick orbits at half speed")
	var down := OrbitCamera.stick_orbit(0.0, 0.0, Vector2(0.0, 1.0), 0.1)
	check(down.y > 0.0 and is_equal_approx(down.y, OrbitCamera.ORBIT_SPEED * 0.1), "left stick down raises pitch like a mouse drag down")
	var up := OrbitCamera.stick_orbit(0.0, 0.0, Vector2(0.0, -1.0), 0.1)
	check(up.y < 0.0 and is_equal_approx(up.y, -down.y), "left stick up lowers pitch the other way")
	var still := OrbitCamera.stick_orbit(1.1, 0.3, Vector2.ZERO, 0.016)
	check(is_equal_approx(still.x, 1.1) and is_equal_approx(still.y, 0.3), "a centred stick leaves yaw and pitch untouched")
	check(is_equal_approx(OrbitCamera.PITCH_LIMIT, 1.4), "the pitch limit is still the mouse's 1.4")
	check(is_equal_approx(OrbitCamera.stick_orbit(0.0, 1.3, Vector2(0.0, 1.0), 1.0).y, OrbitCamera.PITCH_LIMIT), "pitch clamps at +1.4")
	check(is_equal_approx(OrbitCamera.stick_orbit(0.0, -1.3, Vector2(0.0, -1.0), 1.0).y, -OrbitCamera.PITCH_LIMIT), "pitch clamps at -1.4")

	# --- right stick vertical: zoom, clamped to the mouse wheel's 2..40 range
	check(is_equal_approx(OrbitCamera.stick_zoom(11.0, 0.0, 0.1), 11.0), "a centred right stick leaves the distance alone")
	var zoom_in := OrbitCamera.stick_zoom(11.0, -1.0, 0.1)
	check(zoom_in < 11.0, "right stick up zooms in")
	check(is_equal_approx(zoom_in, 11.0 * exp(-OrbitCamera.ZOOM_SPEED * 0.1)), "zoom is exponential at ZOOM_SPEED")
	var zoom_out := OrbitCamera.stick_zoom(11.0, 1.0, 0.1)
	check(zoom_out > 11.0 and is_equal_approx(zoom_in * zoom_out, 121.0), "right stick down zooms out by the same factor")
	check(is_equal_approx(OrbitCamera.ZOOM_SPEED, 1.5), "the zoom rate is the requested ~1.5/s at full stick")
	check(OrbitCamera.stick_zoom(3.0, -1.0, 5.0) == OrbitCamera.MIN_DISTANCE, "zooming in stops at distance 2")
	check(OrbitCamera.stick_zoom(11.0, 1.0, 5.0) == OrbitCamera.MAX_DISTANCE, "zooming out stops at distance 40")
	check(is_equal_approx(OrbitCamera.MIN_DISTANCE, 2.0) and is_equal_approx(OrbitCamera.MAX_DISTANCE, 40.0), "the stick limits are the mouse wheel's 2..40")

	# --- right stick horizontal: pan, scaled by distance and following the camera's rotated right axis
	var origin := Vector3(1.0, 2.0, 3.0)
	var ident := Basis.IDENTITY
	var pan_right := OrbitCamera.stick_pan(origin, ident, 1.0, 10.0, 1.0)
	check(is_equal_approx(pan_right.x, origin.x - 10.0 * OrbitCamera.PAN_SPEED), "full right stick pans the target along -x, the same way as a mouse right-drag")
	check(is_equal_approx(pan_right.y, origin.y) and is_equal_approx(pan_right.z, origin.z), "horizontal pan stays on the camera's right axis")
	var pan_left := OrbitCamera.stick_pan(origin, ident, -1.0, 10.0, 1.0)
	check(is_equal_approx(pan_left.x, origin.x + 10.0 * OrbitCamera.PAN_SPEED), "right stick left pans the opposite way")
	var pan_far := OrbitCamera.stick_pan(origin, ident, 1.0, 20.0, 1.0)
	check(is_equal_approx(pan_far.x - origin.x, (pan_right.x - origin.x) * 2.0), "pan is proportional to the orbit distance")
	check(OrbitCamera.stick_pan(origin, ident, 0.0, 10.0, 1.0) == origin, "a centred right stick leaves the target alone")
	var turned := Basis(Vector3.UP, PI / 2.0)
	var pan_turned := OrbitCamera.stick_pan(origin, turned, 1.0, 10.0, 1.0)
	check((pan_turned - origin).is_equal_approx(-turned.x * 10.0 * OrbitCamera.PAN_SPEED), "pan follows the camera's rotated right axis")

	# --- the shaping the sticks rely on: deadzone, rest offset and inversion come from Gamepad.shape_stick
	check(Gamepad.shape_stick(0.0, 0.0) == 0.0, "a centred stick reads exactly 0")
	check(Gamepad.shape_stick(0.2, 0.0) == 0.0, "the deadzone edge reads exactly 0")
	check(Gamepad.shape_stick(-0.2, 0.0) == 0.0, "the deadzone edge reads exactly 0 on the negative side too")
	check(Gamepad.shape_stick(0.21, 0.0) > 0.0 and Gamepad.shape_stick(0.21, 0.0) < 0.03, "just off the deadzone the stick starts moving smoothly, not with a jump")
	check(Gamepad.shape_stick(-0.21, 0.0) < 0.0 and Gamepad.shape_stick(-0.21, 0.0) > -0.03, "and the same on the negative side")
	check(is_equal_approx(Gamepad.shape_stick(1.0, 0.0), 1.0), "full deflection still reads exactly 1.0: no range is lost")
	check(is_equal_approx(Gamepad.shape_stick(-1.0, 0.0), -1.0), "full deflection the other way reads -1.0")
	check(is_equal_approx(Gamepad.shape_stick(0.6, 0.0), 0.5), "the deadzone is rescaled out of the travel, not just cut off")
	check(Gamepad.shape_stick(0.3, 0.0, true) < 0.0 and is_equal_approx(Gamepad.shape_stick(0.3, 0.0, true), -Gamepad.shape_stick(0.3, 0.0)), "inverted flips the sign")
	check(is_equal_approx(Gamepad.shape_stick(0.5, 0.5), 0.0), "a stick resting off-centre reads 0 at its rest value")
	check(is_equal_approx(Gamepad.shape_stick(1.0, 0.5), 1.0), "a stick resting at 0.5 still reaches 1.0 at full travel")
	check(is_equal_approx(Gamepad.shape_stick(0.0, 0.5), -1.0), "and -1.0 at the other end")
	check(is_equal_approx(Gamepad.shape_stick(-0.3, 0.0, true), -Gamepad.shape_stick(-0.3, 0.0)), "inverting a negative deflection flips it positive")
	check(Gamepad.stick_axis(-1, JOY_AXIS_LEFT_X, 0.0) == 0.0, "with no pad the stick helper reads neutral")
	check(Gamepad.stick_axis(-1, JOY_AXIS_RIGHT_Y, 0.5, true) == 0.0, "with no pad even an inverted/offset stick reads neutral")

	# --- the node itself: no pad means the sticks are inert and the camera keeps the mouse's starting view
	var orbit := OrbitCamera.new()
	check(orbit.pad_enabled, "pad_enabled defaults to on so main.gd can turn it off while paused / in setup")
	orbit.set_process(false) # drive the frames by hand: no dependence on a real pad or frame timing
	root.add_child(orbit)
	await process_frame
	check(orbit.camera is Camera3D and orbit.camera.get_parent() == orbit, "the orbit camera creates its own Camera3D child")
	check(is_equal_approx(orbit.yaw, -PI / 2.0) and is_equal_approx(orbit.pitch, 0.133) and is_equal_approx(orbit.distance, 11.0), "the starting view is unchanged (side view, distance 11)")
	var expected := orbit.target + Vector3(cos(orbit.pitch) * sin(orbit.yaw), sin(orbit.pitch), cos(orbit.pitch) * cos(orbit.yaw)) * orbit.distance
	check(orbit.camera.position.is_equal_approx(expected), "the camera sits on the orbit sphere around the target")
	check((-orbit.camera.global_transform.basis.z).is_equal_approx((orbit.target - orbit.camera.position).normalized()), "the camera looks at the target")

	if Gamepad.has_pad():
		print("note: a gamepad is connected; the no-pad idle check is skipped")
	else:
		var idle_yaw := orbit.yaw
		var idle_pitch := orbit.pitch
		var idle_target := orbit.target
		var idle_distance := orbit.distance
		orbit._process(0.5)
		check(is_equal_approx(orbit.yaw, idle_yaw) and is_equal_approx(orbit.pitch, idle_pitch)
			and orbit.target.is_equal_approx(idle_target) and is_equal_approx(orbit.distance, idle_distance),
			"with no pad a 0.5 s frame leaves the view exactly where it was")
		check(Gamepad.device() == -1, "Gamepad.device() reports no pad")

	# --- focus guard: while a Control owns focus the sticks stay off the camera (menus navigate with them)
	var focus := Control.new()
	focus.focus_mode = Control.FOCUS_ALL
	focus.size = Vector2(100.0, 100.0)
	root.add_child(focus)
	focus.grab_focus()
	await process_frame
	if orbit.get_viewport().gui_get_focus_owner() == focus:
		check(not orbit._sticks_allowed(), "a focused Control blocks the sticks")
		var focus_yaw := orbit.yaw
		var focus_pitch := orbit.pitch
		var focus_target := orbit.target
		var focus_distance := orbit.distance
		orbit._poll_sticks(0.5)
		check(is_equal_approx(orbit.yaw, focus_yaw) and is_equal_approx(orbit.pitch, focus_pitch)
			and orbit.target.is_equal_approx(focus_target) and is_equal_approx(orbit.distance, focus_distance),
			"while a Control has focus a stick frame changes nothing")
		focus.release_focus()
		await process_frame
		check(orbit.get_viewport().gui_get_focus_owner() == null, "releasing focus hands the sticks back")
		check(orbit._sticks_allowed(), "with no focus owner the sticks are allowed again")
	else:
		print("note: headless focus could not be acquired; the focus-guard check is skipped")
	orbit.pad_enabled = false
	check(not orbit._sticks_allowed(), "pad_enabled = false disables the sticks for main.gd's pause/setup")
	orbit.pad_enabled = true
	check(orbit._sticks_allowed(), "pad_enabled = true re-enables them")
	focus.queue_free()

	# --- the node's frame step: left stick orbits, right stick pans and zooms through the same helpers
	orbit._apply_stick(Vector2(1.0, 0.0), Vector2.ZERO, 0.1)
	check(is_equal_approx(orbit.yaw, -PI / 2.0 - OrbitCamera.ORBIT_SPEED * 0.1), "the node applies left-stick x to yaw at ORBIT_SPEED")
	check(is_equal_approx(orbit.pitch, 0.133), "left stick x does not move the pitch")
	check(orbit.target.is_equal_approx(Vector3(0.0, 1.0, -2.0)) and is_equal_approx(orbit.distance, 11.0), "left stick x leaves pan and zoom alone")

	orbit._update()
	var base_basis := orbit.camera.global_transform.basis
	var base_target := orbit.target
	var base_distance := orbit.distance
	orbit._apply_stick(Vector2.ZERO, Vector2(1.0, 0.0), 0.1)
	check(orbit.target.is_equal_approx(base_target - base_basis.x * base_distance * OrbitCamera.PAN_SPEED * 0.1), "the node pans the target with right-stick x, along the camera right axis and proportional to distance")
	check(is_equal_approx(orbit.distance, base_distance) and is_equal_approx(orbit.yaw, -PI / 2.0 - OrbitCamera.ORBIT_SPEED * 0.1), "right stick x leaves orbit and zoom alone")

	orbit._update()
	base_target = orbit.target
	base_distance = orbit.distance
	orbit._apply_stick(Vector2.ZERO, Vector2(0.0, -1.0), 0.1)
	check(is_equal_approx(orbit.distance, base_distance * exp(-OrbitCamera.ZOOM_SPEED * 0.1)), "the node zooms in with right-stick up at ZOOM_SPEED")
	check(orbit.target.is_equal_approx(base_target) and is_equal_approx(orbit.yaw, -PI / 2.0 - OrbitCamera.ORBIT_SPEED * 0.1), "right stick y leaves orbit and pan alone")

	# clamping holds through the node, not only in the helpers
	orbit.distance = OrbitCamera.MIN_DISTANCE
	orbit._apply_stick(Vector2.ZERO, Vector2(0.0, -1.0), 1.0)
	check(is_equal_approx(orbit.distance, OrbitCamera.MIN_DISTANCE), "the node never zooms closer than distance 2")
	orbit.distance = OrbitCamera.MAX_DISTANCE
	orbit._apply_stick(Vector2.ZERO, Vector2(0.0, 1.0), 1.0)
	check(is_equal_approx(orbit.distance, OrbitCamera.MAX_DISTANCE), "the node never zooms out past distance 40")
	orbit.pitch = OrbitCamera.PITCH_LIMIT
	orbit._apply_stick(Vector2.ZERO, Vector2(0.0, 1.0), 1.0)
	check(is_equal_approx(orbit.pitch, OrbitCamera.PITCH_LIMIT), "the node never tilts past +1.4")
	orbit.pitch = -OrbitCamera.PITCH_LIMIT
	orbit._apply_stick(Vector2.ZERO, Vector2(0.0, -1.0), 1.0)
	check(is_equal_approx(orbit.pitch, -OrbitCamera.PITCH_LIMIT), "the node never tilts past -1.4")

	# one frame with both sticks pushed: every axis moves, then _update puts the camera back on the orbit sphere
	orbit.target = Vector3(0.0, 1.0, -2.0)
	orbit.yaw = -PI / 2.0
	orbit.pitch = 0.133
	orbit.distance = 11.0
	orbit._update()
	base_target = orbit.target
	base_distance = orbit.distance
	orbit._apply_stick(Vector2(0.5, -0.5), Vector2(-0.5, 0.5), 0.05)
	check(not is_equal_approx(orbit.yaw, -PI / 2.0) and not is_equal_approx(orbit.pitch, 0.133), "both left-stick axes move the orbit")
	check(not orbit.target.is_equal_approx(base_target), "right-stick x moves the target")
	check(not is_equal_approx(orbit.distance, base_distance), "right-stick y changes the distance")
	orbit._update()
	expected = orbit.target + Vector3(cos(orbit.pitch) * sin(orbit.yaw), sin(orbit.pitch), cos(orbit.pitch) * cos(orbit.yaw)) * orbit.distance
	check(orbit.camera.position.is_equal_approx(expected), "after a stick frame _update puts the camera back on its orbit sphere")
	check((-orbit.camera.global_transform.basis.z).is_equal_approx((orbit.target - orbit.camera.position).normalized()), "and it still looks at the target")
	check(orbit.pitch >= -OrbitCamera.PITCH_LIMIT and orbit.pitch <= OrbitCamera.PITCH_LIMIT, "a mixed frame keeps pitch in range")
	check(orbit.distance >= OrbitCamera.MIN_DISTANCE and orbit.distance <= OrbitCamera.MAX_DISTANCE, "a mixed frame keeps distance in range")

	orbit.queue_free()
	await process_frame
	print("RESULT: " + ("PASS" if _fails == 0 else "FAIL (%d)" % _fails))
	quit(1 if _fails > 0 else 0)


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		_fails += 1
