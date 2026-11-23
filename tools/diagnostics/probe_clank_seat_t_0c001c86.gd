extends SceneTree

# t_0c001c86: derive the default-seat distance to the throttle housing after the bar-end mirror (cbaac7d),
# and measure which stereo channel the clank favours at that seat. Pins honda_cbr150r like spatial_audio_test.
# Run: godot --headless --path . -s res://tools/diagnostics/probe_clank_seat_t_0c001c86.gd

const BUS := "ClankSeatProbe"
const RATE := 44100.0
const FRAMES := 11025
const CFG := "user://last_engine.cfg"

var _cap: AudioEffectCapture
var _main: Node


func _tone() -> AudioStreamWAV:
	var n := 44100
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(round(sin(TAU * 1000.0 * float(i) / RATE) * 0.5 * 32767.0)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(RATE)
	wav.stereo = false
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	return wav


# mean L^2 and mean R^2 over the second half of a 2x window (same steady-state trick as spatial_audio_test)
func _measure_lr(p: Node) -> Vector2:
	_cap.clear_buffer()
	p.call("play")
	for i in 8:
		await process_frame
	_cap.clear_buffer()
	var got := PackedVector2Array()
	while got.size() < FRAMES * 2:
		await process_frame
		got.append_array(_cap.get_buffer(_cap.get_frames_available()))
	p.call("stop")
	var l := 0.0
	var r := 0.0
	for i in range(FRAMES, FRAMES * 2):
		l += got[i].x * got[i].x
		r += got[i].y * got[i].y
	return Vector2(l / float(FRAMES), r / float(FRAMES))


func _db(x: float) -> float:
	return 10.0 * log(maxf(x, 1e-20)) / log(10.0)


func _init() -> void:
	await process_frame
	var had_cfg := FileAccess.file_exists(CFG)
	var saved_cfg := FileAccess.get_file_as_string(CFG) if had_cfg else ""
	var pin := ConfigFile.new()
	pin.set_value("engine", "last_preset", "honda_cbr150r")
	pin.save(CFG)

	var bus := AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, BUS)
	_cap = AudioEffectCapture.new()
	_cap.buffer_length = 3.0
	AudioServer.add_bus_effect(bus, _cap)

	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	for i in 6:
		await process_frame

	var dt: Node3D = _main._drivetrain
	var cam: Camera3D = _main._orbit.camera
	var housing: Vector3 = dt.throttle_housing_position()
	var head: Vector3 = dt.to_global(dt._head)
	var cam_pos := cam.global_position
	print("preset: honda_cbr150r (pinned)")
	print("orbit target=%s yaw=%.6f pitch=%.6f distance=%.4f" % [_main._orbit.target, _main._orbit.yaw, _main._orbit.pitch, _main._orbit.distance])
	print("camera global: %s" % cam_pos)
	print("drivetrain origin: %s basis_x=%s" % [dt.global_position, dt.global_transform.basis.x])
	print("front axle: %s" % dt.to_global(dt.front_axle))
	print("rear axle: %s" % dt.to_global(dt.rear_axle))
	print("wheelbase (axle dz): %.6f" % (dt.front_axle.z - dt.rear_axle.z))
	print("steering head global: %s" % head)
	print("housing global (rider's right, -X): %s" % housing)
	var seat := cam_pos.distance_to(housing)
	print("seat distance camera->housing: %.6f" % seat)
	var old_housing: Vector3 = dt.to_global(dt._head + Vector3(1.15, 0.66, -0.16))
	print("pre-mirror housing (+X): %s distance %.6f" % [old_housing, cam_pos.distance_to(old_housing)])
	print("camera->housing vector: %s" % (housing - cam_pos))
	print("tail tip: %s distance from camera %.6f" % [_main._tail_tip, cam_pos.distance_to(_main._tail_tip)])

	# per-channel energy of the real clank player at the seat, driven exactly as the test drives it
	var clank: AudioStreamPlayer3D = _main._clank
	var saved_stream = clank.stream
	clank.stream = _tone()
	clank.bus = BUS
	clank.volume_db = _main.CLANK_GAIN_DB + _main.CLANK_PAN_DB
	var lr := await _measure_lr(clank)
	print("seat L energy %.6f  R energy %.6f" % [lr.x, lr.y])
	print("seat L %.2f dB  R %.2f dB  (R-L %+.2f dB)" % [_db(lr.x), _db(lr.y), _db(lr.y) - _db(lr.x)])
	print("pan favour: %s" % ("RIDER'S RIGHT (R)" if lr.y > lr.x else "RIDER'S LEFT (L)"))
	# camera right vector: which world direction the right ear channel points at
	print("camera basis x (right): %s" % cam.global_transform.basis.x)
	clank.stream = saved_stream

	if had_cfg:
		var f := FileAccess.open(CFG, FileAccess.WRITE)
		if f != null:
			f.store_string(saved_cfg)
			f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CFG))
	quit(0)
