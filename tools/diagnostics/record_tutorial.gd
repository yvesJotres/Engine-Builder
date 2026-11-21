extends SceneTree

# Plays the first-run tutorial in the real game window with scripted "player" input, for a video. Run it with Godot's movie writer (a real window, not
# headless), then convert the AVI to MP4 with ffmpeg:
#   godot --path . --windowed --resolution 1280x720 --write-movie out.avi --fixed-fps 30 -s tools/diagnostics/record_tutorial.gd
# The flag file and last_engine.cfg are put back afterwards.

const Tutorial := preload("res://scripts/tutorial/tutorial.gd")
const LAST := "user://last_engine.cfg"

var _main: Node
var _frame := 0
var _seen := -1


# Logs the frame each tutorial step begins on (30 fps: seconds = frame / 30), so a voice-over can be placed on the video.
func _tick() -> void:
	_frame += 1
	var now := _step()
	if now != _seen:
		_seen = now
		print("STEP_START %d frame %d t=%.2f" % [now + 1, _frame, _frame / 30.0])


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
		_tick()


func _until(cond: Callable, cap: int) -> void:
	var n := 0
	while not cond.call() and n < cap:
		await process_frame
		_tick()
		n += 1


# The voice is laid on afterwards (mix_voiceover.py), so the scripted player only has to leave the time the current step's lines take: it waits as long
# as they last, plus a breath, before it acts.
func _listen() -> void:
	var t = _main._tutorial
	var seconds := 0.0
	if is_instance_valid(t) and t.step_index() >= 0:
		for n in (t._steps[t.step_index()].get("voice", []) as Array):
			var path := "%s%s.wav" % [Tutorial.VOICE_DIR, String(n)]
			if ResourceLoader.exists(path):
				seconds += (load(path) as AudioStream).get_length() + 0.4
	print("LISTEN %.1f s at frame %d" % [seconds, _frame])
	await _wait(int(seconds * 30.0) + 20)


func _step() -> int:
	var t = _main._tutorial
	return t.step_index() if is_instance_valid(t) else 99


func _init() -> void:
	var had := FileAccess.file_exists(LAST)
	var saved := FileAccess.get_file_as_string(LAST) if had else ""
	Tutorial.FLAG_PATH = "user://tutorial_done_video.cfg"
	Tutorial.VOICE_ENABLED = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.FLAG_PATH))
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await _wait(90)
	_main.start_tutorial()
	await _wait(30)
	await _listen()

	# 1: start
	_main._touch_starter = true
	await _until(func() -> bool: return _main._sim.running and _main._sim.rpm > 900.0, 400)
	await _wait(20)
	_main._touch_starter = false
	await _until(func() -> bool: return _step() >= 1, 400)
	# 2: blip
	await _listen()
	_main._touch_throttle = 1.0
	await _wait(45)
	_main._touch_throttle = 0.0
	await _until(func() -> bool: return _step() >= 2, 600)
	# 3: cylinders up
	await _listen()
	var cyl: SpinBox = _main._panel._controls["cyl"]
	cyl.value = 3
	await _wait(60)
	cyl.value = 4
	await _until(func() -> bool: return _step() >= 3, 600)
	await _wait(90)
	# 4: back to two
	await _listen()
	cyl.value = 2
	await _until(func() -> bool: return _step() >= 4, 600)
	# 5: compression
	await _listen()
	var cr: SpinBox = _main._panel._controls["cr"]
	cr.value = cr.value + 0.6
	await _wait(45)
	cr.value = cr.value + 0.6
	await _until(func() -> bool: return _step() >= 5, 300)
	await _listen()
	await _wait(180) # let the idle settle before the dyno, as the card says
	# 6: dyno
	_main._on_dyno_pressed()
	await _wait(30)
	await _until(func() -> bool: return not _main._dyno.active(), 5000)
	await _until(func() -> bool: return _step() >= 6, 300)
	# 7: finish
	await _listen()
	var t = _main._tutorial
	if is_instance_valid(t):
		t._finish.pressed.emit()
	await _wait(60)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.FLAG_PATH))
	if had:
		var f := FileAccess.open(LAST, FileAccess.WRITE)
		f.store_string(saved)
		f.close()
	elif FileAccess.file_exists(LAST):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LAST))
	quit(0)
